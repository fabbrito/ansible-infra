# templates/actions: copy to .config/make/actions.mk, `include` it after
# base.mk. lefthook.yml's lanes over every workflow.
check::
	actionlint
	pinact run --fix=false --no-api
	zizmor --offline .

# Every action to its newest release's sha, a day old at least (-m: days):
# base's minimum_release_age in pinact's flag. Reaches GitHub's API.
# actionlint then reads what moved.
.PHONY: bump-actions preview-actions

# base.mk's gh_token: gh's, or none and a warning.
bump-actions preview-actions: export GITHUB_TOKEN ?= $(gh_token)

bump: bump-actions

preview: preview-actions

bump-actions:
	pinact run -u -m 1
	actionlint

# --diff exits 1 when an action would move - a finding, not a failure.
preview-actions:
	pinact run -u -m 1 --diff || (($$? == 1))
