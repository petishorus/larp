<p align="center">
  <img src="docs/banner.jpg" alt="LARP — Linux Aesthetic Rice Playground" width="100%">
</p>

<p align="center">
  <img alt="Windows 11" src="https://img.shields.io/badge/Windows-11-0078D4?logo=windows&logoColor=white">
  <img alt="WSL 2.4+" src="https://img.shields.io/badge/WSL-2.4%2B-4E9A06?logo=linux&logoColor=white">
  <img alt="Arch Linux" src="https://img.shields.io/badge/Arch%20Linux-pinned-1793D1?logo=archlinux&logoColor=white">
  <img alt="Hyprland 0.57" src="https://img.shields.io/badge/Hyprland-0.57-58E1FF?logo=wayland&logoColor=white">
  <img alt="License MIT" src="https://img.shields.io/badge/License-MIT-D7B46A">
</p>

<p align="center">
  <b>A real Linux desktop, one click away from Windows, made to be <i>riced</i>.</b><br>
  Arch Linux and Hyprland on your GPU, in a Windows window. Change the whole look with any AI.<br>
  <sub>No dual boot · no virtual machine · your other WSL distros untouched</sub>
</p>

<p align="center">
  <a href="#why-larp">Why LARP</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#make-your-own-rice">Make a rice</a> ·
  <a href="#manage-larp">Manage LARP</a> ·
  <a href="#known-limits">Known limits</a> ·
  <a href="README.fr.md">🇫🇷 En français</a>
</p>

<p align="center">
  <img src="docs/screenshots/desktop.jpg" alt="The LARP desktop, look Jade &amp; Tide: Ghostty with the LARP banner and a rice.toml in the Text Editor" width="100%">
</p>

## What is LARP?

**LARP — Linux Aesthetic Rice Playground** opens a full Linux desktop in its own Windows window,
in a few seconds, with nothing to install but WSL.

- 🖥️ **A real desktop, on your GPU.** Arch Linux with the Hyprland compositor, rendered on your
  graphics card through WSL and shown by `LARP.exe`: resize it, go full screen (F11), copy and
  paste with Windows, hear its sound.
- 🌊 **Finished on first start.** The base look **"Jade & Tide"** borrows Ubuntu's ergonomics: a
  dock that is also the taskbar, Activities, an apps grid, quick settings, Ubuntu's shortcuts,
  title bars, a dressed terminal (Ghostty), Firefox, GTK and Qt apps.
- 🎨 **Made to be riced.** A *rice* is a whole look (bar, menus, colors, fonts, terminal,
  wallpaper, animations) in one folder. Apply one, edit it live, share it with one command.
- 🤖 **With any AI.** Pick **Make a rice** in the LARP menu, choose your AI (Claude, ChatGPT,
  Gemini, Le Chat, an agent, a local model) and describe your idea. Free accounts work too.
- 🛟 **Safe to play with.** LARP lives in WSL instances it creates and owns. It backs them up
  before every update, puts the last good one back if needed, and never touches your other
  distros.

## Why LARP?

The most beautiful and most efficient desktops are made on Linux: people call them *rices*, and
share them by the thousand. But on a Windows PC, getting one has always meant a trade-off: reboot
into another system, look after a whole virtual machine, or stay in a bare WSL terminal. **LARP
removes the trade-off.** Linux sits next to Windows, in a window, as finished as a real desktop,
and changing its look is a conversation with an AI.

