# 0023 — Windows' Start menu shows LARP, not its Linux apps

**Status:** in place by default (2026-12-27); the owner has not confirmed it yet and may prefer `show`

## Context

WSL's graphics layer (WSLg) copies every Linux app of every distro to Windows' Start menu: 33 entries per
LARP, "Foot Server (LARP-Arch)" and "Qt V4L2 test Utility (LARP-Arch)" among them. They open in windows of
their own, outside LARP's desktop, without its look. Someone who installed one program sees thirty-four.

## Decision

- **Hidden by default.** The Start menu keeps LARP's own icon. The apps are all in LARP.
- **How** (`box/linux/start-menu.py`): WSLg reads `/usr/share/applications` and leaves out the entries with
  `NoDisplay=true`. They get that line, and a copy without it goes to `~/.local/share/applications`, which
  desktops read first and WSLg never reads. A pacman hook does the same for apps installed or updated later.
- **One command to go back**: `larp-start-menu show` puts the packages' files back as they were, and updates
  keep that choice. `larp-start-menu hide` returns to the default.

## Set aside

- Turning WSLg off, or only its app list (`.wslconfig`, `.wslgconfig`): it applies to all the distros of
  the PC, which are not LARP's to change, and LARP's sound goes through WSLg.
- Turning WSLg off for LARP alone (`guiApplications` in `wsl.conf`, not documented): in WSL's source the same
  switch gives the instance its sound. Not tried.
- Deleting the shortcuts on Windows: WSLg makes them again when an app is installed or updated.
- Moving the entries to a folder named in `XDG_DATA_DIRS`: a program started without that variable (from
  `wsl.exe`, by D-Bus) would find no app.

## Consequences

- Entries of packages are changed on disk (`pacman -Qkk` says so) until `larp-start-menu show`.
- Apps installed with Flatpak or Snap, which LARP does not come with, still show in the Start menu.
- An existing LARP gets this at its next `larp update`.
