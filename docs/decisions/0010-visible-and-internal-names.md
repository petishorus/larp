# 0010 — Rename what users see, keep internal names

**Status:** superseded by [0024](0024-nakaniwa.md) (2026-12-28); was accepted (1.5.0, 2026-11-28)

## Context

The project became LARP ([0001](0001-purpose-and-name.md)). Existing installs use the distro
`WSL-Desktop`, the folders `~/.local/share/wsl-desktop` and `~/.config/wsl-desktop`, helper names
`wsld-*`, and the `rice` command; rices installed by others rely on these paths.

## Decision

- **Renamed (what people see)**: README and docs, window title and taskbar name **LARP Lite**,
  Windows shortcuts **LARP Lite** (the installer removes the old "WSL Desktop" ones), installer and
  `rice` messages, the Claude Desktop connector **larp** (`rice connect` replaces the old
  `wsl-desktop` entry), the app icon (the LARP logo, still stored as `assets/wsl-desktop.ico/.png`),
  and the GitHub repository: `petishorus/wsl-desktop-larp` → `petishorus/larp` (GitHub redirects
  old links and clones; `update.ps1` updates the clone's `origin`).
- **Kept (internal)**: the distro name `WSL-Desktop`, the `wsl-desktop` folders, `wsld-*` helpers,
  the `rice` command and the rice format. Changing them would break every install and every shared
  rice for no visible gain.

## Consequences

- Updating is just `update.ps1`; nothing to migrate by hand.
- The internal names are documented here so the mismatch is understood, not "fixed" by accident.
