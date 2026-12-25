#!/usr/bin/env bash
# Ansible checks: ./scripts/lint.sh
#
# The `ansible` job in lefthook.yml, as a script so every ansible command shares
# one stdio guard: ansible-core's check_blocking_io() exits at import on a
# non-blocking descriptor, there is no flag or env var, so fresh pipes through
# cat are the fix.
#
# Formatters are lanes. The golden render, ansible-test sanity and the
# collection build are CI's (.github/workflows/check.yml).
#
# A collection, not a control node: no inventory, no host, so the consumer's
# dry-run leg has no equivalent here. README.md, "Where the gate lives".
#
# A missing tool fails, never skips. No errexit: each level records its own
# failure, so one broken playbook does not hide the state of the rest.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

exec </dev/null > >(cat) 2>&1

playbooks_dir='playbooks'
pass=0
fail=0

red() { printf '\033[0;31m%s\033[0m\n' "$*"; }
green() { printf '\033[0;32m%s\033[0m\n' "$*"; }
bold() { printf '\033[1m%s\033[0m\n' "$*"; }

# mise's pins, not whatever PATH resolves first: run by hand, this script
# otherwise calls ~/.local/bin's ansible, another core than the one the gate
# lints against. `make check` already has them first, so the cost is a lookup.
if ! ansible_bin=$(mise which ansible) ||
	! playbook_bin=$(mise which ansible-playbook); then
	red '  mise has no ansible - mise install, or make deps'
	exit 1
fi

# Enforce the ansible-core floor from meta/runtime.yml, one literal there and
# none here: a copy drifts, and the copy is what a consumer's install ignores.
# An unparseable floor cannot be proven, so it is fatal. It guards every later
# leg: linting roles against a core that cannot run them proves nothing.
bold '==> ansible-core floor'
min_core=$(sed -nE \
	's/.*requires_ansible: ">=([0-9.]+)".*/\1/p' meta/runtime.yml)
if [[ -z $min_core ]]; then
	red '  meta/runtime.yml has no requires_ansible floor'
	exit 1
fi

cur_core=$("$ansible_bin" --version |
	awk 'NR == 1 { gsub(/[^0-9.]/, "", $NF); print $NF }')
if [[ -z $cur_core ]]; then
	red '  ansible not found, or its --version output did not parse'
	exit 1
fi

# sort -V puts the lower version first. If that is not the floor, we are under.
oldest=$(printf '%s\n%s\n' "$min_core" "$cur_core" | sort -V | head -1)
if [[ $oldest != "$min_core" ]]; then
	red "  ansible-core $cur_core < required $min_core (see meta/runtime.yml)"
	exit 1
fi
green "  ok  $cur_core"

# Values kept twice by hand must agree. The collections: galaxy.yml's
# dependencies ship, requirements.yml's install here - a range in one alone
# lints against what a consumer never gets. Names come from the files, so a new
# collection needs no edit here.
bold ''
bold '==> pairs'
declare -A req_ranges dep_ranges
re_req_name='^[[:space:]]*- name: ([^[:space:]]+)'
re_req_ver='^[[:space:]]+version: "([^"]+)"'
name=''
while IFS= read -r line; do
	if [[ $line =~ $re_req_name ]]; then
		name=${BASH_REMATCH[1]}
	elif [[ -n $name && $line =~ $re_req_ver ]]; then
		req_ranges[$name]=${BASH_REMATCH[1]}
		name=''
	fi
done <requirements.yml

