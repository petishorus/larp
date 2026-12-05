# 0002 — LARP Lite: XFCE on X11, in a dedicated WSL instance, shown through WSLg + Xephyr

**Status:** accepted (1.0 → 1.1, 2026-11-22) — set aside by [0017](0017-box-and-extensions.md) (2026-12-05): LARP Lite is kept in `legacy/lite/`, not maintained

## Context

Requirements: a full Linux desktop inside Windows, one click away, smooth and sharp, with copy and
paste, without dual boot, without a VM to manage, and without risk for the user's other WSL
distributions (the author keeps a personal `Ubuntu` instance that must never be modified).

## Decision

- **Dedicated WSL instance** (`WSL-Desktop`), Ubuntu 24.04. Other distros are never reused or
  modified without explicit consent; conflicts (e.g. another distro running xrdp on port 3390) are
  detected and explained.
- **XFCE on X11**: light, complete, very riceable, and works with every X11 rice tool (picom, eww,
  polybar, rofi, i3, bspwm, conky…). `~/.xsession` forces X11 (otherwise XFCE tries WSLg's Wayland
  display: black screen).
- **Transport: WSLg + Xephyr** (default since 1.1). The desktop runs in a nested X server (Xephyr)
  inside a window drawn from Linux (`linux/wsld-frame.py`: own title bar, move, resize, full
  screen, `Ctrl`+`Alt`+`F`), shown on Windows by WSLg. Remote Desktop (xrdp, 1.0) stays as a
  fallback (`-Transport rdp`).
- **One-command install, safe to re-run** (`windows/install.ps1`), `update.ps1 -Quick` for fast
  iterations, the installed version recorded.

## Alternatives considered

- **xrdp + Windows Remote Desktop** (1.0): works everywhere, but less smooth, login quirks, and a
  "remote" feel. Kept as fallback.
- **XFCE directly on WSLg's Wayland**: black screen, and WSLg is a single-window-per-app
  compositor, not a desktop host.
- **Moving the WSLg window from Windows**: desynchronised it; the window is drawn and managed from
  Linux instead.
- **A Wayland desktop (GNOME, KDE, Hyprland)**: needs features WSLg does not offer — see
  [0008](0008-hyprland-on-wsl.md).

## Consequences

- Smooth enough for widgets and effects (picom), sharp text (optional WSLg "sharp" mode on scaled
  screens), HiDPI handled (`$SCALE`).
- Rendering is mostly CPU / X11: heavy GPU effects are out of reach — the reason for LARP Full.
