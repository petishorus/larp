# Making a rice

A **rice** is a complete look for LARP: theme, icons, fonts, wallpapers, bar, terminal,
colors of the window. Anyone can make one, try it in a minute, and share it — no access to this
repository is needed.

This page is about **LARP Lite** (XFCE in WSL). Rices for **LARP Full** (Hyprland in the VMware VM)
use the same format with `engine = "full"`: see [RICES.md](../../../docs/RICES.md).

- [Quick start](#quick-start)
- [Folder layout](#folder-layout)
- [rice.toml reference](#ricetoml-reference)
- [Your rice = your GitHub repository](#your-rice--your-github-repository-recommended)
- [Live mode: rice dev](#live-mode-rice-dev)
- [Widgets, tiling and components](#widgets-tiling-and-components)
- [apply.sh: going further](#applysh-going-further)
- [Images, fonts and big files](#images-fonts-and-big-files)
- [Sharing your rice](#sharing-your-rice)
- [Rules checked automatically](#rules-checked-automatically)

## Quick start

In a terminal inside the desktop:

```bash
rice new my-rice          # creates ~/.config/wsl-desktop/rices/my-rice from the template
# or: rice new my-rice --widgets             ready-made eww widgets (recommended for a rich look)
# or: rice new my-rice --like command-center a copy of an existing rice to change
```

1. Edit `~/.config/wsl-desktop/rices/my-rice/rice.toml` (theme, colors, wallpaper…).
   From Windows, the folder is `\\wsl$\<distro>\home\<you>\.config\wsl-desktop\rices\my-rice`.
2. Put your wallpaper(s) in `assets/wallpapers/`.
3. `rice apply my-rice` — the desktop closes and reopens with your rice.
   Then `rice dev my-rice` (live mode): every file you save shows at once. Repeat 1–3.
4. `rice shot my-rice` — takes the preview image (`preview.jpg`) of what is on screen.
5. `rice check my-rice` — tells you if it is ready to share (until step 4 it reports the missing
   preview: that is normal).

`rice apply`, `rice dev` and `rice shot` act on the desktop: run them in a terminal **inside** the
LARP Lite window (`Alt` + `Enter`), not in VS Code or Windows Terminal — they refuse to run there.

**With an AI** — three ways, below: Claude Desktop connected to your rices (`rice connect`), any
plain chat (`rice ask` / `rice take`), or an assistant opened in the rice folder (Claude Code, VS
Code connected to the LARP Lite distro (`WSL-Desktop`), `rice edit my-rice`): the folder's `CLAUDE.md` and
`RECIPES.md` explain the format, the rules, the test loop and step-by-step recipes.

### Claude Desktop working on your rice (recommended: `rice connect`)

```bash
rice connect                 # once: adds the LARP Lite tools to Claude Desktop on Windows
```

Quit Claude Desktop completely and reopen it; in a new chat, `+` › *Connectors* lists
**larp**. Then just ask, e.g. *"Use larp: make me a cyberpunk rice with a vertical
bar"*. Claude reads the documentation, creates or edits any file of your rice, checks it after each
change, reads the errors (`rice apply`, eww), sees which themes, icons and fonts are installed,
checks packages and downloads wallpapers — any model (Sonnet or Opus). Keep `rice dev <id>`
running in the desktop and tell it what you see (or paste a screenshot). It cannot drive the
desktop: you run `rice apply`, `rice dev` and `rice shot` yourself. Built-in rices are read-only:
it makes your own copy. Not listed after a restart? Your account may not allow local connectors:
use the chat way below.

### With any AI, even a free account (plain chat, no file access)

A chat on claude.ai (any model, Sonnet on a free account included) cannot open your files or run
commands. These commands do it for it, so it can do **everything** an assistant with file access
does: change any file, create scripts, delete files, fetch wallpapers, fix errors.

```bash
rice new my-rice --widgets   # start from ready-made widgets (or plain: rice new my-rice)
rice apply my-rice           # once, in the desktop; then keep  rice dev my-rice  running
rice ask my-rice             # copies to the clipboard: rules, full documentation, what is installed
                             # (themes, icons, fonts, tools), recent errors, every file of the rice
#   → start a NEW chat, paste, replace the last line by what you want, send
#   → copy the WHOLE answer (copy button), then:
rice take my-rice            # writes / deletes the files of the answer (only inside the rice),
                             # checks them, tells you what to run next (e.g. rice apply)
rice take my-rice --undo     # back to the files before the last take
```

In the same chat afterwards:

| The assistant… | You run, then paste the output |
|---|---|
| needs the current state again (after several takes, errors on screen) | `rice ask my-rice --update` |
| asks for a file not included (big file) | `rice ask my-rice --file <path>` |
| gives a link to a wallpaper / image / font | `rice get my-rice <url> assets/wallpapers/` (nothing to paste) |
| needs the sha256 of a big download | `rice sha <url>` |
| asks whether a package exists | `apt-cache policy <package>` |

You can also paste a screenshot of the desktop in the chat (Win + Shift + S, then Ctrl + V): it
is the best way to show what is wrong. If `rice take` prints lines starting with `x`, paste them:
the assistant fixes them. When the chat gets long or slow, start a new one with `rice ask my-rice`
(it always sends the current files).

`rice reset` brings back the default look at any time. `rice log` shows what the last apply did.

## Folder layout

```
my-rice/
├── rice.toml      required   description and settings
├── preview.jpg    required   what it looks like (rice shot makes it)
├── assets/        optional   wallpapers, configs, small images
├── apply.sh       optional   extra steps in bash
└── README.md      optional   anything you want to tell
```

## rice.toml reference

Only `schema`, `id`, `name`, `version`, `author`, `description` and `license` are required.
Everything else is optional: a rice changes only what it sets, the rest stays the default look.

```toml
schema      = 2
id          = "my-rice"            # = folder name: lowercase letters, digits, "-"
name        = "My Rice"
version     = "1.0.0"
author      = "your-github-name"
description = "One line, under 120 characters"
license     = "MIT"                # license of your own files (SPDX id)
tags        = ["dark", "blue"]
homepage    = "https://github.com/you/my-rice"

[look]
gtk_theme    = "Arc-Dark"          # installed theme (packages below, or apply.sh)
icon_theme   = "Papirus-Dark"
cursor_theme = "Adwaita"
font         = "Inter 10"
mono_font    = "JetBrains Mono 10"
title_font   = "Inter Semi-Bold 9" # window titles
workspaces   = ["web", "code", "chat", "music"]
buttons      = "CHM|"              # C close, H minimize, M maximize, O menu, S shade; "|" = title

[wallpaper]
path     = "assets/wallpapers"     # an image, or a folder (random rotation)
interval = 30                      # minutes (0 = no rotation)

[window]                           # the title bar of the LARP Lite window
bar    = "#1e1e2e"
text   = "#cdd6f4"
accent = "#89b4fa"

[terminal]
font       = "JetBrains Mono 11"
foreground = "#cdd6f4"
background = "#1e1e2e"
cursor     = "#f5e0dc"
opacity    = 0.95                  # 0.3 to 1
palette    = ["#45475a", "#f38ba8", "#a6e3a1", "#f9e2af", "#89b4fa", "#f5c2e7", "#94e2d5", "#bac2de",
              "#585b70", "#f38ba8", "#a6e3a1", "#f9e2af", "#89b4fa", "#f5c2e7", "#94e2d5", "#a6adc8"]

[packages]
apt = ["arc-theme"]                # Ubuntu 24.04 packages

requires = ["eww"]                 # components (see below): eww, bspwm, i3, polybar, rofi, dunst, conky, feh
[eww]
open = ["bar", "dashboard"]        # eww windows to open, defined in assets/eww/eww.yuck

[[download]]                       # big / third-party files, fetched at install (see below)
url     = "https://github.com/owner/pack/releases/download/v1.0/walls.tar.xz"
sha256  = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
dest    = "assets/wallpapers/"     # extracted here (archives) or copied here
license = "CC-BY-4.0"
# strip = 1                        # drop the first folder level of the archive

[[credits]]                        # one per image, font or theme you did not make
what    = "Mountain wallpaper"
author  = "Jane Doe"
license = "CC-BY-4.0"
source  = "https://unsplash.com/…"
```

What `rice apply` does, in order: default look → packages → components → downloads → theme and
fonts → wallpaper → window and terminal colors → eww widgets → `apply.sh` (if any).

## Your rice = your GitHub repository (recommended)

The comfortable way to work on a rice — and the one that makes sharing free — is to give it its own
GitHub repository, cloned in a **Windows folder**: every tool can open it (Claude Desktop, VS Code,
the Explorer), git keeps its history, and the desktop shows it live.

**Once:**
1. On GitHub, create an empty repository, e.g. `my-rice` (**private** is fine — see below).
2. Clone it in Windows (PowerShell, [Git for Windows](https://git-scm.com/download/win)):
   `git clone https://github.com/<you>/my-rice.git C:\Users\<you>\rices\my-rice`
3. In a terminal inside the desktop:
   ```bash
   rice new my-rice
   rice export my-rice /mnt/c/Users/<you>/rices/my-rice     # copies it there + README + .gitignore
   rice apply my-rice --from /mnt/c/Users/<you>/rices/my-rice
   ```

**Every session:** in the desktop, `rice dev my-rice --from /mnt/c/Users/<you>/rices/my-rice`, then
edit the Windows folder (or let your AI assistant do it): every save shows within a second.
`rice shot my-rice` also copies `preview.jpg` back to the Windows folder.

**Share a version:** commit and push the folder (`git add -A`, `git commit -m "…"`, `git push`, or
GitHub Desktop). Others install and update it with:

```bash
rice install <you>/my-rice      # also: https://github.com/<you>/repo/tree/main/rices/my-rice
rice update my-rice
```

**Private repositories work**: invite your friends on GitHub (*Settings › Collaborators*). `rice
install` first tries without a password, then uses the GitHub sign-in of **Git for Windows** — if a
window asks you to sign in to GitHub, do it once. Without Git for Windows: clone the repository
yourself and `rice install /mnt/c/…/<folder>`.

Images you may not redistribute (anime screenshots, wallpapers from the web…) are fine in a private
repository shared with friends, but keep them out of public ones and of the official gallery.

Windows paths are accepted everywhere a folder is (`--from 'C:\Users\you\rices\my-rice'`, in quotes).
The copy goes one way, Windows → WSL: always edit the Windows folder.

## Live mode: rice dev

`rice apply` restarts the desktop, which is fine to switch rices but slow to fine-tune one. While
you work on a rice, run in a terminal inside the desktop:

```bash
rice apply my-rice      # once, so packages and components are installed
rice dev my-rice        # then leave it running
```

Every file you save is shown at once, without restarting:

| You save | You see |
|---|---|
| `rice.toml` | theme, icons, fonts, terminal colors, wallpaper, window title bar colors |
| `assets/eww/*` | eww widgets reloaded: exactly the `[eww] open` windows, new or renamed ones included |
| `assets/wallpapers/*` | wallpaper |
| `*.css` | GTK style reloaded |
| `picom.conf` | effects restarted |
| `apply.sh` | not live: run `rice apply my-rice` when you are done |

`Ctrl+C` stops it. Run `rice apply my-rice` at the end so everything is saved the normal way.

## Widgets, tiling and components

The look of famous setups (dashboards, big clocks, gauges, custom bars, like on r/unixporn) comes
from **widgets**. LARP Lite runs X11, so the tools are the X11 ones:

| Component (`requires`) | For |
|---|---|
| `eww` | widgets: bars, dashboards, clocks, gauges, launch cards, music… — the main tool |
| `bspwm`, `i3` | tiling window managers (with `set_session` in apply.sh) |
| `polybar` | status bar |
| `rofi` | launcher and menus |
| `dunst` | notifications |
| `conky` | desktop system monitor |
| `feh` | wallpaper outside XFCE |

**The eww kit — widgets ready to assemble.** `rice kit my-rice` copies `assets/eww/kit/`: bars
pieces (workspaces, clock, system line, power menu), cards, rings and gauges, big clock, weather,
calendar, processes, dock and launch cards, all themed by a few `$kit-…` colors. They already work,
so a rice is assembled rather than written — the easiest path, for people and for small AI models.
`rice new my-rice --widgets` starts from a layout that uses it. Reference: `linux/eww-kit/KIT.md`.
`rice check` also lints eww: CSS that GTK3 rejects, cut labels, window/class clashes, missing
scripts or windows.

`eww` is built the first time (about 5 minutes). Put its configuration in `assets/eww/`
(`eww.yuck`, `eww.scss`, `scripts/`): it is linked to `~/.config/eww`, so live edits work, and the
windows of `[eww] open` start with the desktop. Complete example: **`rices/command-center/`**
(top bar, giant clock, telemetry gauges, launch cards, system panel). eww documentation:
<https://elkowar.github.io/eww/>.

Hyprland, Quickshell and other Wayland-only tools do not run in this X11 desktop (an experimental
test of Hyprland in WSL is in `tools/probe-hyprland.sh`). Their looks translate well to eww: the
kit's vertical bar and cards are a good start for a Caelestia-like rice. Heavy blur and animations cost more here than on a native GPU desktop.

## apply.sh: going further

For anything `rice.toml` does not cover (custom bar, picom effects, GTK CSS, prompt, another window
manager…), add an `apply.sh`. It runs **after** the settings of `rice.toml`, with these helpers:

| Helper | Effect |
|---|---|
| `apt_install <pkg…>` | install packages |
| `write_xsettings <gtk> <icons> <font> <mono>` | theme, icons, fonts (scaling handled) |
| `write_xfwm <gtk> <title font> ["a b c d"] ["CHM\|"]` | window borders, workspace names, buttons |
| `set_wallpaper <image\|folder> [minutes]` | wallpaper |
| `autostart <name> <command>` | run something every time the desktop opens |
| `on_first_session <id> <script>` | run a script once, in the next desktop session |
| `shell_rc <<'EOF' … EOF` | terminal prompt and aliases |
| `set_session <command>` | another window manager (i3, bspwm…) |
| `managed <path…>` | a file to remove when the rice is changed or reset |

Variables: `$HERE` (your rice folder), `$RICE_DATA` (copy of `assets/` and downloads),
`$CFG` (`~/.config`), `$XF` (XFCE settings folder), `$BIN` (`~/.local/bin`), `$SCALE` (1 or 2).

Do not call `rice_begin` / `rice_end` (the `rice` command does), and keep it idempotent: it is run
again every time the rice is applied. Examples: `rices/hacker/apply.sh`, `rices/command-center/apply.sh`.

## Images, fonts and big files

Git keeps every version of every file forever, so heavy files would slow down everyone's install.

- **Small files go in `assets/`**: under **4 MB per file** and **15 MB per rice**. Compress
  wallpapers (JPG quality 85, or WebP; 2560 px wide is plenty).
- **Big files and third-party packs go in `[[download]]`**: host them on a GitHub release of your
  own repository (or the author's), give the `sha256` (`sha256sum file`). They are downloaded when
  the rice is applied, checked, and cached; a wrong checksum stops the install.
- **Themes** are best installed from Ubuntu packages (`[packages]`) or from their official
  repository in `apply.sh`, never copied into the rice.
- **Credit everything you did not make** in `[[credits]]`, with its license. Only use images you
  are allowed to share (your own, CC0, CC-BY with credit, Unsplash…).

## Sharing your rice

**Option 1 — your own repository (no review, instant).** See
[Your rice = your GitHub repository](#your-rice--your-github-repository-recommended): push it, and
anyone with access installs it with `rice install you/your-repo` (public or private). A rice in a
subfolder works too: `rice install https://github.com/you/repo/tree/main/rices/my-rice`.

`rice install` checks the rice, shows what it installs and its script, and asks before installing.
`rice update <id>` fetches the latest version, `rice remove <id>` deletes it.

**Option 2 — the official gallery (reviewed).** Open a *Propose a rice* issue with the link of your
repository, or a pull request; once accepted, it ships with LARP Lite and appears in the README
gallery. See [CONTRIBUTING.md](../../../CONTRIBUTING.md#add-your-rice-to-the-gallery). Everything in it must
be shareable (credits and licenses).

## Rules checked automatically

`rice check` (and the CI on every pull request) refuses a rice when:

- `rice.toml` is invalid or misses a required field, or `id` ≠ folder name;
- there is no preview, or it is over 1.5 MB or not screen-shaped (≥ 960 px wide);
- a file is over 4 MB, the rice is over 15 MB, or contains binaries / archives / links;
- images or fonts are in `assets/` without `[[credits]]`;
- a `[[download]]` is not https, has no `sha256`, no license, or writes outside `assets/`;
- `apply.sh` has a syntax error, calls `rice_begin`/`rice_end`, or wipes a home or system folder;
- eww: `eww.yuck` has unbalanced parentheses, a window of `[eww] open` does not exist, a script,
  include or import is missing, or `eww.scss` uses CSS that GTK3 rejects (which would disable the
  whole file: `line-height`, `display`, `gap`, `width`, `transform`, negative margins, `#rrggbbaa`…).

It warns (without refusing) when `apply.sh` pipes a download straight into a shell, when an eww
label with `letter-spacing` lacks `:show-truncated false` (it would be cut with "…"), and when an
eww window name is also a CSS class (the style would apply to the whole window).
