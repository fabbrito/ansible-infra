# Repository settings

The maintainer's, by hand: no workflow holds them, and the workflows assume them. For a public repository, a fork's pull
request runs `check` too — after the maintainer approves it, with a read-only token and no secrets.

- **Actions**: GitHub's own actions and the ones listed below only, each pinned by full sha (`make bump-actions` moves
  the pins). The workflow token reads, never approves.
- **Ruleset** (`.github/rulesets/main.json`): the default branch takes no push but a merged PR with `check` green on
  what it merges, no force-push, no deletion, no bypass. A PR runs its own copy of `check`, so one that edits `.github/`
  passes a check it wrote: there, review is the gate: `.github/CODEOWNERS` asks for it, nothing enforces it.
- **Tags** (`.github/rulesets/v-tags.json`, and immutable releases): a `v*` tag never moves and never goes. No rule on
  who creates one: CI's own token does.
- **Security**: secret scanning with push protection, vulnerability alerts, private vulnerability reporting. Dependabot
  raises alerts only; `make upgrade` does the bumps.
- **Merges** delete their branch.

In order — `selected` comes before its list. The ruleset requires `check` on branch creation too, so it goes on after
the default branch exists on GitHub, and after a workflow with a `check` job:

```sh
r=repos/fabbrito/ansible-infra
gh api -X PUT $r/actions/permissions -F enabled=true -f allowed_actions=selected \
  -F sha_pinning_required=true
# Every action a workflow uses that GitHub does not own.
gh api -X PUT $r/actions/permissions/selected-actions --input - <<<'{
  "github_owned_allowed": true, "verified_allowed": false,
  "patterns_allowed": ["jdx/mise-action@*", "astral-sh/setup-uv@*"]}'
gh api -X PUT $r/actions/permissions/workflow -f default_workflow_permissions=read \
  -F can_approve_pull_request_reviews=false
gh api -X PUT $r/actions/permissions/fork-pr-contributor-approval \
  -f approval_policy=all_external_contributors
gh api -X PATCH $r --input - <<<'{"delete_branch_on_merge": true, "has_wiki": false,
  "security_and_analysis": {"secret_scanning": {"status": "enabled"},
  "secret_scanning_push_protection": {"status": "enabled"}}}'
gh api -X PUT $r/vulnerability-alerts
gh api -X PUT $r/private-vulnerability-reporting
gh api -X PUT $r/immutable-releases
for f in .github/rulesets/*.json; do gh api -X POST $r/rulesets --input "$f"; done
```

A ruleset change is another run of its file through `gh api -X PUT $r/rulesets/<id>`. A setting changed by hand lands
here too, so the commands stay what the repository is.
