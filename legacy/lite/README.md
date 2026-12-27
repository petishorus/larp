> **Set aside.** LARP Lite (XFCE in WSL) is no longer maintained: LARP now runs Hyprland on Arch in
> WSL (decision [0017](../../docs/decisions/0017-box-and-extensions.md)). This is its README as it
> was; its paths (`windows/`, `linux/`, `rices/`) are now under `legacy/lite/`.

<p align="center">
  <img src="../../docs/banner.webp" alt="LARP — Linux Aesthetic Rice Playground" width="100%">
</p>

<p align="center">
  <img alt="Windows 10/11" src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?logo=windows&logoColor=white">
  <img alt="LARP Lite: WSL 2" src="https://img.shields.io/badge/LARP%20Lite-WSL%202-4E9A06?logo=linux&logoColor=white">
  <img alt="LARP Full: VM, in progress" src="https://img.shields.io/badge/LARP%20Full-VM%20·%20in%20progress-8A2BE2">
  <img alt="Ubuntu 24.04" src="https://img.shields.io/badge/Ubuntu-24.04-E95420?logo=ubuntu&logoColor=white">
  <img alt="License MIT" src="https://img.shields.io/badge/License-MIT-yellow">
</p>

<p align="center">
  <b>LARP — Linux Aesthetic Rice Playground.</b><br>
  A real Linux desktop one click away from Windows, made to be <i>riced</i>: try looks, build your own with any AI, share them.<br>
  <sub>Look the part · no dual boot · no login screen · your other WSL distros untouched</sub>
</p>

<p align="center">
  <img src="../../docs/showcase.jpg" alt="Three rices: base, command-center, hacker" width="100%">
</p>

**LARP** gives you a Linux desktop whose whole look — theme, bars, widgets, dock, terminal, wallpapers — is a **rice** you apply, edit live and share with one command. Make your own alone or with an AI (Claude Sonnet or Opus, free accounts included), keep it in your own GitHub repository, install other people's.

| Engine | What it is | For |
|---|---|---|
| **LARP Lite** — available | XFCE (X11) in its own **WSL** instance, in a clean resizable window. Nothing else to install. | most rices: eww widgets, picom effects, GTK themes, tiling WMs (i3, bspwm), rofi, polybar… |
| **LARP Full** — in progress | A Linux virtual machine with real 3D acceleration, disguised as a Windows app. | GPU-based tools WSL cannot run: Hyprland, Quickshell, shaders, fluid animations ([why](../../docs/decisions/0008-hyprland-on-wsl.md)) |

```bash
rice list                     # show available rices
rice apply command-center     # apply one (the desktop reopens with the new look)
rice new my-rice --widgets    # start your own with ready-made widgets…
rice dev my-rice              # …and see every saved change at once
```

**Why it is built this way:** every technical choice, with the alternatives that lost, is in
[docs/decisions/](../../docs/decisions/README.md); the story of the project in [docs/HISTORY.md](../../docs/HISTORY.md); what comes next in [ROADMAP.md](../../ROADMAP.md).

## Get started

