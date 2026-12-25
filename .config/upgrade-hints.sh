#!/usr/bin/env bash
# templates/base: copy to .config/upgrade-hints.sh. A pin no tool bumps - an
# installer's version, a hand-kept URL - gets a row in .config/upgrade-pins.tsv
# and `make upgrade` prints its newest release: a changelog to read, never a
# write. No file, nothing to do. Needs curl; jq is base's pin.
#
# A row: kind, label, file, sed, target - tab-separated. The sed script prints
# the pinned version from file (`-n` is implicit); target is what kind looks up.
#   github      owner/repo, its latest release tag
#   github-nov  the same, `v` dropped: a registry tag without one
#   pypi        a package, its latest version
#   galaxy      namespace/name, its newest collection version
# A kind a repo needs and this lacks is a case below: copied, then owned.
set -uo pipefail

root=$(git rev-parse --show-toplevel) || exit
cd "$root" || exit

pins='.config/upgrade-pins.tsv'
[[ -f $pins ]] || exit 0

fail=0

# name current latest; an empty one is a failed lookup.
hint() {
	if [[ -z $2 || -z $3 ]]; then
		echo "  $1: lookup failed" >&2
		fail=1
	elif [[ ${2#v} != "${3#v}" ]]; then
		echo "  $1: $2 -> $3"
	fi
}

# Unauthenticated, GitHub allows 60 API calls an hour: GITHUB_TOKEN when set,
# which base.mk takes from gh.
github_latest() {
	local auth=()
	[[ -n ${GITHUB_TOKEN:-} ]] && auth=(-H @-)
	# The token by stdin: an argument is any process's to read.
	curl -fsS "${auth[@]}" "https://api.github.com/repos/$1/releases/latest" \
		<<<"Authorization: Bearer ${GITHUB_TOKEN:-}" | jq -r .tag_name
}

pypi_latest() {
	curl -fsS "https://pypi.org/pypi/$1/json" | jq -r .info.version
}

# The v3 collection endpoint redirects; -L is the API, not a nicety.
galaxy_latest() {
	curl -fsSL "https://galaxy.ansible.com/api/v3/plugin/ansible/content/\
published/collections/index/$1/versions/?limit=1&ordering=-version" |
		jq -r '.data[0].version'
}

echo '==> by hand (hints only)'
# The shape is checked first: an extra or missing tab shifts every column, and
# `read` would hand a path to a lookup as a repo.
# The last row may lack its newline.
while IFS= read -r line || [[ -n $line ]]; do
	[[ -z $line || $line == '#'* ]] && continue
	tabs=${line//$'\t'/}
	if ((${#line} - ${#tabs} != 4)); then
		printf 'upgrade-hints: %s: %d fields, want 5: %s\n' \
			"$pins" "$((${#line} - ${#tabs} + 1))" "$line" >&2
		exit 1
	fi
	IFS=$'\t' read -r kind label file script target <<<"$line"
	cur=$(sed -nE "$script" "$file")
	case $kind in
		github) hint "$label" "$cur" "$(github_latest "$target")" ;;
		github-nov)
			hint "$label" "$cur" "$(github_latest "$target" | sed 's/^v//')"
			;;
		pypi) hint "$label" "$cur" "$(pypi_latest "$target")" ;;
		galaxy) hint "$label" "$cur" "$(galaxy_latest "$target")" ;;
		*)
			echo "upgrade-hints: $pins: unknown kind '$kind'" >&2
			exit 1
			;;
	esac
done <"$pins"

exit "$fail"
