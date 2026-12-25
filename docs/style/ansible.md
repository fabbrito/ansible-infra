# Ansible style

Goals, in order: **no lock-out, then a run that proves itself, then clarity.**

ansible-lint grades at the `production` profile, nothing skipped, and never runs with `--fix`: dprint is YAML's one
formatter.

## Roles

- One role per installable concern, named for what it installs. The consumer's plays order roles; no meta dependencies.
- Role vars carry the role prefix, `register:` and `set_fact:` too. Unprefixed vars are the contract: README table and
  `CHANGELOG.md` in the same commit; read with `| default(...)`, so an unset one reaches the assert.
- `defaults/main.yml` is the public API: say what setting a var buys.
- A default encoding one fleet's domain or mailbox is a bug the next consumer inherits: default empty, then assert.
- A role's own secret is a precondition. An optional feature runs only if its secret is set, and the comment beside that
  key in `defaults/main.yml` says so.
- A task handling a secret: `no_log: true`, and the secret by file, stdin or environment, never an argument: the host's
  process list shows those.
- A rendered file opens with `# Rendered by Ansible - do not edit on host` and its source path. One an operator pastes,
  like the seed, is ASCII only: a mis-encoded byte voids the whole file. Changed seed bytes get a CHANGELOG line: on
  some providers they mean new SSH host keys (ADR-0018).
- Collection dependencies: `galaxy.yml` and `requirements.yml` together. Core floor: `meta/runtime.yml`.

## Converge

- No lock-out: every firewall rule before deny-default, sshd validated before its reload.
- A second converge reports zero changed.
- `--check` survives: `check_mode: false` on a read-only probe, skip tasks that need a package check mode only pretended
  to install.
- Every wait is bounded: `retries`, `timeout`, `lock_timeout`, `async`.
- A handler's notification dies with a failed run, and the next converge notifies nothing. Flush right after the
  notifier. Where a loss would go unseen, compare what is loaded with what is on disk (caddy), or reload every converge
  where that is harmless (sshd).

## Asserts and goldens

| Where          | Mechanism                                                                  |
| -------------- | -------------------------------------------------------------------------- |
| Consumer input | **assert** before the role changes anything: fail loud, name the var       |
| Host state     | **assert** a postcondition read back from the host, never "the role ran"   |
| Our output     | golden: a fixture per template branch, `make golden-update`, read the diff |
| A past bug     | a fixture for the exact bug, once found                                    |

- A new assert is seen failing once, on a wrong value, before it is trusted.
- Its message is the way out: what was read, what was wanted, the var or command that fixes it.
- A template change with no golden diff changed nothing, or has no fixture.