| On a Windows PC | Dual boot | Virtual machine | WSL alone | Containers | **LARP** |
|---|:-:|:-:|:-:|:-:|:-:|
| Linux and Windows at the same time | ✗ reboot | ✓ | ✓ | ✓ | ✓ |
| A complete Linux desktop | ✓ | ✓ | ✗ single apps | ✗ made for services | ✓ |
| Set up | disk and boot loader | an OS to install | then all by hand | display and GPU to wire | **one double-click** |
| Drawn on your GPU | ✓ | virtual GPU | ✓ | NVIDIA (CUDA) only | ✓ AMD, NVIDIA, Intel |
| Ready-made look, re-done with any AI | ✗ | ✗ | ✗ | ✗ | ✓ |
| A way back after a bad update | by hand | snapshots | by hand | rebuild the image | ✓ automatic backup |
| A wall between Linux and Windows | ✓ | ✓ | ✗ | partial | ✗ (see [limits](#known-limits)) |

What makes it worth it:

- ⚡ **It feels native, and it is measured.** About 33 ms from key to screen in the terminal
  (15 ms in foot), a 3D window at 117 images/s with almost no stutter
  ([measures](docs/wsl-gpu/smoothness.md)). Hyprland does not run on the GPU under WSL out of the box:
  LARP built that path ([decision 0014](docs/decisions/0014-hyprland-gpu-in-wsl.md)).
- 🧘 **A rolling distro, as calm as an LTS.** Every package is pinned to one day of the Arch Linux
  Archive. An update is *backup, update, check*, and `larp restore` puts the last good state
  back. Nothing moves until LARP has tested it.
- 🎁 **Useful from the first minute.** Not a demo: a dock, Activities, Ubuntu's shortcuts, themed
  apps, clipboard and sound shared with Windows. You can work in it every day, and rice it when
  you feel like it.
- 🤖 **Ricing for everyone.** No need to learn Hyprland, Lua or CSS: describe the look you want to
  Claude, ChatGPT, Gemini or a local model, even with a free account. LARP checks every change and
  shows it at once; `rice reset` always brings the base look back.
- 🔓 **Open, in plain text.** MIT, scripts and text files only: a rice is a folder you can read,
  version, diff and share with one command.

Why WSL rather than containers, Hyprland rather than GNOME, Arch before Ubuntu:
[docs/WHY.md](docs/WHY.md). Who LARP is for and how it compares with other tools:
[docs/VISION.md](docs/VISION.md).

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/activities.jpg" alt="Activities: the open windows and the four desktops"><br><sub><b>Activities</b> (Super): your windows and desktops, a search box</sub></td>
    <td width="50%"><img src="docs/screenshots/apps.jpg" alt="The apps grid"><br><sub><b>Apps</b> (Super+A): everyday apps, already themed</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/quick-settings.jpg" alt="Quick settings panel"><br><sub><b>Quick settings</b> (Super+S): sound, do not disturb, screenshot, clipboard…</sub></td>
    <td width="50%"><img src="docs/screenshots/larp-menu.jpg" alt="The LARP menu"><br><sub><b>The LARP menu</b> (Super+Escape): everything in one place, <i>Make a rice</i> included</sub></td>
  </tr>
</table>

## Quick start

### What you need

- **Windows 11** (Windows 10 21H2 or later may work, but is not tested), 64-bit, with
  virtualization turned on (it is on most PCs; WSL tells you if not).
- **WSL 2.4 or later.** No WSL yet? The installer offers to install or update it.
- A **GPU with a recent Windows driver** (AMD, NVIDIA or Intel: WSL uses it as it is).
- About **10 minutes** and **a few GB** of disk and download the first time.

### Install

> **The repository is private for now.** You need an invitation from the owner: accept it from
> the e-mail GitHub sent you, or at <https://github.com/petishorus/larp/invitations>.

1. **Get the LARP folder**, either way:
   - **ZIP (simplest):** signed in to GitHub, open the
     [latest release](https://github.com/petishorus/larp/releases/latest) and download
     **Source code (zip)** (or, for the very latest state, **Code › Download ZIP** on the
     repository page), then right-click the ZIP › **Extract All…**
   - **Git:** `git clone https://github.com/petishorus/larp.git` (Git for Windows asks you to sign
     in to GitHub the first time; or use GitHub Desktop).

   Take LARP 2.0 or later: the 1.x releases are the old LARP Lite.
2. **Double-click `Install LARP.cmd`** at the top of the folder. If Windows SmartScreen warns
   you, click **More info › Run anyway**. The installer:
   1. checks Windows and WSL (and offers to install or update WSL; Windows may need a restart,
      then run the installer again);
   2. copies LARP to `%LOCALAPPDATA%\LARP\app`, so you can delete the folder you started from;
   3. creates the WSL instance **`LARP-Arch`**: Arch Linux, packages pinned to one day, Hyprland,
      the "Jade & Tide" desktop and the Ricing extension;
   4. puts a **LARP** shortcut with its logo on your Desktop and in the Start menu;
   5. adds the `larp` command, and LARP to Windows' installed apps.
3. **Open LARP** from its Desktop icon. The first start takes a few seconds; then you are on the
   desktop.

**Update** later: get the new LARP folder (download the ZIP again, or `git pull`), then run
`Install LARP.cmd` again. Your instance is backed up first, then updated, then checked.
**Uninstall:** `larp uninstall` in a terminal, or Windows' *Installed apps*. Your backups are kept.

<details>
<summary>Installer options (for the curious)</summary>

Run it from PowerShell with options:
`powershell -ExecutionPolicy Bypass -File box\windows\install.ps1 [options]`

| Option | What it does |
|---|---|
| `-Distro <name>` | another name for the instance (default `LARP-Arch`) |
| `-User <name>` | the Linux user (default: your Windows name) |
| `-Extensions ""` | the Box alone, without Ricing (new instance only) |
| `-ArchiveDate YYYY/MM/DD` | another day of the Arch Linux Archive |
| `-Yes` | no questions |
| `-Dev` | run everything from this folder (to develop LARP) |

</details>

## First steps on the desktop

The mouse does everything: the **dock** on the left (your apps and open windows, the apps grid at
the bottom), the **LARP button** at the top left, **quick settings** at the top right. Windows have
title bars with minimize, maximize and close. The keyboard goes faster:

| Keys | What it does |
|---|---|
| **Super** | Activities: windows, desktops, search |
| **Super+A** | all the apps |
| **Super+S** | quick settings |
| **Super+Escape** | the LARP menu |
| **Super+Enter** or **Ctrl+Alt+T** | a terminal |
| **Super+E** | files |
| **Super+R** or **Alt+F2** | the launcher |
| **Super+Q** or **Alt+F4** | close the window |
| **Super+←/→/↑/↓** | half screen left / right, maximize, restore |
| **Super+T** | free or tiled windows |
| **Alt+Tab** | switch windows |
| **Super+1…4**, **Super+Page Up/Down** | change desktop (with **Shift**: take the window along) |
| **Super+D** | show the desktop |
| **Super+C** | clipboard history |
| **Print** | screenshot of a region (**Shift**: the screen, **Alt**: the window) |
| **F11** | LARP full screen |

The whole list is in the LARP menu › **Shortcuts**. Click in the LARP window first, so the keys go
to LARP and not to Windows.

## Make your own rice

<p align="center">
  <img src="docs/screenshots/make-a-rice.jpg" alt="The Make a rice dialog" width="80%">
</p>

**Without a command:** LARP menu (Super+Escape) › **Make a rice** (also in the apps grid and in
*Change the look*). Pick one of your rices or start a new one from "Jade & Tide", pick your AI, say
your idea. LARP opens the chat's page, a `rice chat` window, or puts the first sentence for Claude
Desktop in your clipboard. Then you say what you see; the AI changes the files; LARP shows each
change at once.

Every AI works, it is only a matter of how much copying you do:

| What you have | How | What you do by hand |
|---|---|---|
| **Claude Desktop** (Pro, Max; a free account may work too) | `rice connect` once, then talk to Claude | nothing: Claude reads, writes and checks your rice, and looks at the desktop itself |
| **An agent**: Claude Code, Copilot in VS Code, Cursor, Codex… | `rice edit my-rice`, then ask the agent | nothing |
| **An app that speaks MCP**: LM Studio, Jan… (a local model) | `rice connect --print`, paste the entry in the app | nothing |
| **Any chat in a browser**: claude.ai (free), ChatGPT, Gemini, Le Chat, DeepSeek… | `rice chat my-rice "your idea"` | copy each answer: `rice chat` writes the files, checks them and puts in the clipboard what the chat needs next |

The full guide, with tips for free accounts: **[docs/AI-RICING.md](docs/AI-RICING.md)**
(en français : **[docs/AI-RICING.fr.md](docs/AI-RICING.fr.md)**).

**By hand**, in a terminal of LARP (Super+Enter):

```bash
rice new my-rice --like base   # your own rice, starting from "Jade & Tide"
rice apply my-rice             # install what it needs and show it
rice dev my-rice               # leave it running: every saved file shows at once
rice check my-rice             # check it before sharing
rice reset                     # back to "Jade & Tide", whatever happened
```

| Command | What it does |
|---|---|
| `rice list`, `rice current`, `rice info <rice>` | the rices you have, the active one, details |
| `rice install <owner/repo>` | install a rice someone shared on GitHub |
| `rice shot my-rice` | its preview picture |
| `rice export my-rice <folder>` | a folder of its own, ready to push to GitHub and share |
| `rice ai` | which AI can help you, and how to start with yours |

The rice format: [docs/RICES.md](docs/RICES.md) and the template
[rices/_template-full/](rices/_template-full/). Every tool you can rice with, installed or one
line away: [docs/TOOLS.md](docs/TOOLS.md). Share rices you made yourself, and credit every image
and font you did not make (`[[credits]]`, never a guessed license).

**Official rices:**

<!-- gallery:start (generated by: python3 extensions/ricing/ricekit.py gallery) -->
_None yet: the base look "Jade & Tide" is built in._
<!-- gallery:end -->

## Manage LARP

`larp` is the Windows command that looks after LARP (open a new terminal after installing):

```powershell
larp list            # LARP's WSL instances and their backups
larp check           # is LARP healthy?
larp backup          # a backup by hand (a .tar and its checksum)
larp update          # back up, apply the installed LARP, check that the desktop starts
larp restore         # put the last good backup back if something went wrong
larp ext list        # the extensions; larp ext install|remove ricing
larp uninstall       # remove LARP from Windows (backups are kept)
```

**What LARP promises:** it works only in the instances it created (`larp list` shows them; your
own distros such as `Ubuntu` are never touched), it backs up before every update and keeps the
last good backup as a way back, and its packages are pinned to one day of the Arch Linux Archive,
so nothing moves until LARP has tested the move.

## How it is built

- **The Box** is the stable base on WSL: the Linux instances it creates and owns (Arch today), the
  `LARP.exe` window, the GPU path, the base desktop "Jade & Tide", backups and the way back
  ([decision 0017](docs/decisions/0017-box-and-extensions.md)).
- **Extensions** add to an instance and can be taken away cleanly. **Ricing** is the first one,
  installed by default: the `rice` command, the rice format, the official rices, the MCP server
  for AI assistants and *Make a rice*. Without it, LARP is the same desktop with nothing to rice.
- Why WSL rather than containers, Hyprland rather than GNOME, Arch before Ubuntu:
  [docs/WHY.md](docs/WHY.md).

## Known limits

LARP is young. What we know, plainly:

- **Tested on one PC so far** (AMD Radeon 890M + NVIDIA RTX 5060, Windows 11). Other GPUs and
  machines: please tell us how it goes.
- **Not a security boundary.** All WSL instances share one Linux kernel and can reach your
  Windows files with your rights; the Linux user has `sudo` without a password. Do not run code
  you do not trust in LARP ([VISION.md §5](docs/VISION.md#5-what-larp-is-not)).
- **Some desktop pieces are slower under WSL:** the window pictures of Activities take 1–3 s to
  appear; the night light has no visible effect.
- **Keyboard and mouse:** most of it works like a native desktop, but the full hand test (AltGr,
  dead keys, touchpad gestures, sleep and resume) is still in progress; a key the Windows side
  catches first (Super alone, some Alt combinations) may not reach LARP.
- **Only Arch for now.** Ubuntu and Debian as other distros of the Box are set aside.
- **Making a rice with a free Claude account in Claude Desktop** (rather than in the browser) is
  not confirmed yet: if it works for you, say so.

Found a bug, or a rice you love? Open an issue.

## Project

- What LARP is for, who it serves, how it compares with other tools: [docs/VISION.md](docs/VISION.md)
- Where it stands and what comes next: [ROADMAP.md](ROADMAP.md) · changes: [CHANGELOG.md](CHANGELOG.md)
- Why it is built this way: [docs/decisions/](docs/decisions/README.md) · the story: [docs/HISTORY.md](docs/HISTORY.md)
- Develop and test: [docs/DEVELOPING.md](docs/DEVELOPING.md) · contributing: [CONTRIBUTING.md](CONTRIBUTING.md)
- Set aside, kept for the record in [legacy/](legacy/): LARP Lite (XFCE in WSL) and LARP Full on a
  VMware virtual machine.

## License

MIT — see [LICENSE](LICENSE). Third-party images, fonts and tools keep their own licenses, listed
in each rice's credits.
