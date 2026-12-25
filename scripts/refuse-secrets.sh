#!/usr/bin/env bash
# Credentials never enter git: ./scripts/refuse-secrets.sh
#
# The index and untracked files, not the disk: .gitignore names every pattern
# below, so a hit means `git add -f`. No vault, encrypted or not: this repo
# has none (AGENTS.md > Guardrails).
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

fail=0
# KEY.PEM is a key too.
shopt -s nocasematch

# -z: git quotes a non-ASCII path, and the match below stops matching.
while IFS= read -r -d '' file; do
	case ${file##*/} in
		.env.example | *.pub) ;;
		.env | .env.* | *.env | .vault_pass* | vault.y*ml | *.vault.y*ml | \
			*.decrypted* | *.pem | *.key | *.crt | *.cer | *.p12 | *.pfx | \
			id_rsa* | id_dsa* | id_ecdsa* | id_ed25519*)
			echo "$file: a credential's name; git rm --cached it" >&2
			fail=1
			;;
	esac
done < <(git ls-files -z --cached --others --exclude-standard)
# A failed list reads as no files.
wait $! || fail=1

exit "$fail"
