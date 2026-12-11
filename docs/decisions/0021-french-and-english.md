# 0021 — LARP in French and in English; lighter backups

**Status:** accepted for the languages (2026-12-11, the owner: "for the installer and everything in
general, an English version and a French version in LARP"); the backups (point 4) answer his
question about the 6 GB backup, proposed in the same change — changes [0018](0018-ubuntu-ergonomics.md) (Region
& Language: "LARP's own panels stay English") and [0020](0020-graphical-installer.md) (the
installer's language followed Windows only); the backups are those of
[0017](0017-box-and-extensions.md).

## Context

LARP's own panels (Settings, the quick settings, the dock's menus, search, Activities, the LARP
menu, its notifications, the LARP window's start screen) were English only; Settings › Region &
Language changed the apps' language, not LARP's. The installer picked French from Windows, with
no way to choose. French-speaking friends are LARP's first users.

The backup made before each update (`wsl --export`, a plain `.tar`) weighed about 6 GB, much of it
pacman's cache of downloaded packages, and there was no way to skip it.

## Decision

1. **Two languages, English and French**, for everything LARP draws itself. One setting: the
   locale of Settings › Region & Language (`LANG`). Quickshell panels read it with
   `Qt.locale()` (`Theme.t(en, fr)` in both Theme.qml), the shell scripts with `t en fr`
   (from `LANG`). Other locales of that page (German, Spanish…) give LARP's panels in English and
   the apps in that language.
2. **On Windows, one file** `%LOCALAPPDATA%\LARP\language` (`fr` or `en`): written by LARP
   Setup's EN/FR buttons, by `larp install|update -Language`, and by Region & Language inside LARP;
   read by LARP Setup and LARP.exe (else Windows' display language or formats, as before).
3. **LARP Setup chooses the language**: EN/FR at the top right. A new LARP gets that language
   (`install.ps1 -Language`, set by `setup-wsl.sh` through `larp-settings set language`); an
   installed one keeps its own unless *LARP in French/English* is ticked in Options.
4. **Lighter backups, and optional**: before `wsl --export`, pacman's package cache and
   aquamarine's sources are emptied (they download again), and the export is `--format tar.gz`
   (a plain `.tar` when WSL refuses it); about 3 GB instead of 6. `larp update -NoBackup` (Options
   of LARP Setup: *Backup before the update*, on by default) skips it. Still one good backup kept.
5. **The instance's name stays inside**: the installer says "LARP", not `LARP-Full-WSL` or
   `LARP-Arch` (WSL cannot rename an instance without copying it whole; record 0010).

## Consequences

- A new string in a panel goes through `Theme.t()` or `t`; a rice's own panels may stay in one
  language.
- Rices made from the base before this keep their English copies of the panels until made again.
- Restoring a `.tar.gz` backup is the same `wsl --import`.
