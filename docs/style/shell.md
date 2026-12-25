# Shell style

Whole: this file decides, nothing to fetch. Adapted from [YSAP](https://style.ysap.sh). `shfmt -i 0 -ci` formats,
`shellcheck -x` lints, both in `make check`.

Goals, in order: **never a false success, then a clear error, then short code.**

## This repo

- `#!/usr/bin/env bash`, then `set -uo pipefail` - no `errexit`. Errors are checked where they happen: `cd "$dir" ||
  exit 1`.
- A script that runs several checks records each failure and exits nonzero at the end, so one run reports them all.
- A missing tool fails, never skips.
- `< <(cmd)` hides that `cmd` failed: where an empty read would pass, `wait $! || exit` after it.
- When a caller captures the output, stdout is the result alone; the talk goes to stderr.
- Every `ansible*` call sits behind one stdio guard, `exec </dev/null > >(cat) 2>&1`: it refuses non-blocking stdio,
  which an agent's shell hands it, and has no opt-out.
- A make recipe with a loop or a pipe is a script: no linter reads a recipe. repokit's `.config/make/` copies are
  exempt.
- bash 4.4 or newer: `wait $!` on a `< <(cmd)` needs it, and macOS ships 3.2.
- `errexit` has one exception: a script rendered onto a host as a systemd oneshot, which should fail its unit.
- Scripts start from the repo root: `cd "$(dirname "$0")/.." || exit 1`.

## Working set

- Tabs, ≤80 columns with a tab as 4, one blank line at most.
- `[[ … ]]` for tests; `((…))` / `$((…))` for math; `$(…)` for substitution.
- `foo() { … }`, `local` on every variable inside.
- `if foo; then` / `while foo; do` on one line. Semicolons only in control statements.
- Single quotes for static strings, double when expanding.
- Quote what word-splits: command-position expansions, `"$@"`, `"${arr[@]}"`. Inside `[[ ]]` and right of `=`, bare is
  correct.
- Plain assignment for constants; `declare` only for associative arrays. No `let`, no `readonly`.
- `${name}` only where the braces change what expands; they do not replace quotes.
- Lowercase names; uppercase for exported vars.
- Parameter expansion over forks (`${0##*/}`), builtins over externals: `{1..5}` over `seq`, `for f in *` over `ls`,
  `read` over `awk`. A file is an argument or `<file`, never `cat file |`.
- Arrays for lists; `while IFS= read -r` for newline data.
- No `eval`: arrays, indirect expansion or quoting instead.

## shellcheck

Every warning is fixed in the code. A `# shellcheck disable=SCxxxx` carries a comment saying why.