# The dependencies map runs until the next top-level key.
re_dep='^[[:space:]]+([^:[:space:]]+): "([^"]+)"'
in_deps=false
while IFS= read -r line; do
	if [[ $line == 'dependencies:'* ]]; then
		in_deps=true
	elif [[ $line =~ ^[^[:space:]#] ]]; then
		in_deps=false
	elif [[ $in_deps == true && $line =~ $re_dep ]]; then
		dep_ranges[${BASH_REMATCH[1]}]=${BASH_REMATCH[2]}
	fi
done <galaxy.yml

if ((${#req_ranges[@]} == 0)); then
	red '  requirements.yml: no collection with a version parsed'
	fail=$((fail + 1))
fi
for name in "${!req_ranges[@]}"; do
	if [[ ${dep_ranges[$name]:-} != "${req_ranges[$name]}" ]]; then
		red "  FAIL $name: requirements.yml ${req_ranges[$name]}," \
			"galaxy.yml ${dep_ranges[$name]:-absent}"
		fail=$((fail + 1))
	fi
done
for name in "${!dep_ranges[@]}"; do
	if [[ ! -v req_ranges[$name] ]]; then
		red "  FAIL $name: in galaxy.yml, absent from requirements.yml"
		fail=$((fail + 1))
	fi
done

# Beszel's hub and agent are one release: a mixed pair is unsupported.
monitoring_defaults='roles/monitoring/defaults/main.yml'
hub=$(sed -nE 's/^monitoring_hub_version: "?([^" ]+)"?.*/\1/p' \
	"$monitoring_defaults")
agent=$(sed -nE 's/^monitoring_agent_version: "?([^" ]+)"?.*/\1/p' \
	"$monitoring_defaults")
if [[ -z $hub || $hub != "$agent" ]]; then
	red "  FAIL beszel: hub '$hub', agent '$agent'"
	fail=$((fail + 1))
fi

# A merge that moves galaxy.yml's version publishes it (release.yml). The notes
# are rendered here too: past the merge, a failure is a release that is stuck.
version=$(sed -nE 's/^version: ([0-9]+\.[0-9]+\.[0-9]+)$/\1/p' galaxy.yml)
newest=$(sed -nE '/^## [0-9]/{s/^## //p;q}' CHANGELOG.md)
if [[ -z $version || $version != "$newest" ]]; then
	red "  FAIL version: galaxy.yml '$version' (needs x.y.z)," \
		"CHANGELOG.md '$newest'"
	fail=$((fail + 1))
elif ! scripts/notes.sh "$version" >/dev/null; then
	red "  FAIL version: no release notes for $version"
	fail=$((fail + 1))
fi
((fail == 0)) &&
	green "  ok  ${#req_ranges[@]} collections, beszel $hub, version $version"

# The playbooks name their roles by FQCN, and ansible resolves those only
# through a collections path - the repo root BEING the collection root is not
# enough. Stage a symlink at <path>/ansible_collections/<ns>/<name> so a
# syntax-check resolves fabbrito.infra.* against the working tree, uncommitted
# edits included. `make deps` installs the third-party collections into the same
# tree.
staged='.collections/ansible_collections/fabbrito'
mkdir -p "$staged" || exit 1
ln -sfn "$PWD" "$staged/infra" || exit 1
export ANSIBLE_COLLECTIONS_PATH="$PWD/.collections"

bold ''
bold '==> Syntax check'
for pb in "$playbooks_dir"/*.yml; do
	[[ -f $pb ]] || continue
	if "$playbook_bin" --syntax-check "$pb" >/dev/null 2>&1; then
		green "  ok  $pb"
		pass=$((pass + 1))
	else
		red "  FAIL $pb"
		"$playbook_bin" --syntax-check "$pb"
		fail=$((fail + 1))
	fi
done

bold ''
bold '==> ansible-lint'
if lint_bin=$(mise which ansible-lint) && [[ -x $lint_bin ]]; then
	# The whole tree, not just playbooks/: here the roles are the product, and
	# the galaxy rules only fire when galaxy.yml is in scope. Dropping
	# ANSIBLE_COLLECTIONS_PATH makes this the check that galaxy.yml's SHIPPED
	# dependency list resolves, not requirements.yml's copy; ansible-lint stages
	# its own copy and warns on two installs if ours stays exported.
	env -u ANSIBLE_COLLECTIONS_PATH "$lint_bin" . || fail=$((fail + 1))
else
	# A missing tool is a FAILURE, not a skip. This is the leg the README calls
	# the gate; skipping it and still printing "All checks passed" is how
	# unlinted work reaches a commit through the pre-commit hook.
	red '  ansible-lint not installed (pinned in mise.toml: make deps)'
	fail=$((fail + 1))
fi

bold ''
if ((fail == 0)); then
	green "All checks passed ($pass playbooks)"
	exit 0
fi

red "$fail failure(s)"
exit 1
