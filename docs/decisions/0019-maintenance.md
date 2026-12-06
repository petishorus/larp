# 0019 — Keeping LARP working: pinned Arch, a weekly upstream watch, the pin moved on purpose

**Status:** accepted (2026-12-06, by the owner) — builds on [0015](0015-larp-on-wsl.md) and
[0017](0017-box-and-extensions.md) (the Box's promise: backups, updates that are checked).

## Context

LARP 2.0 is in friends' hands. It stands on a rolling release (Arch), on projects whose APIs move
every few months (Hyprland's Lua config, aquamarine, hyprland-plugins, Quickshell), and on Windows
parts nobody can pin (WSL, GPU drivers). Since 0015 the packages come from one day of the Arch
Linux Archive (2026/12/03, written in `bootstrap-root.sh`), which keeps new installs equal to what
was tested. But nothing said when or how that day moves, existing instances never moved with it,
and nothing told the maintainer that upstream had changed or broken something until a friend hit
it.

## Decision

1. **One pin file**, `distros/arch/pins.env`: the archive day (`LARP_ARCHIVE_DATE`) and the
   Hyprland version it gives (`LARP_HYPRLAND`). `bootstrap-root.sh` takes its default from it.
2. **`larp update` moves an instance forward to the pin**, never back: `setup-wsl.sh` rewrites the
   mirror list when the instance's `/etc/larp-archive-date` is older, updates the keyring first,
   then the system; aquamarine and hyprbars rebuild as they already do when their version changes.
   The usual backup comes before, and a failed move puts the old mirror back and fails the update
   (so `larp restore` is offered). An instance installed with a later `-ArchiveDate` keeps it;
   `LARP_ARCHIVE=keep` skips the move.
3. **A weekly upstream watch** (`.github/workflows/upstream.yml`, `tools/arch-build.sh`): LARP's
   Linux side built in an Arch container on the pin and on today's Arch (packages of the base,
   Hyprland version, aquamarine patch, larp-stream, hyprbars, Lua config). One issue labelled
   `upstream` holds the result (broken / blocked / updates / quiet), edited in place, a comment
   only when the state changes, closed when there is nothing new. The pinned build also runs on
   pull requests that touch the Arch side. When everything builds on today's Arch, the workflow
   prepares the move itself: branch `upstream/pin` (yesterday's archive day, its Hyprland), linked
   from the issue.
4. **The pin moves on purpose**, about monthly at most, after a test on a copy of a real instance
   and a hand checklist (`docs/MAINTENANCE.md`); it ships in a patch release. The GPU, WSL and the
   window cannot run in CI, so this test stays human.
6. **Releases are made by CI**: a new `VERSION` on `main` gets its tag and GitHub release, notes
   from its CHANGELOG entry (`.github/workflows/release.yml`).
5. **Dependabot** keeps the GitHub Actions current (monthly, to `next`). Arch packages are not
   handled by Dependabot or Renovate: they move with the pin.

## Consequences

- Friends get what was tested; the maintainer hears about upstream changes from an issue, weekly,
  before users do.
- Moving the pin is work (a test instance, ten minutes by hand); skipping a month is fine, the
  pin only gets older. Security fixes in Arch reach users at the pin's pace, not Arch's.
- WSL, Windows and GPU drivers stay unpinned: breakage there is diagnosed with `larp check` and
  reported with the *Broken after an update* issue form.
- The scheduled run starts from `main` once published; the archive (archive.archlinux.org) being
  slow or down shows as **broken** for a week at most and needs no fix.
