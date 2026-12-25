#!/usr/bin/env bash
# This repo's own bumps: ./scripts/upgrade-tooling.sh [apply|major]
#
# make upgrade's `preview-repo` / `bump-repo`, after base.mk's mise and
# dprint.mk's plugins; base.mk refuses a dirty tree, then formats and gates.
# Image tags follow their registry to the highest tag shaped like the pinned
# one, once its build is as old as minimum_release_age; a major is held (a 0.x
# minor counts) unless `major`. Rows: .config/upgrade-images.tsv. Needs jq and
# crane.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

apply=${1:-}
fail=0
pins='.config/upgrade-images.tsv'

case $apply in
	'' | apply | major) ;;
	*)
		echo 'usage: upgrade-tooling.sh [apply|major]' >&2
		exit 1
		;;
esac

# file var: var's tag, quoted or bare.
tag() {
	sed -nE "s/^$2: \"?([^\" ]+)\"?.*/\1/p" "$1"
}

# The age in days base.toml's mise holds every release to.
mise_base='.config/mise/conf.d/base.toml'
age_days=$(sed -nE 's/^minimum_release_age = "([0-9]+)d".*/\1/p' \
	"$mise_base")
if [[ -z $age_days ]]; then
	echo "upgrade-tooling: no minimum_release_age in days in $mise_base" >&2
	exit 1
fi
min_age_s=$((age_days * 86400))
printf -v now '%(%s)T' -1

# version: its breaking-change series - the leading number, or for 0.x the
# minor too, since 0.x minors break.
series() {
	local v=${1#v}
	if [[ ${v%%.*} == 0 ]]; then
		echo "${v%.*}"
	else
		echo "${v%%.*}"
	fi
}

# version...: the highest, by version sort.
newest() {
	printf '%s\n' "$@" | sort -V | tail -n 1
}

# tag: an anchored regex for tags of its shape. Digit runs vary, the rest is
# literal: `v` and `-alpine` stay, `latest` and `-rc1` fall out.
tag_regex() {
	local re=${1//./\\.}
	re=$(sed -E 's/[0-9]+/[0-9]+/g' <<<"$re")
	echo "^$re\$"
}

# repo tag: the highest tag of tag's shape.
latest_tag() {
	local re t tags=()
	re=$(tag_regex "$2")
	while IFS= read -r t; do
		[[ $t =~ $re ]] && tags+=("$t")
	done < <(crane ls "$1")
	# A listing cut short would offer an older tag as the newest.
	wait $! || return 1
	((${#tags[@]})) || return 1
	newest "${tags[@]}"
}

# file var old new: the var's value in file. Matched by var, since the hub
# and the agent share a number.
set_var() {
	sed -i -E "s/^($2: \"?)$3(\"?)( |\$)/\1$4\2\3/" "$1"
}

# label repo cur file var [new]: bump one image tag; a follower passes its
# leader's tag as new, skipping the lookup. Records the tag kept in `picked`.
declare -A picked
bump_image() {
	local label=$1 repo=$2 cur=$3 file=$4 var=$5 new=${6:-}
	local config created ts src
	local note=''
	if [[ -z $new ]]; then
		if ! new=$(latest_tag "$repo" "$cur"); then
			echo "  $label: $repo: lookup failed, or no tag like $cur" >&2
			fail=1
			return
		fi
	fi
	picked[$label]=$cur
	[[ $(newest "$cur" "$new") != "$cur" ]] || return
	if ! config=$(crane config "$repo:$new"); then
		echo "  $label: $repo:$new has no config" >&2
		fail=1
		return
	fi
	created=$(jq -r '.created // empty' <<<"$config")
	src=$(jq -r '.config.Labels["org.opencontainers.image.source"] // empty' \
		<<<"$config")
	if ! ts=$(date -d "$created" +%s 2>/dev/null); then
		echo "  $label: $repo:$new unreadable build date '$created'" >&2
		fail=1
		return
	fi
	[[ $(series "$cur") != "$(series "$new")" ]] && note=' (major)'
	echo "  $label: $cur -> $new$note${src:+ $src}"
	picked[$label]=$new
	[[ -n $apply ]] || return
	if [[ -n $note && $apply != major ]]; then
		echo "  $label: major, held"
		picked[$label]=$cur
	elif ((now - ts < min_age_s)); then
		echo "  $label: younger than ${age_days}d, skipped"
		picked[$label]=$cur
	else
		set_var "$file" "$var" "$cur" "$new"
	fi
}

if [[ ! -r $pins ]]; then
	echo "upgrade-tooling: cannot read $pins" >&2
	exit 1
fi
if ! crane version >/dev/null 2>&1; then
	echo "upgrade-tooling: needs crane (mise's: make deps)" >&2
	exit 1
fi

echo '==> images'
# The last row may lack its newline.
while IFS=$'\t' read -r kind label file var repo leader || [[ -n $kind ]]; do
	[[ -z $kind || $kind == '#'* ]] && continue
	cur=$(tag "$file" "$var")
	if [[ -z $cur ]]; then
		echo "  $label: no $var in $file" >&2
		fail=1
		continue
	fi
	case $kind in
		image) bump_image "$label" "$repo" "$cur" "$file" "$var" ;;
		# Held when its leader is held: one release.
		follow)
			lead=${picked[$leader]:-}
			if [[ -z $lead ]]; then
				echo "  $label: leader $leader did not run" >&2
				fail=1
			elif [[ $lead != "$cur" ]] &&
				! crane manifest "$repo:$lead" >/dev/null 2>&1; then
				echo "  $label: $repo has no $lead, held" >&2
				fail=1
			else
				bump_image "$label" "$repo" "$cur" "$file" "$var" "$lead"
			fi
			;;
		*)
			echo "upgrade-tooling: $pins: unknown kind '$kind'" >&2
			exit 1
			;;
	esac
done <"$pins"

exit "$fail"