| | |
|:-:|---|
| **1** | **Install** — in PowerShell: `git clone https://github.com/petishorus/larp.git`, then `cd larp`, `Set-ExecutionPolicy -Scope Process Bypass`, `.\windows\install.ps1` ([details](#install)) |
| **2** | **Open** *LARP Lite* from the Start menu. `Ctrl` + `Alt` + `F` toggles full screen. |
| **3** | **Rice it** — `rice apply command-center`, or make your own with `rice new my-rice --widgets`, alone or with an AI ([how](#make-your-own-rice)). |

---

## Contents

- [What you get](#what-you-get)
- [Requirements](#requirements)
- [Install](#install)
- [Update](#update)
- [Daily use](#daily-use)
- [Rices](#rices)
- [Make your own rice](#make-your-own-rice)
- [Develop and test](#develop-and-test)
- [How it works](#how-it-works)
- [Why it is built this way](#why-it-is-built-this-way)
- [Troubleshooting](#troubleshooting)
- [Uninstall](#uninstall)

## What you get

| | |
|---|---|
| **Default look** | Clean, macOS-like desktop: slim top bar (app menu, clock), centered dock with zoom, window buttons on the left, rounded corners and soft shadows, dark WhiteSur theme, Papirus icons, Inter font, custom wallpaper. |
| **`hacker` rice** (example) | Black + neon green, Kali-style top bar (`root`, *recon / exploit / dev / misc* workspaces, CPU · RAM · IP), neon glow, Kali-style prompt, fastfetch, rotating matrix wallpapers, `cmatrix` / `hollywood`. |
| **Windows integration** | A **LARP Lite** icon on your desktop and Start menu. Opens straight into Linux, keeps WSL running while the window is open, releases it when you close it. Links open in your Windows browser. |

The desktop shares everything with your usual WSL: same files, same tools, same terminal and VS Code environment. Your Windows drives are under `/mnt/c`, `/mnt/d`…

## Requirements

- Windows 11, or Windows 10 22H2, fully updated
- Virtualization enabled (it is on most PCs)
- ~2 GB of free disk space and an internet connection
- Administrator rights **only** if WSL is not installed yet

## Install

1. **Get the project**
   - Click **Code › Download ZIP** on GitHub and extract it, **or**
   - `git clone https://github.com/petishorus/larp.git`

2. **Open PowerShell in the project folder** (right-click the folder › *Open in Terminal*) and run:

   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass
   .\windows\install.ps1
   ```

   The first line only allows scripts in this window; it does not change your system settings.

3. **Follow the prompts** (10–20 minutes):
   - If WSL is missing, it gets installed: accept the admin prompt, **restart Windows**, then run the same commands again.
   - If Ubuntu is created, you choose a **Linux username and password**.
   - Your Linux password is asked for `sudo` during the install, and once more at the end to enable automatic login.

4. **Open "LARP Lite"** from your desktop or Start menu.

### Install options

| Option | Effect |
|---|---|
| `-Rice hacker` | Apply a rice right away |
| `-Distro <name>` | Use an existing WSL distribution instead of the dedicated one (must be Ubuntu 24.04) |
| `-Width 1920 -Height 1080` | Force the window size |
| `-Fullscreen` / `-Windowed` | Open the desktop full screen or in a window by default (remembered) |
| `-Sharp` / `-NoSharp` | Scaled screen (150 %, 200 %…): sharp text with WSLg, or WSLg's own (blurrier) scaling. Asked once otherwise |
| `-Transport rdp` | Use Remote Desktop instead of WSLg (see [How it works](#how-it-works)) |
| `-Firefox` | Also install Firefox inside the desktop (Mozilla's packages; links still open in your Windows browser). Later: `wsld-firefox`, remove with `wsld-firefox --remove` |
| `-Quick` | Skip package installation (used for updates and testing) |

**Your existing WSL distros are never modified.** LARP Lite creates its own dedicated instance, `WSL-Desktop` (Ubuntu 24.04; the name is kept from the project's first name, see [0010](../../docs/decisions/0010-visible-and-internal-names.md)), next to them. Re-running the installer detects that instance and your previous settings and reuses them. If another distro is running its own Remote Desktop server (which would block port 3390), the installer asks before touching it.

Display scaling (100 %, 150 %, 200 %…) and window size are detected from Windows.

**Sharp text on a scaled screen.** WSLg enlarges Linux windows itself, which blurs the desktop. The installer offers to turn that off (it writes `%USERPROFILE%\.wslgconfig` and needs a `wsl --shutdown`). Side effect: Linux apps opened *outside* the desktop, from any distro, then look small. Undo with `install.ps1 -NoSharp`.

## Update

```powershell
.\windows\update.ps1
```

This pulls the latest version (`git pull`) and re-runs the installer. **Nothing is lost**: your distro, current rice, window size and saved login are kept; only the project files and settings are refreshed.

Downloaded the ZIP instead of cloning? Download the new ZIP and run `.\windows\install.ps1` from it.

## Daily use

| Shortcut | Action |
|---|---|
| `Alt` + `Space` | App menu |
| `Alt` + `Enter` | Terminal |
| `Alt` + `E` | File manager |
| `Ctrl` + `Alt` + `F` | Window ⇄ full screen |

> The desktop runs in a window, so Windows keeps the ⊞ key for itself. That's why shortcuts use `Alt`.

**The window.** LARP Lite opens in its own window, with a slim dark title bar:
- **move** it by dragging the bar; **resize** it from the left, right and bottom edges;
- **full screen**: the bar's button, a double-click on the bar, or `Ctrl` + `Alt` + `F`. In full screen, bring the mouse to the top of the screen for an **Exit full screen** button;
- its size and position are remembered. The Start menu also has **LARP Lite (Full screen)** and **LARP Lite (Window)**; the default is set with `install.ps1 -Fullscreen` or `-Windowed`.

**Copy and paste** work between Windows and the desktop (text). In the terminal: `Ctrl` + `V` pastes, `Ctrl` + `Shift` + `C` copies (`Ctrl` + `C` stops the running program, as usual on Linux).

Closing the window is enough — WSL is released automatically. When you apply a rice from inside the desktop, it closes and **reopens by itself** with the new look.

## Rices

A *rice* is a complete look for the desktop: theme, icons, fonts, wallpapers, bar, dock, terminal, window colors. Switch between them with one command, make your own in minutes, and share it with anyone.

<!-- (LARP Lite gallery, kept for the record) -->
| Preview | Rice |
|---|---|
| <img src="rices/base/preview.jpg" width="360" alt="Base"> | **Base**<br>The clean macOS-like default look: slim top bar, centered dock, dark WhiteSur theme<br><sub>by LARP · MIT</sub><br>default look |
| <img src="rices/command-center/preview.jpg" width="360" alt="Command Center"> | **Command Center**<br>Red tactical dashboard: giant clock, live telemetry, launch cards, system terminal (eww widgets)<br><sub>by petishorus · MIT</sub><br><code>rice apply command-center</code> |
| <img src="rices/hacker/preview.jpg" width="360" alt="Hacker"> | **Hacker**<br>Black and neon green, Kali-style bar, glowing terminal, rotating matrix wallpapers<br><sub>by petishorus · MIT</sub><br><code>rice apply hacker</code> |
<!-- (end of the LARP Lite gallery) -->

| Command | Effect |
|---|---|
| `rice list` | List rices (`*` = active) |
| `rice info <name>` | Author, description, what it installs |
| `rice apply <name>` | Apply a rice |
| `rice reset` | Back to the default look |
| `rice install <owner/repo>` | Install a rice shared on GitHub, public or private (also a full link or a folder) |
| `rice update <name>` / `rice remove <name>` | Update / delete an installed rice |
| `rice new <name> [--widgets \| --like <rice>]` | Start your own rice: empty, with ready-made widgets, or from an existing one |
| `rice ask <name>` / `rice take <name>` | Work with any AI chat (free accounts too): copy your rice to the chat, apply its answer |
| `rice connect` | Let Claude Desktop work on your rices directly (edit, check, logs, installed themes) |
| `rice get <name> <url> <assets/…/>` | Download an image, font or config into a rice |
| `rice kit <name>` | Add / update the eww widget kit in a rice |
| `rice export <name> <folder>` | Copy your rice into its own folder / GitHub repository clone, with a README |
| `rice edit <name>` | Open its folder (VS Code, or the file manager) |
| `rice dev <name>` | Live mode: every saved change shows at once, no restart (`--from <folder>`: edit it in a Windows folder) |
| `rice shot <name>` | Take its preview image (inside the desktop) |
| `rice check <name>` | Check it before sharing |
| `rice log` | Output of the last apply / reset |

Run them in a terminal inside the desktop: the rice is applied, then the desktop closes and reopens with the new look. Each rice starts from the default look, so switching never leaves anything behind.

**Install someone's rice:** `rice install their-name/their-repo`. It is checked, then you see what it installs (packages, downloads, script) and confirm. Only install rices from people you trust.

## Make your own rice

```text
 rice new my-rice ──► rice apply my-rice ──► rice dev my-rice ──► rice shot my-rice ──► rice check my-rice ──► share
   template            installs what           edit, save,          preview.jpg            [ok]                 your repo
                       it needs (once)         see it live                                                      or a PR
```

1. **Create** — `rice new my-rice` makes `~/.config/wsl-desktop/rices/my-rice/` from the template; `--widgets` adds a ready-made top bar, dock and desktop cards (the eww kit), `--like command-center` copies an existing rice.
2. **Apply once** — `rice apply my-rice`, in a terminal *inside* the desktop.
3. **Edit live** — keep `rice dev my-rice` running in the desktop, and edit `rice.toml`, `assets/`… (`rice edit my-rice` opens the folder). Every save shows at once.
4. **Preview & check** — `rice shot my-rice` then `rice check my-rice` (must print `[ok]`).
5. **Share** — `rice export my-rice <folder>` puts it in a clone of its own GitHub repository (public **or private**); push it, and friends run `rice install you/your-repo`, then `rice update` for new versions. To get it into the official gallery above, see **[CONTRIBUTING.md](../../CONTRIBUTING.md)**.

What a rice can use: GTK/icon themes, fonts, wallpapers (rotating), terminal palette, window title bar colors, XFCE panel and dock, picom effects, **eww** widgets (bars, dashboards, gauges), **rofi**, **dunst**, **conky**, **polybar**, tiling window managers (**i3**, **bspwm**). Ready-made widgets (the **eww kit**: bars, cards, rings, weather, calendar, dock, power menu) come with `rice new --widgets` or `rice kit`; `rices/command-center` is a full widget-based example. Everything is in **[docs/RICES.md](docs/RICES.md)**.

### With an AI (Claude Sonnet or Opus, free account included)

Say what you want ("a cyberpunk rice with a vertical bar"), keep `rice dev my-rice` running in the desktop, tell the AI what you see (or paste a screenshot). Three ways, from the most to the least practical:

| Your setup | Do once | Then |
|---|---|---|
| **Claude Desktop** (any account that allows local MCP servers) | `rice connect`, then quit and reopen Claude Desktop | Ask in any chat: *"Use larp: …"*. It edits any file of your rice, checks its work, reads the errors and what is installed, downloads wallpapers. |
| **Any chat** (claude.ai on the web, free account) | — | `rice ask my-rice` copies the rules, the docs, what is installed and your files: paste them in a new chat. Copy the whole answer, `rice take my-rice` applies it (`--undo` to go back). |
| **Claude Code / VS Code** connected to the LARP Lite distro (`WSL-Desktop`) | — | Open the rice folder: it reads its `CLAUDE.md` and `RECIPES.md`. In a clone of this repository, `/new-rice <id> <description>` also exists. |

Details: [docs/RICES.md](docs/RICES.md#claude-desktop-working-on-your-rice-recommended-rice-connect). To keep the rice in a Windows folder (its own GitHub repository), use `--from` — see [docs/RICES.md](docs/RICES.md#your-rice--your-github-repository-recommended).

> Hyprland, Quickshell and other GPU-based Wayland tools cannot run properly in WSL — investigated in depth in [docs/decisions/0008](../../docs/decisions/0008-hyprland-on-wsl.md). In LARP Lite their looks are reproducible with eww + picom (the kit's vertical bar and cards are a good start); the real tools are the reason for **LARP Full**.

## Develop and test

The project is meant to be edited and tested directly on your own PC.

1. **Clone** the repository into a Windows folder ([Git for Windows](https://git-scm.com/download/win) or `winget install Git.Git`):
   ```powershell
   git clone https://github.com/petishorus/larp.git C:\Users\<you>\Projects\larp
   ```
2. **Edit** the files (e.g. `code C:\Users\<you>\Projects\larp`).
3. **Test** your change:

   | You changed… | Test with |
   |---|---|
   | a rice (`rices/…`) | `rice apply <name>` inside the desktop, after `.\windows\install.ps1 -Quick` |
   | `linux/lib.sh`, `linux/base/…` | `.\windows\install.ps1 -Quick` (~1 min) |
   | packages or `linux/install.sh` | `.\windows\install.ps1` (full) |
   | `windows/…` | `.\windows\install.ps1 -Quick` |

   Then reopen **LARP Lite**. From a terminal of the LARP Lite distro itself (not another distro), the equivalent is `bash linux/install.sh --quick` run from the repo folder (via `/mnt/c/...`).
4. **Check** before committing: `bash tools/check.sh` — syntax, ShellCheck, Python, PowerShell encoding, every rice, the gallery, and a test of the `rice` commands. The CI runs the same on every push.
5. **Commit and push**: `git add -A`, `git commit -m "…"`, `git push`. Others get your change with `update.ps1`.

Every install copies the repository into Ubuntu (`~/.local/share/wsl-desktop`), so what you test is always the version in your folder. Check the installed version with `cat ~/.config/wsl-desktop/installed`.

### Project layout

```
larp/
├── windows/
│   ├── install.ps1      install or update (entry point)
│   ├── update.ps1       git pull + install, keeps your setup
│   ├── launch.ps1       used by the icon: starts WSL, opens the desktop
│   └── uninstall.ps1    removes the Windows integration
├── linux/
│   ├── install.sh       base system: XFCE, xrdp, session, `rice` command
│   ├── lib.sh           shared helpers + default look
│   ├── base/            default look files (effects, menus, first session)
│   ├── rice             the `rice` command
│   ├── ricekit.py       rice.toml: checks, install, downloads, gallery
│   ├── rice-dev.sh      live mode (rice dev)
│   ├── components/      software a rice can require (eww, bspwm, polybar, rofi…)
│   ├── wsld-frame.py    the desktop window (title bar, move, resize, full screen)
│   └── xephyr-session.sh  starts the desktop inside that window (WSLg)
├── rices/
│   ├── _template/       template used by `rice new`
│   ├── base/            gallery entry of the default look
│   ├── hacker/          example: XFCE panel, theme, terminal (rice.toml + apply.sh)
│   └── command-center/  example: eww dashboard and bar
├── tools/check.sh       checks to run before committing (same as the CI)
├── tools/brand.py, make-*.py   the Jade & Tide identity: logo, icon, wallpapers, banner, showcase (docs/BRAND.md)
├── ROADMAP.md           what comes next
├── assets/              LARP logo, app icon, wallpapers
├── docs/                RICES.md (rice guide), BRAND.md (identity), decisions/ (why), HISTORY.md, images
├── tools/hyprland/      the probes behind "Hyprland in WSL" (decision 0008)
├── tools/full-proto/    the LARP Full prototype: Hyprland in a VMware VM (decision 0009)
├── .github/             CI checks, pull request and issue templates
└── VERSION
```

## How it works

```
LARP Lite icon ─► launch.ps1 ─► starts the WSL-Desktop instance and keeps it running
                                └► wsld-xephyr-session (Linux)
                                     ├► wsld-frame.py : the window, shown by WSLg (title bar, move, resize, full screen)
                                     │     └► Xephyr : an X server drawn inside that window
                                     └► ~/.xsession ─► XFCE (X11) + your rice
```

- **WSLg** (built into Windows 11) shows the window: smooth, no network or login involved.
- **Xephyr** gives XFCE a full X11 screen of its own inside the window; it follows the window size.
- **Clipboard**: text is synced between the desktop and WSLg, which syncs it with Windows.
- `~/.xsession` forces XFCE to use **X11** (otherwise it tries WSLg's Wayland display: black screen).

**Remote Desktop fallback** (`install.ps1 -Transport rdp`, or the Start menu entry *LARP Lite (Remote Desktop)*): the same session through xrdp on port **3390** (3389 stays free for Windows' own Remote Desktop), opened with `mstsc`; your Linux password is stored in the **Windows Credential Manager** to skip the login screen. Always sharp, a bit less smooth.

## Why it is built this way

LARP keeps a written record of every important choice — context, decision, alternatives, evidence — in **[docs/decisions/](../../docs/decisions/README.md)**:

| | |
|---|---|
| [0001](../../docs/decisions/0001-purpose-and-name.md) | Purpose and name (from *WSL Desktop* to *LARP*) |
| [0002](../../docs/decisions/0002-lite-engine-wsl-xephyr-x11.md) | LARP Lite: XFCE on X11 in a dedicated WSL instance, through WSLg + Xephyr |
| [0003](../../docs/decisions/0003-rice-format.md) · [0004](../../docs/decisions/0004-sharing-rices.md) | The rice format, and one GitHub repository per rice |
| [0005](../../docs/decisions/0005-clipboard.md) | Clipboard with Windows |
| [0006](../../docs/decisions/0006-eww-kit-and-lint.md) · [0007](../../docs/decisions/0007-working-with-ai.md) | Widgets kit + lint, and making rices with any AI |
| [0008](../../docs/decisions/0008-hyprland-on-wsl.md) | Why Hyprland cannot run properly in WSL (four probes) |
| [0009](../../docs/decisions/0009-larp-full-vm.md) | LARP Full: a VMware VM that feels like a Windows app (proposed) |
| [0010](../../docs/decisions/0010-visible-and-internal-names.md) · [0011](../../docs/decisions/0011-ubuntu-26-04.md) | Names kept for compatibility · Ubuntu 26.04 |
| [0012](../../docs/decisions/0012-visual-identity.md) | The "Jade & Tide" visual identity, drawn from code ([BRAND.md](../../docs/BRAND.md)) |

## Troubleshooting

| Problem | Fix |
|---|---|
| Which distro is the desktop? | `wsl -l -v` in PowerShell. A fresh install creates **WSL-Desktop**; an older install may reuse the distro it was first installed in (it is remembered). Replace `WSL-Desktop` below by that name. |
| `rice dev` / `rice shot`: "must run INSIDE the LARP Lite window" | They act on the desktop: run them in a terminal opened *in* the desktop (`Alt` + `Enter`), not in VS Code or Windows Terminal. |
| The window opens and closes right away | In PowerShell: `wsl -d WSL-Desktop -e bash -lc "cat /tmp/wsld-frame.log /tmp/wsld-xephyr-session.log"`. Re-running `install.ps1` (without `-Quick`) installs missing packages. |
| Desktop blurry on a 150 %/200 % screen | `install.ps1 -Sharp`, then `wsl --shutdown`. |
| Remote Desktop: "login failed for user …" or xrdp fails to start | Another WSL distro is already serving port 3390 (all distros share the network). Run `wsl -d <other-distro> -u root -e /usr/bin/systemctl disable --now xrdp` and `wsl --terminate <other-distro>` (its graphical session also holds the shared X display), then re-run `install.ps1` (it does this automatically for running distros). |
| Remote Desktop: "can't connect" | WSL was still starting: click the icon again. Otherwise, in Ubuntu: `sudo systemctl restart xrdp`. |
| Black screen, or the window closes right away | Check `cat ~/.xsession` (5 lines, the first starts with `unset`) and `tail -40 ~/.xsession-errors`. Re-running `install.ps1` repairs it. |
| Remote Desktop: xrdp login screen instead of the desktop | Saved login missing: run `cmdkey /generic:TERMSRV/localhost /user:<linux_user> /pass` in PowerShell. |
| Everything too small or too big | Re-run `install.ps1` after changing Windows scaling, or edit `~/.config/wsl-desktop/display.conf` (`SCALE=1` or `2`) then re-apply your rice. |
| A rice did not apply / looks broken | Check `rice log`, then `rice reset` and apply it again. |
| Want to remove everything | Run `uninstall.ps1`, then `wsl --unregister WSL-Desktop` (deletes the dedicated instance only). |
| `Unknown key … in .wslconfig` warning | Comes from your own `%USERPROFILE%\.wslconfig`; harmless. |

## Uninstall

```powershell
.\windows\uninstall.ps1
```

Removes the icon, launcher and saved login. The Linux instance is not touched. To also delete the dedicated Linux instance **and all its data** (cannot be undone): `wsl --unregister WSL-Desktop`. Your other distros are not affected.

## License

MIT — see [LICENSE](../../LICENSE).

Built on: XFCE, xrdp, Plank, picom, [WhiteSur GTK Theme](https://github.com/vinceliuice/WhiteSur-gtk-theme), [Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme), [Tokyonight GTK Theme](https://github.com/Fausto-Korpsvart/Tokyonight-GTK-Theme), [Nerd Fonts](https://www.nerdfonts.com/), [starship](https://starship.rs/), [fastfetch](https://github.com/fastfetch-cli/fastfetch).
