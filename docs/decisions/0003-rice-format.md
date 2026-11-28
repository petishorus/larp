# 0003 — Rice format v2: `rice.toml` first, `apply.sh` for the rest

**Status:** accepted (1.2.0, 2026-11-22)

## Context

Version 1.0 rices were a bash script each (`apply.sh`). Hard to read, to check, to share safely,
and hard for an AI to write correctly. Rices had to become easy to make, share, review and install
— by people and by AI assistants.

## Decision

A rice is a **folder**:

| File | Role |
|---|---|
| `rice.toml` | required: metadata and declarative settings (`[look]`, `[wallpaper]`, `[window]`, `[terminal]`, `[packages]`, `[[download]]`, `[[credits]]`, `requires`, `[eww]`) |
| `preview.jpg` | required to share: made by `rice shot` |
| `assets/` | wallpapers and small files (≤ 4 MB each, ≤ 15 MB total) |
| `apply.sh` | optional bash for what TOML cannot express (panel layout, GTK CSS, prompt, theme build, other WM) |

- **Declarative first**: what can be a setting is a setting, so it can be checked and applied live.
- **Big or third-party files** are never committed: `[[download]]` with https URL, sha256, license.
- **Credits required** for every image, font or theme the author did not make; licenses are never
  guessed.
- **`rice check`** (and the CI) enforce all of it; it also lints eww ([0006](0006-eww-kit-and-lint.md)).
- **Commands**: `rice new / apply / dev / shot / check / install / update / remove / info / export`.
- **Live mode `rice dev`**: every saved file is shown at once (theme, terminal, wallpaper, eww
  widgets, CSS, picom); `apply.sh` changes need `rice apply`.
- **`rice apply/dev/shot` refuse to run outside the desktop** (WSLg sets `DISPLAY` in every
  terminal; acting on the wrong display was a real bug).
- **Components** a rice can require (`eww` built automatically, `i3`, `bspwm`, `polybar`, `rofi`,
  `dunst`, `conky`, `feh`) and a **README gallery** generated from the rices.

## Alternatives considered

- *Scripts only* (1.0): unreviewable, unsafe to install from strangers.
- *Dotfile repos copied as-is*: no checks, no isolation, no clean switch between looks.

## Consequences

- Rices are safe to install from others (`rice install owner/repo` shows what it does, asks first),
  and files a rice creates outside XFCE settings are tracked (`managed`) so switching rice or
  `rice reset` cleans them.
- Old rices (`apply.sh` only) keep working.
