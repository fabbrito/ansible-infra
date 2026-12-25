# Changelog

All notable changes to `fabbrito.infra`. The version here, the version in `galaxy.yml`, and the git tag move together -
consumers pin the tag, so a change that is not released is a change nobody gets. It waits under Unreleased.

A released tag is never repointed. 1.0.0 moved while the repo was private and nothing pinned it; going public ended
that, and the next correction is 1.0.1.

## Unreleased

Nothing to set. Try one host first: a dry run, then two converges, the second at `changed=0`.

### Added

- `tailscale`: `tailscale_advertise_routes` and `tailscale_accept_dns`, applied on every converge, to a joined host too.
  Unset, nothing changes; once set, the same flag in `tailscale_up_args` is redundant. Any route turns IP forwarding on,
  and it stays on when the routes go. An IPv6 route is refused on a host that would lose its own IPv6 default route to
  it.

### Changed

- `sshd`: reloads on every converge, still `changed=0` when its files did not move. A hand edit left on disk goes live,
  so before the first converge read `sudo sshd -G` (`-T` before OpenSSH 9.3): `listenaddress`, `allowusers`,
  `allowgroups`.
- `sshd`: refuses to reload when the config on disk would move sshd to a port it does not listen on yet. The error says
  how to move it.
- `sshd`: the `Reload sshd` handler is gone. A role that notifies it fails; reload ssh in that role instead.

### Fixed

- `sshd`: a run stopped by the effective-config assert lost its reload, and the next one passed with sshd still on the
  old config.
- `firewall`: a port set through `ListenAddress` is found and rate-limited. Before, only `Port` counted, and
  deny-by-default could close the port sshd was on.
- `caddy`: a reload that failed is retried by the next converge, and `--check` reports it. Before, an unchanged
  Caddyfile notified nothing and caddy kept its old config. Not caught: a failed reload that only a renewed certificate
  needed.
- `tailscale`: the auth key goes in on stdin. Before, the host's process list showed it while the join waited: rotate a
  reusable key used on a host others log in to.
- `tailscale`: a join that fails says why. Before, the reason was hidden with the key.

## 2.6.0

### Changed

- Collection floors: `community.docker` to 5.4.2, `community.general` to 14.1.0. Same majors.
- `rclone`: the pinned `.deb` table moves to v1.76.1, hashes taken from the signed `SHA256SUMS`.
- `monitoring`: Dozzle to v11.6.3.

## 2.5.0

### Changed

- Collection floors: `community.general` to 14.0.1 (`<15`, a new major), `community.docker` to 5.4.0, `ansible.posix` to
  2.2.2. A consumer on `community.general` 13 upgrades it before adopting this tag.
- `rclone`: the pinned `.deb` table moves to v1.76.0, hashes taken from the signed `SHA256SUMS`.
- `monitoring`: Beszel hub and agent to 0.21.2, Dozzle to v11.5.0.

## 2.4.0

### Changed

- `rclone`: the pinned `.deb` table moves to v1.75.2, hashes taken from the signed `SHA256SUMS`.
- `monitoring`: Beszel hub and agent to 0.21.1, Dozzle to v11.4.0.

## 2.3.1

### Fixed

- `firewall`: `--check` on a host without ufw no longer fails. The dry run only plans the install, so the rules and the
  deny-default flip wait for a real converge instead of calling a binary that is not there.

## 2.3.0

### Added

- `journal`: `journal_location: root` keeps the journal on the root disk, for a host with no storage volume. The
  default, `volume`, is unchanged, and an unset `storage_path` is still refused there. Switching to `root` removes the
  bind mount. Both modes now read back that journald ends on `Storage=persistent`.

### Fixed

- `os`, `update` playbook: apt waits up to 600s for its lock. On a board's first boot unattended-upgrades held it past
  the 60s default, and the converge failed.
- `os`, `sshd`: the predecessor collection's drop-ins are removed. Its sshd hardening sorted first and silently won; its
  NTP servers and unattended-upgrades origins added to ours.

### Upgrading from the predecessor collection

