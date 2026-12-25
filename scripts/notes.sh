#!/usr/bin/env bash
# A release's notes to stdout: its CHANGELOG.md section, then the
# requirements.yml block a consumer pins.
#   ./scripts/notes.sh 1.0.2
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

die() {
	printf 'notes: %s\n' "$*" >&2
	exit 1
}

version=${1-}
if [[ -z $version ]]; then
	printf 'usage: %s <x.y.z>\n' "$0" >&2
	exit 2
fi

re_heading='^## ([0-9]+\.[0-9]+\.[0-9]+)$'
found=false
section=''
prev=''
while IFS= read -r line; do
	if [[ $line =~ $re_heading ]]; then
		if $found; then
			prev=${BASH_REMATCH[1]}
			break
		fi
		[[ ${BASH_REMATCH[1]} == "$version" ]] && found=true
		continue
	fi
	$found && section+=$line$'\n'
done <CHANGELOG.md
$found || die "CHANGELOG.md has no '## $version'"
[[ $section == *[![:space:]]* ]] || die "CHANGELOG.md: '## $version' is empty"

slug=$(awk '$1 == "repository:" { print $2 }' galaxy.yml)
slug=${slug#https://github.com/}
[[ -n $slug ]] || die 'galaxy.yml has no repository'

# The heading's blank line goes; the section's own last one stays.
printf '%s' "${section#$'\n'}"
cat <<NOTES
## Use it

\`\`\`yaml
# requirements.yml, in the consuming repo
collections:
  - name: git+https://github.com/$slug.git
    type: git
    version: v$version # a tag, never a branch
\`\`\`
NOTES

if [[ -n $prev ]]; then
	printf '\n**Full changelog**: https://github.com/%s/compare/v%s...v%s\n' \
		"$slug" "$prev" "$version"
fi
