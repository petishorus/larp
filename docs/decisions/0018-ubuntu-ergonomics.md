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

## Against Ubuntu Desktop 26.04, element by element (2026-12-05)

Compared with Ubuntu 26.04's documentation and release notes (GNOME 50, Wayland only; default
apps Ptyxis, Files, Text Editor, Loupe, Papers, Showtime, Resources), then with a reference
instance (`LARP-Ubuntu-Ref`: `ubuntu-desktop-minimal`, GNOME Shell 50.1 run headless, screenshots).

| Element | Ubuntu 26.04 | LARP base | State |
|---|---|---|---|
| Dock, Activities, apps grid, quick settings | yes | yes (above) | same |
| Super, Super+A, Super+S, Super+E, Ctrl+Alt+T, Alt+F4, Super+Page Up/Down, Super+arrows, Super+H | yes | yes | same |
| Alt+Tab / Alt+Shift+Tab | window switcher: the windows' pictures, last used first | **the same** (`Switcher.qml`, 2026-12-06): the windows of the desktop and the hidden ones, their pictures and icons, the title of the chosen one; Hyprland sends Alt's release (`input.keyboard.key`) as a global shortcut, so a quick Alt+Tab also works | same |
| Focus | click to focus | was focus follows the mouse | **now click to focus** (`follow_mouse = 2`; the wheel still scrolls the window under the pointer) |
| Print, Shift+Print, Alt+Print | screenshot UI, into `~/Pictures/Screenshots` + clipboard | zone, screen, **active window (added)**, into `~/Pictures/Screenshots` (was `~/Pictures`) + clipboard | close |
| Home folders | Documents, Downloads, Pictures… | **now the same** (`xdg-user-dirs`), in the file manager's side bar with the **Windows** user folder | same, plus Windows |
| Drag a window to the top / a side | maximize / half, a frame shows where it goes | the same (`larp-edges`), double-click on the title bar maximizes; **on WSL it did nothing until 2026-12-05 (night)**: no mouse under `/dev/input` there, so larp-stream now tells larp-edges the left button (a FIFO); **a jade frame** shows where the window will go while it is held on the edge (`SnapPreview.qml`) | same |
| Notifications | list in the clock's menu, do not disturb | **the same date menu** (`DateMenu.qml`, a click on the clock or Super+M): mako's notifications (50 kept), a cross each, Clear, Do Not Disturb, the date and a month calendar; the banners go into the list while it is open; the bell of the bar stays (do not disturb) | same (no "5 min ago": mako gives no time) |
| Search | apps, files, settings, calculator | **the same in Activities** (`SearchResults.qml`): a row of apps, a sum (Return copies it), the pages of Settings (with the words people look for: wifi, volume, wallpaper…), files and folders of the home (`fd`, 8 at most, 150 ms after the last key); rofi keeps emoji | same |
| Settings app | one app (network, display, sound, appearance, keyboard, users…) | **LARP Settings** (`larp-settings`, Quickshell, Jade & Tide): Network, Displays (+ night light), Sound, Notifications, Appearance (look, background), Desktop & Dock, Default Apps (Ghostty or foot), Keyboard, Mouse & Touchpad, Power, Region & Language (English (US) by default, owner 2026-12-06: six other languages, for the apps; LARP's own panels stay English), Date & Time, System; what belongs to Windows opens Windows' own page | **added** (owner's go, 2026-12-05) |
| Super+D, Super+M, Super+L | show desktop, notification list, lock | **show desktop**; **the notification list** (the date menu; leave the desktop: Super+Shift+M); nothing (Windows locks) | **as Ubuntu** (owner's go); launcher: Alt+F2 (Ubuntu), Super+R, Alt+D |
| Super+1…9 | open the nth dock app | go to desktop n | differs, on purpose (rices, record 0013) |
| Default apps | Text Editor, Papers, Resources, Clocks, Characters, Disks, Showtime, Ptyxis, Files | **Text Editor, Papers, Resources, Clocks, Characters, Disks** (owner's go; Clocks, Characters and Disks cost ~103 MB on disk, nothing while closed; Jade & Tide through gtk.css and a GtkSourceView scheme), **Disk Usage Analyzer, Fonts, Logs** (2026-12-06: the rest of `ubuntu-desktop-minimal` that fits WSL), mpv, Ghostty, Thunar; **no VS Code** (owner, 2026-12-06: Text Editor edits code, as on Ubuntu; `sudo pacman -S code` brings it back, still dressed). Not taken: Calendar, Weather, Contacts, Snapshot (no accounts, camera or location on WSL), Showtime / Decibels (mpv plays both), Seahorse, Sysprof | close |
| Power, screen blank, lock | yes | Windows does it (sleep, lock); Settings › Power opens Windows' page | not on WSL |
| Night light | quick settings, Displays | **a warm veil**: a click-through Quickshell surface on the overlay layer (`box/desktop/nightlight/`, three strengths), in the quick settings and Settings › Displays. hyprsunset and `decoration:screen_shader` change the screen but not the picture LARP's window shows (screencopy), so they looked off | **works** (measured in the window's picture) |
| Top bar, dock | flush with the edges: a 32 px bar, a 66 px dock with 48 px icons (at 1920×1080) | **the same, in proportion** to LARP's 1440×877 desktop: a 28 px bar, a 52 px dock with 34 px icons (they floated with margins and rounded corners before), in Jade & Tide's navy with a thin gold line | same |
| Right click on the desktop | a menu: new folder, terminal, background, display settings | **a menu**: open a terminal, Files, change background, display settings, Settings, shortcuts (`Desktop.qml`, a transparent surface under the windows) | close (no desktop icons) |
| App icons | Yaru, apps keep their own | the apps' **own icons** (linked first in `Papirus-Jade`), Papirus for folders and symbols; three exceptions where the own icon is not the known one (owner's choice): Papirus' whole Ghostty ghost, VS Code's blue logo when it is installed (Code - OSS ships a generic one), Thunar's drawer (its own is a hammer); the apps' SVG icons are drawn once to 256 px pictures by librsvg, as Qt's SVG reader drew some wrong (Loupe on a black square) | same |
| Apps grid | apps only | apps only: helpers that came with them (About Xfce, YAD, GTK Settings, Archive manager, Volume Control) are hidden, still reachable where they belong | same |
| Close / shut down | power menu | right click on the power icon, or the LARP menu › Power: **close the window** (the desktop keeps running), restart the desktop, **shut down LARP** (all three tried with the mouse) | adapted to a window |
| Terminal tabs | Ptyxis: a "+" button | Ghostty: **its own bar of tabs with the "+" button** (and its menu, its tab overview), under LARP's title bar (`window-decoration = client`, `gtk-titlebar-style = tabs`; its window buttons stay hidden by `gtk-decoration-layout`); also New tab in the dock's right-click menu, Ctrl+Shift+T | same (one more row than Ptyxis: LARP's title bar stays, for the same buttons on every window) |
| Terminal titles and prompt | Ptyxis: the folder, or the running command; prompts as the shell makes them | the same titles (were all "Terminal — ~"); no blank line between prompts, as Ubuntu's bash prompt (a blank line was tried, too much space: owner, 2026-12-06); starship's "scanning timed out" warnings hidden | same |
| Reduce motion (GNOME 51) | Settings › Accessibility | Settings › Desktop & Dock › **Animations** off: Hyprland's animations off, over the rice's | same |

The owner chose (2026-12-05): Super+D and Super+M as on Ubuntu, Ubuntu's apps, and a Settings
app now. Still different: no notification list, no file or settings search in Activities, no
picture in Alt+Tab, Super+1…9 for desktops.

The Settings app is its own Quickshell process (`box/desktop/settings/`), started by the
quick settings' gear, the apps grid ("Settings") or the LARP menu, and gone when its window
closes: ~115 MB and no CPU while open, nothing while closed. It writes the user's choices to
`~/.config/wsl-desktop/full/settings.env`; those Hyprland reads (keyboard, mouse, focus, night
light) become a block at the end of `settings.lua`, then Hyprland reloads. A background chosen
there (`user-wallpaper.conf`) and the terminal (`user-apps.conf`) stay when the look changes.

Measures of these changes (idle 30 s, empty desktop, LARP window open, PC on battery): CPU
Hyprland / larp-stream / waybar / qs 0.20 / 0.17 / 0.03 / 0 % before, 0.03 / 0.03 / 0 / 0 %
after (both at the noise level); memory used in the instance 1284 → 1305 MB (noise; Thunar had
been opened); packages 662 → 656, disk 6.7 → 6.6 GB. Nothing here touches the display path, so
the key → screen bench was not run again.

Third pass (flush bar and dock, desktop menu, own icons, overlay night light), same conditions:
CPU Hyprland / larp-stream / waybar / qs 0.07 / 0.03 / 0 / 0 % (noise); memory (PSS) Hyprland
190 → 175 MB, qs 136 → 176 MB (the desktop surface and the apps' own icons), waybar 36 → 35 MB.

## Against GNOME 51 (2026-12-05, night)

The latest GNOME is 51 "A Coruña" (released 2026-09-16; Arch's archive of 2026-12-03 has
gnome-shell and mutter 51.2; Ubuntu 26.10 ships it). Ubuntu 26.04 LTS, and so `LARP-Ubuntu-Ref`,
stays on GNOME 50.1. What 51 changes that matters here: Mutter's frame scheduling (smoother;
LARP's own path is measured in `docs/wsl-gpu/smoothness.md`), a Reduce Motion setting (added
above), passkey login, offline Maps, drawn signatures in Papers, a new file previewer, the touchpad
turned off when a mouse is plugged (Windows' own setting on WSL). Nothing in its shell layout
(dock, Activities, quick settings, edge tiling) differs from 50 for this table: 51 is a modest
release, with no visual redesign (no new font, accent or corner style; the default fonts stay
Adwaita Sans / Mono, which are Inter and Iosevka-based, close to LARP's Inter / JetBrains Mono).
Still different from GNOME, to decide: no Alt+Tab picture switcher, no notification list under
the clock, no file or settings search in Activities. All three were added on 2026-12-06 (owner's
go; table above).

Measures of the night's changes (idle 30 s, LARP window open): CPU Hyprland /
Ghostty / qs / waybar / larp-stream / larp-edges 0.49 / 2.39 / 0.14 / 0 / 0.24 / 0 % of a core
(Ghostty: its blinking cursor, as before). A Ghostty with its own bar of tabs vs without, side by
side: 311 vs 325 MB, the same CPU. Mouse button held 10 s (larp-edges looking ~20 times a second
for the preview, through Hyprland's socket): larp-edges 1.1 %, Hyprland 1.4 %, only while held.
`larp-stream --probe-sync 300`: 0 incomplete captures.

`LARP.exe --bench-full` the same night, PC on mains, three runs (with the night's changes; with
the old larp-stream and Ghostty without its tab bar; with blur and shadows off): the same numbers
each time, so not these changes, but **all slower than the reference** of
`docs/wsl-gpu/smoothness.md`: key → screen Ghostty 40 ms (ref. 28–34), foot 18 ms (14–15),
pointer 17–18 ms (9.7), glmark2 75–86 images/s (117), workspace slide 44 (78). Frames come at
~64 a second (`wait+capture` ~15.6 ms) as on battery, on the same Radeon 890M at 120 Hz:
the cause is outside these changes (Windows' power or GPU state, to investigate).

Run again on the laptop's own charger (2026-12-06, owner; the first three were on a 45 W USB-C
charger), Windows power mode "Balanced": Ghostty 42 ms, foot 18 ms, pointer 16.7 ms, glmark2 94
images/s, Ghostty printing 64, slide 44. The same (glmark2 a little better): the charger is not
the cause. Frames still come at ~64 a second; next to try: Windows' power mode "Best
performance", then the GPU driver's state (to compare with the reference's conditions).

Final audit (2026-12-06, midday, on mains): Ghostty 27 ms, foot 13 ms, pointer 11.7 ms, glmark2
108 images/s, Ghostty printing 66, workspace slide 52: back at the reference but for the slide.
Windows' Settings said "Balanced", but the effective power overlay was "Best performance"
(`ded574b5-45a0-4f42-8737-46345c09c238`, set by G-Helper): these numbers are in that state. The
owner keeps the power mode as it is; the slide (~52–78 images/s) stays LARP's known limit on WSL.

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

## The three GNOME gaps closed (2026-12-06)

Alt+Tab, the date menu and the search are Quickshell views of the base rice that exist only while
open (`LazyLoader`), like Activities. The switcher's order comes from the shell following
Hyprland's active window (no timer); its pictures are taken once when it opens. Hyprland's binds
only send global shortcuts (`quickshell:switcher-next / -prev / -commit`), and only when the rice
sets `_G.larp_switcher` (a rice without it keeps the plain next / previous window). The date menu
reads mako every 2 s while open; the search starts `fd` once per search, after 150 ms without a
key. Nothing new runs while they are closed: idle CPU (30 s, LARP window open) Hyprland / qs /
Ghostty 0.5 / 0.1 / 2.2 % (its blinking cursor), as before; qs holds 201 MB (PSS, was 176): the
new views' code, loaded once.
