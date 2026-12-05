# 0018 — The base desktop takes Ubuntu's ergonomics, in Hyprland

**Status:** accepted (2026-12-05, owner's direction; the look waits for the owner's review) — follows [0017](0017-box-and-extensions.md)
point 4. Why Hyprland and not GNOME, in short: [WHY.md](../WHY.md).

## Context

The Arch instance of the Box must open on a desktop that is clean and made to work in, not only
to look at. The owner sees Ubuntu's desktop as the model for that. GNOME Shell itself cannot be the
answer under WSL (its own compositor, no GPU path, nothing reused from larp-stream or the rice
engine: [0017](0017-box-and-extensions.md)). Jade & Tide (PR 10) had a Windows-like bar: start
button, desktops, a taskbar, the clock, and a row of status blocks (sound, notifications, CPU,
memory, keyboard, full screen, control center, power).

Rule set by the owner for this desktop: **light, stable, fluid**, measured before and after.

## Decision

Jade & Tide reproduces Ubuntu's layout in Hyprland, with its own look:

| Ubuntu | LARP | Where |
|---|---|---|
| dock on the left (pinned + running apps, "Show apps" at the bottom) | the same, and it **is the taskbar** (owner's choice, 2026-12-05): click = start / bring to the front / hide the active window like Windows, middle click = new window, right click = its windows, pin / unpin, close; a dot per window | `assets/quickshell/Dock.qml`, pins in `~/.config/wsl-desktop/full/dock-pins` |
| top bar: Activities, clock in the middle, status menu on the right | Activities (the logo) + desktop dots · clock + what is playing · keyboard layout + one quick-settings block (sound, bell, power glyph) | `assets/waybar/` |
| Activities overview (Super): workspaces + windows, type to search | the same; drag a window onto a desktop to move it; pictures taken once when it opens | `Overview.qml`, `WindowThumb.qml` |
| apps grid (Super+A) | the same, filtered by the search, right click pins | `AppGrid.qml` |
| quick settings (top right) | the existing control center (Super+S) | `ControlCenter.qml` |
| shortcuts | Super, Super+A, Super+S, Super+E, Ctrl+Alt+T, Alt+F4, Super+Page Up/Down, Ctrl+Alt+Left/Right (+Shift) next to LARP's own | protected base `hyprland.lua` |

The views stay the rice's: the base calls `larp-run overview | apps | settings`, which asks the
rice's Quickshell (`IpcHandler` targets `overview`, `apps`, `control`) and falls back on the
launcher and the LARP menu, so any rice keeps working shortcuts.

Lightness rules kept: the dock is the only view always loaded and has no timer (Wayland toplevel
events); Activities, the grid and the control center are `LazyLoader`s (nothing exists while
closed); no blur on these surfaces; the bar lost its CPU / memory blocks (a 5 s poll) and its
taskbar and hidden-window modules.

## Measures (2026-12-05, PC on battery)

| | before | after |
|---|---|---|
| idle CPU, empty desktop, 30 s (Hyprland / waybar / qs) | 0.10 / 0.10 / 0 % | 0.10 / 0 / 0 % |
| memory: waybar / qs | 85 / 194 MB | 69 / 205 MB |
| key → screen, foot (median) | 37.7 ms | 37.2–37.3 ms |
| key → screen, Ghostty (median) | 99 ms | 87–97 ms |
| workspace slide loop | 23.8 images/s (2880×1754 window) | 28–34 images/s (2434×1452 window) |

The bench window did not open at the same size, so the slide numbers do not compare directly;
nothing shows a cost. Ghostty's ~90 ms is far from the 32 ms of the morning: a separate question
(battery, focus, cursor blink), not this change.

## Known limits

- Under WSL Hyprland hands out the window pictures of Activities 1 to 3 s after it opens; the app
  icon shows until then. To look into (Hyprland's toplevel capture on the headless output).
- Super alone and the dock clicks are tested by hand only (virtual keyboards do not reach the
  bindings without the LARP window).

## Alternatives rejected

- **GNOME Shell**: see [0017](0017-box-and-extensions.md) and [WHY.md](../WHY.md).
- **Keep the Windows taskbar in the top bar next to a launcher-only dock**: two lists of the same
  apps, a busier bar (owner's choice).
- **A bottom dock, Windows 11 style**: less Ubuntu; possible as a rice.
- **hyprexpo (plugin) for Activities**: workspaces only, no windows side by side, no search, and a
  plugin to rebuild at each Hyprland version.
- **nwg-dock-hyprland**: not in the pinned Arch archive; another process and toolkit next to
  Quickshell, which already runs for the control center.
