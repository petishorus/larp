# Maintaining Nakaniwa

Nakaniwa stands on projects that move every week: Arch Linux is a rolling release, Hyprland and
Quickshell change their APIs often, WSL and the GPU drivers update themselves on Windows. This page
says how Nakaniwa stays working anyway: what is pinned, what watches upstream, and the routines
(weekly, monthly, per release). The policy behind it is decision
[0019](decisions/0019-maintenance.md).

## The principle: pinned, watched, moved on purpose

- **Pinned.** Every Arch package comes from one day of the Arch Linux Archive, written in
  [`distros/arch/pins.env`](../distros/arch/pins.env). A friend who installs Nakaniwa in three months
  gets exactly what was tested, not whatever Arch shipped that morning.
- **Watched.** Every Monday the [`upstream`](../.github/workflows/upstream.yml) workflow builds
  Nakaniwa's Linux side on the pinned Arch *and* on today's Arch, and keeps one GitHub issue labelled
  `upstream` up to date. Breakage is seen there first, not on a friend's PC.
- **Moved on purpose.** The pin moves when someone has tested the new date (about once a month,
  or for a fix or a feature that needs newer packages). `naka update` then brings each instance
  forward to the new date, after its usual backup.

## What Nakaniwa depends on

| Dependency | How it is held | Where | What breaks when it moves |
|---|---|---|---|
| Arch packages (Hyprland, Mesa, Qt, apps) | one archive day | `distros/arch/pins.env` | anything: that is why it is pinned |
| Hyprland | comes with the archive day; the expected version is in the pin | `NAKA_HYPRLAND` in `pins.env` | Lua API (`hl.*`), dispatchers, hyprbars, the aquamarine patch |
| aquamarine (Hyprland's backend) | rebuilt with our patch for the installed version | `box/linux/aquamarine-headless-d3d12.patch`, `setup-wsl.sh` | the patch stops applying: rebase it |
| hyprbars (title bars) | built from `hyprland-plugins` tag `v<Hyprland version>` | `box/desktop/plugins.sh` | no tag yet for a new Hyprland, or its API changed |
| Quickshell | Arch package, at the archive day | `pins.env` | QML APIs used by the base (dock, Activities, settings) |
| Wayland protocol files for naka-stream | pinned commits | `box/linux/build.sh` | a URL disappears (GitLab move) |
| WSL | not pinned (Windows updates it): 3.0.5 or later required | `box/windows/install.ps1` | GPU (`/dev/dxg`, d3d12), `/dev/dri/renderD128` (vgem, 3.0.5), vsock, `--name` |
| GPU drivers, Windows | not pinned | — | d3d12 capture, performance |
| GitHub Actions | Dependabot, monthly PR to `next` | `.github/dependabot.yml` | CI only |

The Windows side (`Nakaniwa.exe` compiled by `build-viewer.ps1` with the .NET Framework compiler,
PowerShell 5.1) is part of Windows itself and moves slowly; the `checks` workflow parses every
`.ps1` with Windows PowerShell 5.1 on each push.

## Every week: read the `upstream` issue

The workflow runs on Mondays (and by hand: *Actions › upstream › Run workflow*). It runs
[`tools/arch-build.sh`](../tools/arch-build.sh) in an Arch container, once on the pin and once on
today's Arch: every package of the base exists, Hyprland is the pinned version, the aquamarine
patch applies and builds, naka-stream and the shim build, hyprbars builds, the Lua config parses.
Then [`tools/upstream-report.py`](../tools/upstream-report.py) sets the issue's state:

| State | Meaning | What to do |
|---|---|---|
| **broken** | Nakaniwa no longer builds on its own pin | fix first: [below](#when-the-pinned-arch-breaks) |
| **blocked** | today's Arch breaks Nakaniwa | fix on a branch before moving the pin (rebase the patch, a renamed package…) |
| **updates** | newer versions upstream, everything builds | move the pin when it is worth it |
| **quiet** | nothing new | nothing (the issue closes itself) |

The issue is edited in place and gets a comment (so a notification) only when its state changes.
When the state is **updates**, the workflow also prepares the pin move: the branch
`upstream/pin`, from `next`, with yesterday's archive day and its Hyprland in `pins.env`
(refreshed each week, left alone while a pull request from it is open). The issue links to
*Open its pull request*: moving the pin is then that click, the CI, and the hand test below.
The same builds run on every pull request that touches `distros/arch/`, `box/linux/` or the
Hyprland config; there, only the pinned build must pass.

The workflow is scheduled from `main`: it starts once this page is published.

Locally, with Docker (never in your Nakaniwa instance: it changes the system's packages):
`docker run --rm -v "$PWD":/nakaniwa -w /nakaniwa archlinux:base-devel bash tools/arch-build.sh latest`.

## About once a month: moving the pin

Do it when the issue says **updates** and the new versions are worth it (a Hyprland release, a
fix), or when a feature needs a newer package. Skip a month without worry: an old pin keeps
working, it only gets older.

1. **Open the pull request of `upstream/pin`** from the issue's link (or by hand: a branch from
   `next`, `NAKA_ARCHIVE_DATE` in `distros/arch/pins.env` set to a recent day, not today, whose
   archive is not complete yet, and `NAKA_HYPRLAND` to the Hyprland of that day).
2. **CI**: the `upstream` workflow (pinned job) must pass on it. If not, fix what it says on the
   same branch (most often: rebase `box/linux/aquamarine-headless-d3d12.patch`).
3. **Test on a copy of a real instance**, not on your own (with the branch checked out):
   ```powershell
   naka backup
   naka restore -As Nakaniwa-Pin-Test            # a copy of your instance, under another name
   wsl -d Nakaniwa-Pin-Test -- bash /mnt/c/<checkout>/distros/arch/setup-wsl.sh
   naka check Nakaniwa-Pin-Test -Start
   naka window Nakaniwa-Pin-Test                 # its own window, "Nakaniwa Pin-Test"
   ```
   setup-wsl.sh moves the copy to the new date, rebuilds aquamarine and hyprbars.
4. **Hand test** in its window, ten minutes: the desktop opens; dock, Activities and search;
   Alt+Tab; a window dropped on a screen edge; Ghostty, Firefox, Text Editor; copy and paste both
   ways with Windows; resize and F11; Settings; `rice apply` of a gallery rice then `rice reset`;
   *Make a rice* opens. Then the numbers: `Nakaniwa.exe --bench-full` close to the last results in
   [smoothness.md](wsl-gpu/smoothness.md), `naka-stream --probe-sync 300` at 0.
5. **A fresh install** too, if Hyprland's minor version changed: from the checkout,
   `box\windows\install.ps1 -Dev -Distro Nakaniwa-Fresh-Test`, a quick look, then
   `naka remove Nakaniwa-Fresh-Test` and `box\windows\naka.ps1 path` (the installer pointed `naka`
   at the test, see DEVELOPING.md).
6. **Clean up**: `naka remove Nakaniwa-Pin-Test`.
7. **Pull request** to `next`: the pin, the fixes, a CHANGELOG line ("Packages of 2027/01/10:
   Hyprland 0.58.1, …"). Then a release (below): users get the new pin by updating Nakaniwa.

A test that fails and cannot be fixed now: leave the pin where it is, write what broke in the
`upstream` issue. Nothing reaches users.

## When the pinned Arch breaks

The issue says **broken**: something Nakaniwa downloads at install or update time is gone or changed,
so new installs and `naka update` fail (instances already installed keep working, and a failed
`naka update` leaves the backup to `naka restore`). Usual causes:

- **archive.archlinux.org is down or slow**: run the workflow again later; nothing to fix.
- **A git tag or a file vanished upstream** (aquamarine, hyprland-plugins, a protocol file in
  `box/linux/build.sh`): point to the new place, or to another commit of the same version.
- **A package of the base was dropped from the archive day** (rare): replace or remove it in
  `setup-wsl.sh` / `box/desktop/base/rice.toml`.

Fix on a branch, PR to `next`, publish as a patch release.

## When Windows, WSL or a GPU driver breaks Nakaniwa

These are not pinned and `naka restore` does not undo them (they are on the Windows side).

1. `naka check` and the window's log (`%LOCALAPPDATA%\Nakaniwa\wslview.log`, or
   `wslview-<instance>.log` for another instance) say which part fails: `/dev/dxg` or Mesa
   d3d12 (driver, WSL), vsock (WSL), Hyprland.
2. Look for the WSL version in its release notes (<https://github.com/microsoft/WSL/releases>);
   a regression there is usually fixed in the next version, `wsl --update` gets it.
3. Write it down in `docs/wsl-gpu/` (what broke, on which version, the workaround) and, if Nakaniwa
   can work around it, fix and release. Friends report it with the *Broken after an update*
   issue form.

## Releases

Versions follow [semantic versioning](https://semver.org/), in `VERSION` and `CHANGELOG.md`:

- **patch** (2.0.1): a pin moved, fixes; `naka update` is enough.
- **minor** (2.1.0): new features, compatible (a new extension, a new setting).
- **major** (3.0.0): a big change, such as a new name (3.0.0: the update converts what is installed), or a new
  install is needed (as 1.x → 2.0); the CHANGELOG entry says which.

Steps, on `next` once its CI is green and the owner said yes:

1. `VERSION` and a `CHANGELOG.md` entry `## X.Y.Z — YYYY-MM-DD` (what users see first, then the
   pin if it moved): rename the *Unreleased* entry.
2. Merge `next` into `main` with `--no-ff`, push both (skill `publish`).
3. Nothing else: the [`release`](../.github/workflows/release.yml) workflow sees the new `VERSION`
   on `main`, tags `vX.Y.Z` and makes the GitHub release with the CHANGELOG entry as notes
   (*Actions › release › Run workflow* does it again if it failed; an existing tag is left alone).
   The release gets `Nakaniwa-Setup.exe` attached (built by CI with Nakaniwa inside), and the same file as
   `LARP-Setup.exe`, for the links already shared.
4. Users update: the new `Nakaniwa-Setup.exe` of the release (or `git pull`, then `Install Nakaniwa.cmd`);
   it runs `naka update`: backup (unless turned off), the new pin, health check.

## Rhythm in short

| When | What | Who |
|---|---|---|
| each push / PR | `checks` (scripts, rices, PowerShell); `upstream` builds if Arch-side files changed | CI |
| Mondays | `upstream` issue updated | CI |
| Mondays, state **updates** | branch `upstream/pin` prepared, linked from the issue | CI |
| monthly | Dependabot PR for the GitHub Actions; open the `upstream/pin` PR and do the hand test | maintainer |
| each release | VERSION, CHANGELOG, `next` → `main` (owner's go) | maintainer |
| on `main`, new VERSION | tag `vX.Y.Z` and GitHub release | CI |
