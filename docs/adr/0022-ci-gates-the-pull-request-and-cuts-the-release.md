# 22. CI gates the pull request and cuts the release

- Status: accepted

## Chosen

- **Per commit:** the pre-commit hook runs the gate's lanes, and a second hook grades the commit message.
- **Per pull request:** CI runs every lane over the whole tree, then sanity, the goldens and the collection build. The
  default branch takes nothing else: no push, no merge without a green run.
- **Per release:** a merge that moves the collection's version is the release. CI gates that commit again, tags it and
  publishes it, with the changelog's section as the notes. No approval step follows the merge, and there are no
  prereleases.

CI holds no secret. Every job only reads, except the one that publishes, and that one runs nothing the gate installed. A
fork's run waits for the maintainer's approval. Actions are pinned by commit.

## Why

A gate run by hand is a claim, and nothing shows whether it ran. A release cut by hand depended on one machine and
pushed past review to the default branch. The tag is what converges hosts we never see, so what goes into it should be
what a reviewed merge holds, and nothing else.

Turned down: an approval after the merge, which the review already was. A draft, because only a published release reads
as the latest. Prereleases, a second release path to keep: a pin is deliberate, so nothing reaches a host by itself.

## Cost

Merging is publishing: a wrong version merged is a wrong version released, and the fix is the next one. It ships before
any host has converged it, so a risky change to sshd or the firewall says what to try on one host first.

A release that failed is published by the next merge, from that commit: a fix made meanwhile belongs in the unpublished
version's changelog section, or the notes omit it.

The publishing job can write to the repository. A workflow edited to misuse it passes the check it wrote, so for the
workflows review is the gate.

The branch, tag, action and approval rules live in the forge's settings, where no lane sees them drift.

The gate now depends on a runner. While it is down nothing merges and nothing ships.

## Reverses

A release that needs something CI must not hold - a signing key, a registry token. The publishing job is then split from
the merge, behind an approval. Or a runner that cannot run a leg this collection needs.
