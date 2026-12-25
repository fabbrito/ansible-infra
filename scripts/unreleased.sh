#!/usr/bin/env bash
# release.yml's question: does galaxy.yml name a version to publish? check.yml
# asks it on every PR too: past the merge, a bad stamp is already published.
#   ./scripts/unreleased.sh
# Prints `new=x.y.z`, or `new=` when it is released, as a GitHub step output.
# Reads origin's tags, so it is no lane: a commit needs no network.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

die() {
	printf 'unreleased: %s\n' "$*" >&2
	exit 1
}

part='(0|[1-9][0-9]*)'
version=$(sed -nE "s/^version: ($part\.$part\.$part)$/\1/p" galaxy.yml)
[[ -n $version ]] || die 'galaxy.yml has no x.y.z version'

refs=$(git ls-remote --refs --tags origin 'refs/tags/v*') ||
	die 'cannot list tags on origin'
# No tag at all reads as an empty highest, which any version is above.
highest=$(sed -nE 's|.*refs/tags/v([0-9]+\.[0-9]+\.[0-9]+)$|\1|p' <<<"$refs" |
	sort -V | tail -1)

if [[ $version == "$highest" ]]; then
	echo 'new='
	exit 0
fi
[[ $(printf '%s\n%s\n' "$highest" "$version" | sort -V | tail -1) == "$version" ]] ||
	die "galaxy.yml has $version, but v$highest is out: rebase, or stamp above it"

# Left there, an entry ships in this version and its notes omit it.
pending=$(sed -n '/^## Unreleased$/,/^## [0-9]/{/^## /d;/[^[:space:]]/p}' \
	CHANGELOG.md)
[[ -z $pending ]] ||
	die "$version is unpublished: move CHANGELOG.md's Unreleased into it"

echo "new=$version"