Its contract vars map onto `deploy_user`, `deploy_authorized_keys`, `preflight_min_major` (now per distribution) and
`preflight_assert_hostname`; point `ansible_user` at `deploy_user`. `host_kind` is new and required. There is no
baseline play: compose `preflight`, `os`, `sshd` and the rest (ADR-0016).

## 2.2.0

### Changed

- `os`: `python3-debian` leaves `os_apt_packages`; no role needs it now. A host that has it keeps it. A consumer role on
  `ansible.builtin.deb822_repository` installs it itself.
- `docker`, `caddy`: the apt signing key is pinned by sha256 (`docker_apt_key_sha256`, `caddy_apt_key_sha256`) and the
  repo is a file the role writes, so a fresh host survives `--check` without `python3-debian`. The key moves to
  `/etc/apt/keyrings/<name>.asc`; the old dearmored key is removed. On a vendor key rotation the converge fails at the
  download: verify the new fingerprint, set the hash, converge.

## 2.1.0

### Changed

- `tailscale`: `tailscale_auth_key` is optional. Unset, the role installs Tailscale and leaves the join to the operator;
  set, a host off the tailnet joins, so vault a reusable key. A joined host no longer needs the key at all.

### Fixed

- `os`: `os_timezone` is set as its canonical zone, so an alias no longer flips. On Debian 13 a tzdata upgrade relinks
  `UTC` to `Etc/UTC`, and every later converge flipped it back. A name that is not a zone now fails before the role
  changes anything.
- `os`: the swap sysctls survive a reboot. They went to `/etc/sysctl.conf`, which Debian 13 no longer reads at boot, so
  after a reboot the kernel defaults stood and the next converge changed them back. They now live in
  `/etc/sysctl.d/60-infra-swap.conf`; the role removes its lines from `/etc/sysctl.conf`, where Ubuntu would read them
  after the drop-in, and reads back what the next boot applies.
- `caddy`: `http://` routes converge. They take no `tls`, and neither ask for `caddy_acme_email` nor render a `tls`
  line; the access log is named without the scheme, which had made it a missing directory. `tls` on an `http://` route
  is refused.
- `seed`: user-data is ASCII-only, asserted after render; `deploy_authorized_keys` must be ASCII too. A pasted em dash
  reached a provider mis-encoded, and cloud-init dropped the whole seed with only a warning: no deploy user.
- `firewall`: the read-back assert parses again. An unquoted `Default: deny` made one condition a YAML mapping, which
  ansible-core rejects, failing every converge after ufw came up.
- `caddy`: `--check` on a host without Caddy no longer fails: the install, and every task needing the package's user,
  `/etc/caddy` or binary, are skipped until a real converge.
- `docker`: `--check` on a host without Docker no longer fails: the dry run adds no apt repo, so the install and the
  docker group are skipped until a real converge.
- `docs/seed`: DigitalOcean's user-data field is Additional Options → Startup scripts.

## 2.0.0

### Added

- `preflight`: read-only checks before any role changes the host - platform floor per distribution, ARMv6 refused, no
  root login, OpenSSH present, cloud-init finished, minimized image reported. Board-only: device tree present, hostname
  matches the inventory, break-glass warning.
- `os`: `jq` installed; `avahi-daemon` on boards; NTP servers via `os_ntp_servers`; extra unattended-upgrades origins
  via `os_unattended_origins`. Asserts its inputs and reads back swap, timezone, reboot time and NTP servers.
- `sshd`: the hardening drop-in, moved out of `os`. The merged config is validated before the reload, and the effective
  config is asserted, so an earlier drop-in that overrides ours fails the converge.
- `firewall`: refuses a host with `netfilter-persistent`. Rate-limits the ports the effective sshd config listens on,
  not a fixed 22. Reads back ufw active, deny-default and the limits.
- `fail2ban`: refuses to run with ufw inactive, since it bans through ufw. Reads back the `sshd` and `recidive` jails as
  loaded, which a service reporting active does not prove.
- `rclone`: amd64, arm64 and armhf from a per-arch pinned `.deb` table (`rclone_debs`), bumped to v1.75.1.
  `rclone_crypt_target` moves the `r2crypt` wrapper off `r2:backups`. Reads back the installed version and `rclone.conf`
  mode 0600.
