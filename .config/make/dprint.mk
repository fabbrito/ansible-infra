# templates/dprint: copy to .config/make/dprint.mk, `include` it after
# base.mk. lefthook.yml's lane over the whole tree: dprint.json says which
# files.
check::
	dprint check --allow-no-files

fmt::
	dprint fmt --allow-no-files

# The plugins move together, so they are one bump. --reload: the registry, not
# the cache. --minimum-dependency-age: the day base's minimum_release_age
# holds to - which only npm plugins carry, so dprint.json ships them, never a
# URL.
.PHONY: bump-dprint preview-dprint

bump: bump-dprint

preview: preview-dprint

bump-dprint:
	dprint config update --yes --reload=plugins --minimum-dependency-age P1D

# The dry run prints the whole new config after the list: the list alone,
# or all of it when dprint fails.
preview-dprint:
	@out=$$(NO_COLOR=1 dprint config update --dry-run \
		--minimum-dependency-age P1D 2>&1) || \
		{ rc=$$?; echo "$$out" >&2; exit "$$rc"; }; \
		sed -n '/^Would update/p' <<<"$$out"
