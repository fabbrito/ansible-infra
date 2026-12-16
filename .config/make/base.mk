# templates/base: copy to .config/make/base.mk, `include` it first - that is
# what makes Bash and -uo pipefail every recipe's, a repo's own included.
SHELL := /bin/bash
.SHELLFLAGS := -uo pipefail -c

ifeq ($(shell command -v mise),)
$(error mise not on PATH - https://mise.jdx.dev, then make deps)
endif
# Recursive: expanded per recipe, so a bump's pins reach `fmt` and `check`.
# A colon per path, none when mise prints nothing: an empty entry is `.`.
orig_path := $(PATH)
export PATH = $(shell mise bin-paths | sed 's/$$/:/' | tr -d '\n')$(orig_path)

.PHONY: deps hooks

##@ Tools and hooks

# Double-colon: a repo appends its own `deps::`, without `##` or help lists it
# twice. Plain `deps:` is a make error.
deps:: ## install the pinned tools and collections
	mise install

# Hooks do not travel with the tree. mise exec installs lefthook if make deps
# has not run.
hooks: ## install lefthook's hooks for this clone
	@git config --unset core.hooksPath || true
	mise exec -- lefthook install
	@echo 'hooks enabled - skip one commit with LEFTHOOK=0'

##@ Gate

# The whole tree, plain commands, not `lefthook run`. Double-colon: lanes append.
.PHONY: check fmt

check:: ## every lane over the whole tree, read only
	lefthook validate
	.config/make-phony.sh

fmt:: ## the same lanes, writing - never stages
	@:

##@ Upgrade

# APPLY=1 is the only way to write; a typo is refused rather than read as yes.
APPLY ?=
ifneq ($(filter-out 1,$(APPLY)),)
$(error APPLY is 1 or unset, got '$(APPLY)')
endif

# A template appends `bump: bump-x` and `preview: preview-x`: include order is
# run order. Hints never write, so they run either way, first.
.PHONY: upgrade bump preview upgrade-guard upgrade-hints bump-mise preview-mise

upgrade: upgrade-hints $(if $(APPLY),bump fmt check,preview) ## preview pin bumps; APPLY=1 bumps, formats and checks

bump: upgrade-guard bump-mise

preview: preview-mise

# --bump: a pin is exact. --no-global: not the global config's. prune is
# global: every version no tracked config pins goes, not after prune_after's
# grace.
bump-mise:
	mise upgrade --bump --no-global
	mise prune -y -q

preview-mise:
	mise outdated --bump --no-global

# Pins no tool bumps - an installer's version, a hand-kept URL - in
# .config/upgrade-pins.tsv: a changelog to read, never a write.
upgrade-hints: export GITHUB_TOKEN ?= $(shell gh auth token 2>/dev/null)
upgrade-hints:
	.config/upgrade-hints.sh

# The diff is the bumps: untracked files are in no diff. One line - a `test ... ||`
# alone is a syntax error, make giving each line its own shell.
upgrade-guard:
	@test -z "$$(git status --porcelain --untracked-files=no)" || \
		{ echo 'upgrade: the tree is dirty; commit first' >&2; exit 1; }