- `journal` and `playbooks/journal.yml`: the journal bind-mounted onto a storage volume at `storage_path`, a new
  contract var. Asserts the volume mounted, and reads back the bind from the same device.
- `network` and `playbooks/network.yml`: a board's fixed LAN address beside DHCP, through a NetworkManager keyfile.
  `network_address` is a new contract var. Refuses a vm, and a board without NetworkManager or the interface; reads back
  the address.
- `tailscale` and `playbooks/tailscale.yml` (hosts in the `tailscale` group): Tailscale's apt repo, `/ubuntu` or
  `/debian` by distribution, and a join with `--accept-dns=false`. `tailscale_auth_key` is asserted; reads back the host
  on the tailnet.
- `seed` and `playbooks/seed.yml`: renders a cloud-init seed for one host, creating `deploy_user` with
  `deploy_authorized_keys`. A board gets `user-data` and `meta-data` for its boot partition; a vm gets `user-data` for
  the provider, keeping the provider's default user.

### Changed

- `host_kind` (`board` | `vm`) is a new required contract var, asserted by `preflight`.
- `os` no longer touches sshd; add `sshd` after it to keep the hardening.
- `os` no longer upgrades or reboots during a converge: unattended-upgrades is the only upgrader and rebooter, and
  `playbooks/update.yml` is the explicit catch-up.
- `os` swap is opt-in: `os_swap_enabled` defaults to `false`. Set it on small VMs that relied on the old default.
- `os` writes its unattended-upgrades settings to a `52infra-unattended-upgrades` drop-in, no longer overwriting
  `20auto-upgrades` and `50unattended-upgrades`. Timers run daily on a VM and weekly on a board.
- `sshd` on a board refuses root login (`PermitRootLogin no`); a VM keeps key-only root as break-glass. Set
  `sshd_permit_root_login` to override.
- `ufw` role renamed `firewall`; vars `ufw_*` → `firewall_*`. `os` no longer installs `ufw`, `firewall` does.
- `rclone` requires its three R2 credentials and fails naming the missing ones, instead of installing without a remote.
  Add it to the plays of hosts that back up. `rclone_deb_sha256` is replaced by `rclone_debs`.
- `playbooks/baseline.yml` is removed: consumers compose the roles per group (README, "Use"). Replace `import_playbook:
  fabbrito.infra.baseline` with a play listing `preflight`, `os`, `sshd`, `firewall`, `fail2ban`, and `docker`/`rclone`
  where the host needs them.

### Upgrading from 1.x

- **Restore the package's `50unattended-upgrades` on every host 1.x converged.** 1.x overwrote it with a frozen
  security-only origin list; 2.0 leaves it to the package, so a 1.x host never picks up an origin a later package adds.
  Do not just delete it: dpkg never restores a deleted conffile, and without it Ubuntu upgrades nothing at all.

  ```bash
  sudo rm /etc/apt/apt.conf.d/50unattended-upgrades
  sudo apt-get install --reinstall -o Dpkg::Options::=--force-confmiss unattended-upgrades
  ```

  `20auto-upgrades` can stay: 1.x wrote the package's own defaults there.

## 1.2.0

### Changed

- `os` no longer names the box unless asked to. `os_hostname` previously defaulted to a derivation over
  `os_hostname_domain`, so a consumer who set neither still got the bare inventory key written to the host - renaming a
  box already carrying an FQDN, and rewriting the `127.0.1.1` entry the cloud image ships, on a converge that reported
  green. Both vars now default to empty and the hostname tasks skip together, which is what the README already claimed
  the row did.
- Minor rather than major: nothing became required, and the only behaviour that moved is the case that was wrong. A
  fleet that wants the old bare-key naming asks for it explicitly with `os_hostname: "{{ inventory_hostname }}"`.
- `os_hostname` is now the per-host override rather than a derived value - set it or `os_hostname_domain`, not both.

## 1.1.0

### Changed

- `bootstrap` asserts `deploy_authorized_keys` is defined and non-empty, before it creates anything. Empty was the case
  worth closing: the key loop was a no-op over `[]`, so the play went on to grant passwordless sudo and exited
  **green**, leaving an account nobody holds a key for on a box that reports itself converged. Unset died at the key
  loop instead, after the account existed but before the sudoers write.
