<!-- Title becomes the merge commit's body: type(scope): subject - lowercase, no trailing period, <= 72 chars. The types and scopes are the gate's, in .config/commitlint.config.mjs.

Terse: cut every word the diff already says. Delete a section with nothing to add.

A paragraph or a bullet is one line, however long: GitHub shows a line break here as one.

Start from the problem, not from the code. A name the reader has not met is explained where it first appears, or left out.

Public: no secret, host, session link, chat or local file. Describe the collection, never who runs it. -->

## What

<!-- What changes in behaviour. The diff says how. Nothing? Say so. -->

## Why

<!-- What made it necessary: the problem, or the decision it enacts. Not what, not how. Closes #123 -->

## Adopting it

<!-- What to set, what the dry run and the second converge should show, what to try on one host first. Also in CHANGELOG.md's Unreleased; a contract change in README.md too. -->

## Notes

<!-- Only what the diff can't say: a gotcha found, something deliberately not done. -->

## Checks

<!-- CI runs `make check`, `make test`, `make sanity` and the build: no box for those. Here, what else proves this change on the last commit: a line each, the check and its result. None? Delete the section. -->
