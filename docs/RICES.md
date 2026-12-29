# Making a rice for Nakaniwa (Hyprland)

Nakaniwa is Hyprland on Arch Linux in WSL, shown as a Windows app ([decision 0015](decisions/0015-larp-on-wsl.md));
rices come with its Ricing extension ([decision 0017](decisions/0017-box-and-extensions.md)). A rice is a
folder with `engine = "full"`, Hyprland settings, Arch packages and Wayland components
([decision 0013](decisions/0013-rices-on-larp-full.md)). LARP Lite rices (set aside, no
`engine = "full"`) are refused.

- [Quick start](#quick-start)
- [Folder layout](#folder-layout)
- [rice.toml reference](#ricetoml-reference)
- [The protected base](#the-protected-base)
- [Live mode: rice dev](#live-mode-rice-dev)
- [Components](#components)
- [apply.sh](#applysh)
- [Working with an AI](#working-with-an-ai)
- [Editing from Windows](#editing-from-windows)
- [Sharing your rice](#sharing-your-rice)

## Quick start

In a terminal of the Nakaniwa desktop (Super+Enter), or any terminal of the Nakaniwa instance
(`wsl -d Nakaniwa-Arch`). With an AI (any, free or paid): [AI-RICING.md](AI-RICING.md), or `rice ai`.

```bash
rice new my-rice              # from the template (a bar, notifications, blue colors to replace)
# or: rice new my-rice --like base      a copy of the default look (Jade & Tide)
rice apply my-rice            # installs what it needs and shows it (no desktop restart)
rice dev my-rice              # live mode: every saved file is shown at once
rice shot my-rice             # its preview (arrange the desktop the way it should be shown)
rice check my-rice            # ready to share
```

`rice reset` brings back the default look, `rice list` shows the rices, `rice log` what
the last apply did. Errors in the Hyprland settings show at the top of the screen;
`hyprctl configerrors` prints them.

## Folder layout

```
my-rice/
├── rice.toml               required   description and settings (engine = "full")
├── preview.jpg             required   what it looks like (rice shot makes it)
├── assets/
│   ├── hypr/rice.lua       optional   Hyprland settings rice.toml does not cover (Lua)
│   ├── waybar/             optional   configuration of a component (one folder each)
│   └── wallpapers/         optional   images
├── apply.sh                optional   extra steps in bash
└── README.md               optional
```

## rice.toml reference

Only `schema`, `id`, `name`, `version`, `author`, `description`, `license` and `engine = "full"`
are required. A rice changes only what it sets.

```toml
schema      = 2
id          = "my-rice"
name        = "My Rice"
version     = "1.0.0"
author      = "your-github-name"
description = "One line, under 120 characters"
license     = "MIT"
tags        = ["dark", "blue"]
engine      = "full"

requires = ["waybar", "mako"]      # components (below)

[packages]
pacman = ["papirus-icon-theme"]    # official Arch packages (pacman -Si <name>); no AUR

[look]                             # GTK apps
gtk_theme    = "Adwaita-dark"
icon_theme   = "Papirus-Dark"
cursor_theme = "Adwaita"
font         = "Inter 11"
mono_font    = "JetBrains Mono 11"

[wallpaper]
path     = "assets/wallpapers"     # an image, or a folder (random rotation)
interval = 30                      # minutes (0 = no rotation)

[hyprland]
gaps_in          = 5               # between windows (0-100)
gaps_out         = 12              # screen edges (0-200)
border_size      = 2               # 0-20
active_border    = ["#7aa2f7", "#bb9af7"]   # a color, or 2 to 4 for a gradient (#rrggbb or #rrggbbaa)
border_angle     = 45              # gradient angle
inactive_border  = "#24283b"
rounding         = 10              # 0-60
active_opacity   = 0.96            # 0.3-1 (below 1: the blur shows through)
inactive_opacity = 0.9
blur             = true
blur_size        = 8               # 1-30
blur_passes      = 3               # 1-6
shadow           = true
shadow_color     = "#05081acc"
animations       = "default"       # default, fast or none (curves and styles: assets/hypr/rice.lua)
layout           = "dwindle"       # dwindle or master
terminal         = "ghostty"       # opened by Super+Enter
launcher         = "rofi -show drun"   # opened by Alt+F2, Super+R

[window]                           # title bars of the windows
bar    = "#1a1b26"
text   = "#c0caf5"
accent = "#7aa2f7"

[terminal]                         # Ghostty, kitty and foot (more: assets/ghostty/config, assets/foot/foot.ini)
font       = "JetBrains Mono 11"
foreground = "#c0caf5"
background = "#1a1b26"
cursor     = "#7aa2f7"
opacity    = 0.9
palette    = ["#15161e", "#f7768e", "#9ece6a", "#e0af68", "#7aa2f7", "#bb9af7", "#7dcfff", "#a9b1d6",
              "#414868", "#f7768e", "#9ece6a", "#e0af68", "#7aa2f7", "#bb9af7", "#7dcfff", "#c0caf5"]

[eww]                              # with requires = ["eww"]
open = ["bar"]

[[download]]                       # big or third-party files: downloaded, never committed
url     = "https://github.com/owner/pack/releases/download/v1.0/walls.tar.xz"
sha256  = "…"
dest    = "assets/wallpapers/"
license = "CC-BY-4.0"

[[credits]]                        # one per image, font or theme you did not make
what    = "Mountain wallpaper"
author  = "Jane Doe"
license = "CC-BY-4.0"
source  = "https://unsplash.com/…"
```

Everything else goes in **`assets/hypr/rice.lua`**, plain Hyprland 0.57 Lua (`hl.config`,
`hl.bind`, `hl.curve`, `hl.animation`…; reference: <https://wiki.hypr.land>). Example: the default
look, `box/desktop/base/`.

What `rice apply` does, in order: packages → components (installed, configuration linked) →
downloads → GTK look → wallpaper → Hyprland settings, terminal, window colors → `apply.sh` → reload
of Hyprland and restart of the rice's programs. Nothing closes: the desktop changes in place.

## The protected base

`~/.config/hypr/hyprland.lua` belongs to Nakaniwa (`box/desktop/hyprland.lua`). It keeps working
whatever the rice does: the screen that follows the Nakaniwa window, the clipboard shared with
Windows, the bridge to the window, the keyboard layout, and these shortcuts:

| Keys | Action |
|---|---|
| Super+Enter | terminal (`[hyprland] terminal`) |
| Alt+F2, Super+R, Alt+D | the launcher (`[hyprland] launcher`) |
| Super+D | show the desktop (again: the windows come back), as on Ubuntu |
| Super (alone) / Super+A / Super+S | Activities (windows and desktops) / the apps grid / quick settings (`naka-run overview`, `apps`, `settings`: the rice's Quickshell if it offers them, else the launcher and the Nakaniwa menu) |
| Super+E / Ctrl+Alt+T / Alt+F4 | files / terminal / close the window (as on Ubuntu) |
| Super+Page Up / Page Down, Ctrl+Alt+Left / Right | previous / next desktop (with Shift: take the window along) |
| Super+Escape | Nakaniwa menu, a start menu of icons: apps, files, web, editor, windows, change the look, settings, full screen, restart, shut down (`naka-menu`) |
| Super+Q | close the window |
| Super+H / Super+Shift+H | hide the window / bring a hidden window back (also: its title bar button, the bar) |
| Super+Left / Right | the window on the left / right half of the screen |
| Super+Up / Super+Down | maximize (again: back) / back to its size, else hide (also: double-click its title bar) |
| Super+G | arrange the windows of the workspace side by side / in a grid (`naka-windows arrange`) |
| Super+Tab | next window |
| Alt+Tab (Alt+Shift+Tab) | the window switcher of the rice (the base: GNOME's, with pictures), else the next (previous) window; Ctrl+Alt+Tab is Windows' |
| Super+V / Super+T | this window free or tiled / free or tiled for all new windows |
| Super+C | clipboard history |
| Print / Shift+Print / Alt+Print | screenshot of a zone / the screen / the active window, into Pictures/Screenshots (and the clipboard) |
| Super+F11 | full screen of the Nakaniwa window on Windows |
| Super+Ctrl+arrows | focus |
| Super+1…9 / Super+Shift+1…9 | workspace / move the window there |
| Super+M / Super+Shift+M | notifications and calendar (`naka-run calendar`: the rice's date menu, else a calendar) / leave Hyprland (it starts again) |
| Super+mouse left / right | drag / resize |
| window edges (or the gap between two windows) | drag them to resize |

Enter, Escape and F11 also work with Alt (and Alt+D opens the launcher) (Windows may keep the Super key). The base then loads your
settings (`~/.config/nakaniwa/full/settings.lua`: mouse, focus…) and the rice. A rice never
sets `hl.monitor` or `kb_layout` and puts its own shortcuts on other keys; `rice check` refuses the
first and warns about the second. An error in the rice's Lua leaves the base working.

Windows are **free** by default, as on Windows: they open floating and centered, with a **title
bar** from Nakaniwa (the official hyprbars plugin, built for the installed Hyprland by `naka-plugins`;
buttons hide, maximize, close; drag it to move the window, double-click it to maximize), their
edges resize them, they stick to the screen edges and to each other while dragged, and may go
partly out of the screen. The title bars take the colors of the rice's `[window]` (and of
the Nakaniwa window's own title bar, when it has one); the apps' own buttons are turned off (`gtk-decoration-layout`). A hidden
window comes back when it is activated (the dock, a taskbar, `naka-windows bring <address>`): a
foreign-toplevel taskbar (Quickshell `ToplevelManager`, waybar `wlr/taskbar` with `"on-click":
"minimize-raise"`) works like the Windows taskbar: setting `minimized` hides the window. Super+T (or
the Nakaniwa menu) switches new windows to tiling; the choice is the user's
(`~/.config/nakaniwa/full/windows`), not the rice's. Hidden windows wait in the special
workspace `hidden`; `naka-windows bar` is a waybar module that lists them.

The apps every rice can count on (installed with Nakaniwa): Ghostty and foot (terminals), Firefox,
Thunar (files), Text Editor, nwg-look (GTK theme and fonts), rofi (launcher), starship (prompt);
anything else goes in `[packages]` or `requires` ([TOOLS.md](TOOLS.md) says what exists).
`naka-run terminal | launcher | files | browser | editor` opens the one the rice chose, or the one
the user chose in Settings › Apps. A rice's bar should keep a button for
`naka-menu`, `naka-bridge notify fullscreen` and `naka-menu power` (the template does; `base` has
them in its control center and on the right click of its logo and power glyph). A rice whose
Quickshell has `IpcHandler` targets `overview`, `apps` and `control` (each with `toggle()`) gets
Super, Super+A and Super+S (`datemenu`: Super+M and the clock); `base` is the example.
The Nakaniwa menu uses rofi with Nakaniwa's look (`box/desktop/menu.rasi`); a rice may give its own as
`assets/rofi/naka-menu.rasi` (with `requires = ["rofi"]`). Without a `[hyprland] launcher`, Alt+F2
opens rofi with the rice's `assets/rofi/config.rasi`, else with the Nakaniwa menu's look.

**The default look, Jade & Tide** (`box/desktop/base/`), is a complete daily desktop and a good
model:
- Ubuntu's ergonomics ([0018](decisions/0018-ubuntu-ergonomics.md)): a sober top bar (waybar):
  Activities (the logo) and the desktop dots, the clock and what is playing (mpris) in the middle,
  the keyboard layout and one quick-settings block (sound, notification bell, power glyph) that
  opens the control center. Nothing polls: the desktop dots only run on Hyprland's events
  (`"signal": 8`, sent by the base), the bell on `naka-notify`'s (`"signal": 9`);
- a dock on the left in Quickshell (`assets/quickshell/Dock.qml`), which is also the taskbar:
  pinned apps (`~/.config/nakaniwa/full/dock-pins`, the user's file), then the open ones, a
  dot per window (gold: active, dim: hidden), the apps grid at the bottom. Click: start, bring to
  the front, or hide the active window (like Windows); middle click: a new window; right click:
  its windows, pin / unpin, close. It follows Wayland's toplevel events and runs no timer;
- Activities and the apps grid (`Overview.qml`, `AppGrid.qml`; Super, Super+A): the desktops with
  their windows, the windows of the current desktop side by side (pictures taken once), drag a
  window onto a desktop to move it, type to search the apps. They exist only while open;
- a control center in Quickshell (`assets/quickshell/`, `naka-control`): quick apps, volume, do
  not disturb, night light (Nakaniwa's own, `box/desktop/nightlight/`), tiled windows, screenshot,
  clipboard, color picker, full screen, desktop, look, player, CPU / memory / disk, power. It is a `LazyLoader`: nothing runs
  while it is closed;
- its everyday apps, Ubuntu's where Arch has them, installed by `[packages]` and dressed by
  `apply.sh`: Loupe (images), Papers (PDF), mpv (video, sound), File Roller in Thunar, Resources
  (system monitor), pavucontrol, a calculator, clocks, characters, disks; in the terminal Neovim
  (color scheme, a small `init.lua` only without a config of your own), lazygit, eza, bat, fzf and
  zoxide. Zathura, btop and VS Code (Code - OSS) are dressed too when you install them. Files open
  in the right app (`xdg-mime`). Ghostty's native tabs (Ctrl+Shift+T) get a slim tab bar
  (`assets/ghostty/tabs.css`). rofi has a calculator and emoji (Ctrl+Tab in the launcher, Alt+F2);
- its own commands: `assets/bin/<name>.sh`, installed by its `apply.sh` as `~/.local/bin/<name>`
  (removed with the rice).

Rice files are text: images, fonts and config formats (`.css`, `.conf`, `.json(c)`, `.yml`,
`.lua`, `.qml`, `.rasi`…); anything else goes in `[[download]]`.

## Live mode: rice dev

```bash
rice dev my-rice        # leave it running (Ctrl+C stops it)
```

| You save | You see |
|---|---|
| `rice.toml` | Hyprland settings, terminal colors, GTK look, wallpaper, window title bar colors |
| `assets/hypr/*.lua` | Hyprland reloads by itself |
| `assets/waybar/*` | waybar reloads |
| `assets/quickshell/*` | quickshell reloads by itself |
| `assets/eww/*` | eww reloads |
| `assets/mako/*`, `swaync`, `dunst` | notifications reload |
| `assets/wallpapers/*` | wallpaper |
| packages, components or downloads in `rice.toml` | the whole rice is applied again (what failed is said there, the rest in `rice log`) |
| `apply.sh` | not live: `rice apply my-rice` |

## Components

`requires = [...]`: `waybar`, `quickshell`, `eww`, `rofi`, `fuzzel`, `wofi`, `mako`, `swaync`,
`dunst` — details and the configuration file each one needs: `box/desktop/look/components/README.md`.
A component's configuration is the folder `assets/<component>/` of the rice, linked as
`~/.config/<component>`. Bars, widgets and notifications start with the desktop and are restarted
when the rice changes (logs: `~/.cache/nakaniwa/full/<name>.log`).

eww is not in Arch's official repositories: Nakaniwa builds it from its source the first time (about
5 minutes). It is the Wayland build: windows use `:exclusive`, `:focusable`, `:stacking`, not the
X11 `:windowtype` (LARP Lite's X11 eww kit is not part of Nakaniwa).

## apply.sh

Run after `rice.toml`, on every apply (keep it idempotent; no `rice_begin`/`rice_end`). Helpers
(`box/desktop/look/look.sh`, the Box's look engine, sourced through `extensions/ricing/lib.sh`):

| Helper | Effect |
|---|---|
| `autostart <name> <command>` | a program started with the desktop, restarted when the rice changes |
| `set_wallpaper <image\|folder> [minutes]` | wallpaper |
| `shell_rc <<'EOF' … EOF` | terminal prompt and aliases |
| `link_config <component> "$HERE"` | link `assets/<component>/` as `~/.config/<component>` |
| `pacman_install <pkg…>` | install packages |
| `managed <path…>` | a file to remove when the rice is changed or reset |

Variables: `$HERE` (the rice folder), `$RICE_DATA` (copy of `assets/` and downloads), `$CFG`
(`~/.config`), `$BIN` (`~/.local/bin`), `$FULL` (`~/.config/nakaniwa/full`).

## Working with an AI

Any AI works, free or paid: the step-by-step guide is **[AI-RICING.md](AI-RICING.md)** (in French:
[AI-RICING.fr.md](AI-RICING.fr.md)); `rice ai <id>` prints its short version. Four ways
([decision 0007](decisions/0007-working-with-ai.md)):

- **A. Claude Desktop**: `rice connect` once adds the **nakaniwa** MCP tools (Claude Desktop runs
  `wsl.exe -d <instance> -u <user> -- python3 …/rice-mcp.py`).
- **B. An agent opened in the rice folder** (Claude Code, VS Code + Copilot, Cursor, Codex…): it
  reads `AGENTS.md` (Claude Code: `CLAUDE.md`, which imports it) and `RECIPES.md`.
- **C. Any other MCP app** (LM Studio, Jan, Cursor, VS Code…): `rice connect --print` gives the entry.
- **D. Any chat** (claude.ai Free, ChatGPT, Gemini, Le Chat…): `rice chat <id> "<idea>"` copies the
  first message, writes every answer the user copies, and copies back what the AI asked for
  (`=== NEED: … ===`), a screenshot (key s) or a report of errors. Answers may change part of a file
  (`=== EDIT: … ===`, SEARCH / REPLACE). By hand: `rice ask <id>` / `rice take <id>`.

## Editing from Windows

The Nakaniwa instance sees your Windows drives under `/mnt/c`. Keep a rice in a Windows folder (ideally
the clone of its GitHub repository), edit it with any Windows tool, and in Nakaniwa:

```bash
rice apply my-rice --from 'C:\Users\you\rices\my-rice'     # or /mnt/c/Users/you/rices/my-rice
rice dev my-rice --from 'C:\Users\you\rices\my-rice'
```

Every save on Windows is copied into the instance within a second and shown. `rice shot` copies the
preview back to that folder.

## Fonts

Put `.ttf` / `.otf` files in `assets/fonts/` (or a `[[download]]` with `dest = "assets/fonts/"`): they are
installed for every program while the rice is on, and removed with it. Use their family name in
`rice.toml` (`rice get` prints it, `fc-scan <file>` too). Each needs its `[[credits]]`.

## Sharing your rice

`rice export <id> <folder>` copies the rice to a folder of its own (with a README); push it to a
GitHub repository, and others install it in Nakaniwa with `rice install <owner>/<repo>`. `rice check`
(and the CI) check `rice.toml` (`engine = "full"` required, `[packages] pacman` only: `apt` is
refused; names that Arch does not have are listed), the preview, file types and sizes, `[[credits]]` for every
image or font (`what` = its path, its name or its folder); `[hyprland]` values in range; `assets/hypr/rice.lua` must be valid Lua
(when `luac` is installed) and must not set `hl.monitor` or start Nakaniwa's helpers; a component's
configuration must exist (`assets/waybar/config.jsonc`, `assets/quickshell/shell.qml`).

**Installing one** (`rice install`, or *New rice* in Make a rice) first says what it installs and runs, with
the lines worth reading. That list is a help, not a proof: a rice runs with your rights, so only install
rices from people you trust. A rice of yours is never replaced: with the same id, the new one becomes
`<id>-2`. Installing again from the same place is an update; the copy it replaces is kept in its versions.
