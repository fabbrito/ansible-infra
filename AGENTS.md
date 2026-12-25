# fabbrito.infra - how to work here

Ansible collection: composable roles for long-lived Debian-family hosts, cloud VMs and boards. It owns no inventory,
vault or host. Public.

**Write terse.** Sacrifice grammar for concision: prose, comments, commits, this file.

## Read first

- Naming anything: `GLOSSARY.md`. Add a term when it settles.
- Changing how something is done: `docs/adr/`. Contradicting one is allowed, quietly is not: name it, and replace it in
  the same PR.
- Writing a role, playbook or fixture: `docs/style/ansible.md`. Shell, or a make recipe: `docs/style/shell.md`.
- Changing what a consumer sets or gets: `README.md` is the contract.
- Editing a golden: `tests/README.md`. A workflow, or a GitHub setting: `docs/REPOSITORY.md`.

## Decide together

Build at the first consumer that needs it. What the request, the code or an ADR leaves open is a question, with a
recommendation.

Settled before code lands, by what reverting costs:

- the contract: unprefixed vars, role names, defaults a consumer relies on
- anything a converge leaves on a host that a later release must read or remove
- the path between Ansible and SSH: firewall and sshd order

Same thing, same name and shape in every role; a deliberate difference gets a comment.

Not every finding needs a fix: fix what happens in practice and is simple to fix, say what is left open. A guard over
secrets or against lock-out keeps its care.

## Hosts are the consumer's

This repo reaches no host. The dry-run and the second converge run in the consumer's repo, on the tag it adopts: hand
over the command. Merging, and GitHub's settings, are the maintainer's.

## Guardrails

- No secrets, host data or consumer data in git: credentials, keys, certificates, hostnames, IPs, the name of a client,
  its vendor or a consuming repo. Nor a description that fits one: state what the collection did wrong, as any host
  would meet it. Issues and PRs count as git.
- Name only what a reader can open: this repo, a URL, a package and its version. Never a chat, a `.tmp/` plan or an
  internal code (`make check-codes` sweeps): restate what was learned there.
- A new authoring doc or tool path joins `galaxy.yml`'s `build_ignore`, or it ships to consumers.

## Where knowledge goes

`code > comments > docs > README`: the lowest that holds it, a link anywhere else. A comment says why, what breaks
otherwise, the gotcha the module hides, never what the task does. `docs/<topic>/`: operators' runbooks. `.tmp/`:
scratch. A decision that outlives the year: an ADR, form in `docs/adr/README.md`. This file: process, no role facts.

## Done

- `make deps && make hooks` once per clone. `make check` green on every commit, `make fmt` fixes what it can, `make
  help` lists the rest. Never bare `lefthook run`. CI also runs `make test`, `make sanity` and `make build-check`: run
  the one your change touches.
- A rule a machine can check becomes a lane: `lefthook.yml` and the Makefile. A new kind of file means one too.
- `type(scope): subject`, subject-only by default. AI co-authored: `Co-Authored-By:` naming the model, never a session
  link.
- A PR or issue body starts from its `.github/` template: `gh` given a body skips it silently. An issue you take on, you
  assign to yourself first.

## Releases

- A release is a PR that stamps `galaxy.yml` and turns the CHANGELOG's `## Unreleased` into `## x.y.z`: merging it
  publishes. Preview: `scripts/notes.sh x.y.z`.
- Any other PR leaves the version alone and writes what a consumer must do or will see under `## Unreleased`.
- Major, under "Changed": a new required var, an unsafe default, a renamed role.
- Minor, under "Added": a var only an opt-in reads.