- Minor rather than major, deliberately: the README contract already listed the var as required, so the contract did not
  move - only its enforcement. No converged fleet can be running with it empty either, because such a host was never
  reachable as `deploy_user` to begin with.

## 1.0.1

- Citations in rendered files are qualified with the collection. `# Source:` paths, ADR references and `docs/` pointers
  now read `fabbrito.infra …`; unqualified, they resolved against the consuming repo's own tree, where `ADR-0006` is
  somebody else's decision and `roles/caddy/…` is somebody else's role. Affects the bytes of every rendered file, so the
  goldens moved with it.
- A `v*` tag now fails CI unless it matches `galaxy.yml`'s version. An installed tree records no git ref, so the version
  a consumer compares their pin against is `MANIFEST.json`'s; a tag that disagrees reaches them as "pinned X, installed
  Y", which no reinstall can fix. It also means a moved tag installs clean and matches - undetectable downstream, so
  this side is the only one that can refuse it. `make tag-check TAG=v1.0.1` runs the same guard before you tag.
- ADR-0011 records that distribution is a git tag and there is no Galaxy publish, along with the three things that would
  reopen it. The argument that publishing was needed for a downstream collection to depend on this one is false and the
  ADR says so: git dependencies resolve transitively, tested.

## 1.0.0

Initial extraction from the consumer repo these roles grew in, so a second team can take the same baseline without
taking the fleet it was written for.

### Roles

- `os` - apt baseline, swap before the upgrade that would OOM without it, hostname/FQDN, timezone, unattended-upgrades
  with a per-host reboot minute.
- `ufw` - declared ingress and an SSH rate-limit opened **before** the deny-default flip, so a converge cannot lock the
  host out.
- `fail2ban` - sshd and recidive jails, banning through ufw.
- `docker` - engine, compose v2, an optional registry login, and a weekly prune timer scheduled clear of the backup
  window.
- `rclone` - pinned upstream `.deb` verified by checksum, plus an R2 remote rendered only when its credentials exist.
  The `r2crypt` wrapper is both-passwords-or-neither, asserted and enforced at render.
- `caddy` - the TLS edge from the official apt repo: route schema, Cloudflare origin certs, derived proxy trust, and URI
  redaction on both loggers.
- `monitoring` - Beszel hub and agent plus Dozzle, loopback-bound, reached over an SSH tunnel. Asserts an admin
  identity, since an admin-less hub answers unauthenticated, and asserts the agent's key whenever its token is set.

### Playbooks

- `baseline` - the five baseline roles in their load-bearing order; consumers `import_playbook` it.
- `bootstrap` - one-time creation of the deploy user on a fresh box. Addressed by `-e target=<host>`, not `-l`.
- `update` - serial apt upgrade with a reboot when required.

### Gates

Static only - this repo owns no inventory and reaches no host, so the dry-run and second-converge legs stay the
consumer's ([ADR-0003](docs/adr/0003-the-gate-is-static-checks-and-a-second-converge.md)).

- `make check` - formatting, playbook syntax, `ansible-lint` at the production profile, `shellcheck`, collection build.
  The pre-commit hook runs it, so every commit leaves it green.
- `make sanity` - `ansible-test sanity`. CI only; a cold run builds a venv per supported Python.
- `make test` - golden renders. Fixtures go through the real templates and the bytes are diffed against checked-in
  expectations. It catches what the other two structurally cannot: a config that is _valid_ and says the wrong thing -
  proxy trust on a host nothing fronts, a body cap clamped by a matcher-less default, an agent rendered with an empty
  token.

### Licensing and identity

- **Apache-2.0.** The pre-release tree said "All rights reserved".
- **The namespace is `fabbrito`**, matching the GitHub account that owns the repo - Galaxy grants namespaces from that
  identity, so a mismatch would have blocked any future publish. Every FQCN is `fabbrito.infra.*`.

### Installing

The consuming repo must declare `collections_path` in its `ansible.cfg` before installing. An install into a path
Ansible does not search leaves every `fabbrito.infra.*` FQCN unresolvable. See README, "Install".

The repo is public and installs over `https`, so no deploy key is needed - which is what makes it fetchable from a CI
runner. `git+ssh` still works.
