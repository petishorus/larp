<p align="center">
  <img src="docs/banner.jpg" alt="LARP — Linux Aesthetic Rice Playground" width="100%">
</p>

<p align="center">
  <img alt="Windows 11" src="https://img.shields.io/badge/Windows-11-0078D4?logo=windows&logoColor=white">
  <img alt="WSL 3.0.5+" src="https://img.shields.io/badge/WSL-3.0.5%2B-4E9A06?logo=linux&logoColor=white">
  <img alt="Arch Linux" src="https://img.shields.io/badge/Arch%20Linux-pinned-1793D1?logo=archlinux&logoColor=white">
  <img alt="Hyprland 0.57" src="https://img.shields.io/badge/Hyprland-0.57-58E1FF?logo=wayland&logoColor=white">
  <img alt="License MIT" src="https://img.shields.io/badge/License-MIT-D7B46A">
</p>

<h3 align="center">A real Linux desktop, one click away from Windows, made to be <i>riced</i>.</h3>

<p align="center">
  Arch Linux and Hyprland, drawn by your GPU, in a Windows window.<br>
  Ready to use on first start. Change its whole look by talking to an AI.<br>
  <sub>No dual boot · no virtual machine · your other WSL distros untouched</sub>
</p>

<p align="center">
  <a href="#quick-start"><b>Install</b></a> ·
  <a href="#what-you-get">What you get</a> ·
  <a href="#make-your-own-rice">Make a rice</a> ·
  <a href="#why-larp">Why LARP</a> ·
  <a href="#faq">FAQ</a> ·
  <a href="README.fr.md">🇫🇷 En français</a>
</p>

<p align="center">
  <img src="docs/screenshots/desktop.jpg" alt="The LARP desktop, look Jade &amp; Tide: Ghostty with the LARP banner and a rice.toml in the Text Editor" width="100%">
</p>

> **In one sentence:** double-click `LARP-Setup.exe`, wait about ten minutes, and a finished
> Linux desktop opens from a **LARP** icon on your Windows Desktop. A *rice* is a whole look (bar,
> menus, colors, fonts, terminal, wallpaper, animations) in one folder; LARP lets you make one
> with any AI and share it with one command.

## What you get

- 🖥️ **A real desktop, on your GPU.** Arch Linux with the Hyprland compositor, rendered on your
  graphics card through WSL and shown by `LARP.exe`. Resize it, go full screen (F11), copy and
  paste with Windows, hear its sound. On a laptop with two GPUs, the desktop stays on the
  integrated one and a right-click on an app launches it on the dedicated one.
- ⚡ **It feels native, and it is measured.** About 33 ms from key to screen in the terminal,
  a 3D window at 117 images/s with almost no stutter ([measures](docs/wsl-gpu/smoothness.md)).
  Hyprland does not run on the GPU under WSL out of the box: LARP built that path
  ([decision 0014](docs/decisions/0014-hyprland-gpu-in-wsl.md)).
- 🌊 **Finished on first start.** The base look **"Jade & Tide"** borrows Ubuntu's ergonomics: a
  dock that is also the taskbar, Activities, an apps grid, quick settings, a Settings app, title
  bars, Ubuntu's shortcuts, a dressed terminal (Ghostty), Firefox and themed GTK and Qt apps. You
  can work in it every day, and rice it when you feel like it. In English or in French: one
  setting (Settings › Region & Language), chosen for you by the installer.
- 🤖 **Ricing for everyone, with any AI.** No need to learn Hyprland, Lua or CSS. Open
  **Make a rice** from the dock, choose your AI (Claude, ChatGPT, Gemini, Le Chat, an agent, a
  local model; free plans included) and describe your idea. The app guides you step by step,
  LARP checks every change and shows it at once.
- 🧘 **A rolling distro, as calm as an LTS.** Every package is pinned to one day of the Arch Linux
  Archive. An update is *backup, update, check*, and `larp restore` puts the last good state back.
  Nothing moves until LARP has tested it ([maintenance](docs/MAINTENANCE.md)).
- 🛟 **Safe to play with.** LARP lives in WSL instances it creates and owns, and never touches
  your other distros. `rice reset` always brings the base look back.
- 🔓 **Open, in plain text.** MIT, scripts and text files only: a rice is a folder you can read,
  version, diff and share.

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

**You need:** Windows 11, 64-bit (Windows 10 21H2 or later is accepted, but much less tested), with
virtualization on (it is on most PCs; WSL tells you if not) · **WSL 3.0.5** or later (the installer
offers to install or update it) · a GPU with a recent Windows driver · about **10 minutes** and
**16 GB** free (LARP takes about 10 GB, each backup about 3 GB), on the Windows disk or another
one: the installer asks which when you have several.

1. **Download [`LARP-Setup.exe`](https://github.com/petishorus/larp/releases/latest/download/LARP-Setup.exe)**
   (one file, LARP is inside; all versions: [releases](https://github.com/petishorus/larp/releases)).
2. **Double-click `LARP-Setup.exe`.** Windows shows "Windows protected your PC" the first time
   (the installer is not signed yet; GitHub builds it from this repository, with
   [release.yml](.github/workflows/release.yml)): **More info › Run anyway**. The installer's window (in
   English or French: **EN / FR** at the top right) checks your PC, lets you pick the disk and your
   Linux name, then shows each step with its time and the log; it says in plain words what to do
   if something is missing (a restart, virtualization, WSL).
   (From a clone or the **Source code (zip)**: double-click **`Install LARP.cmd`** at the top of
   the folder, it opens the same window. Take 2.0 or later: 1.x is the old LARP Lite.)
3. **Open LARP** from the new **LARP** icon on your Desktop or in the Start menu. A few seconds,
   and you are on the desktop. **Ctrl+Alt+Tab** takes you back to Windows.

<details>
<summary><b>What the installer does</b>, and its options</summary>

1. checks Windows and WSL (and offers to install or update WSL; Windows may need a restart, then
   run the installer again);
2. copies LARP to `%LOCALAPPDATA%\LARP\app`, so you can delete the folder you started from;
3. creates the WSL instance **`LARP-Arch`**: Arch Linux pinned to one day, Hyprland, the
   "Jade & Tide" desktop and the Ricing extension;
4. puts a **LARP** shortcut with its logo on your Desktop and in the Start menu;
5. adds the `larp` command, and LARP to Windows' installed apps.

It is safe to run again: an existing LARP is backed up (about 3 GB, *Backup before the update*
in Options, on by default), then updated, then checked.

Everything goes to `%LOCALAPPDATA%\LARP\install.log`; **Make a report** in the window (or
`larp report`) puts `LARP-report.txt` on your Desktop to send to whoever helps you.

Without the window, from PowerShell in a clone: `powershell -ExecutionPolicy Bypass -File
box\windows\install.ps1 [options]` (or `Install LARP.cmd` with options)

| Option | What it does |
|---|---|
| `-Distro <name>` | another name for the instance (default `LARP-Arch`) |
| `-User <name>` | the Linux user (default: your Windows name) |
| `-Extensions ""` | the Box alone, without Ricing (new instance only) |
| `-ArchiveDate YYYY/MM/DD` | another day of the Arch Linux Archive |
| `-Location D:\LARP` | where the new instance and its backups go (default: asked when you have several disks) |
| `-Language fr` or `en` | LARP's language (default: the installer's, which follows Windows) |
| `-NoBackup` | an update without the backup before it |
| `-Yes` | no questions |
| `-Dev` | run everything from this folder (to develop LARP) |

</details>

**Update:** download the new `LARP-Setup.exe` (or `git pull` and `Install LARP.cmd`) and run it:
it sees your LARP and updates it, a backup first.
**Uninstall:** `larp uninstall`, or Windows' *Installed apps*. Your backups are kept.

## First steps

The mouse does everything: the **dock** on the left (your apps and open windows, the apps grid at
the bottom), the **LARP button** at the top left, the clock with your notifications in the middle,
**quick settings** at the top right. Click in the LARP window first, so the keys go to LARP and
not to Windows:

| Keys | What it does |
|---|---|
| **Super** | Activities: windows, desktops, search |
| **Super+A** · **Super+S** · **Super+Escape** | all the apps · quick settings · the LARP menu |
| **Super+Enter** or **Ctrl+Alt+T** | a terminal |
| **Super+E** | files |
| **Super+R** or **Alt+F2** | the launcher |
| **Super+Q** or **Alt+F4** | close the window |
| **Super+←/→/↑/↓** | half screen left / right, maximize, restore |
| **Super+T** | free or tiled windows |
| **Alt+Tab** | switch windows |
| **Super+1…4**, **Super+Page Up/Down** | change desktop (with **Shift**: take the window along) |
| **Super+D** · **Super+C** · **Super+M** | show the desktop · clipboard history · notifications and calendar |
| **Print** | screenshot of a region (**Shift**: the screen, **Alt**: the window) |
| **F11** · **Ctrl+Alt+Tab** | LARP full screen · back to Windows |

The whole list is in the LARP menu › **Shortcuts**. LARP types with
the keyboard layout Windows uses (AZERTY, QWERTY, QWERTZ…); Settings › Keyboard can fix another one.

## Make your own rice

<p align="center">
  <img src="docs/screenshots/make-a-rice.jpg" alt="The Make a rice app: a rice named Autumn evening, its wallpaper, and the next step with an AI" width="80%">
</p>

**Without a command:** click **Make a rice** in the dock (the rice bowl with a brush; also in the
apps grid and the LARP menu). Make a new rice in four steps (a name, where it starts from: a copy
of "Jade & Tide", the template or one of your rices, your idea, your AI), then follow the **next
step** card on its page: *What do you use?*, then that AI's steps, with buttons instead of
commands. You say what you see, the AI changes the files, and LARP shows each change at once. The
app also keeps a live preview, undoes the AI's last change, saves versions you can go back to,
takes your pictures and fonts (from your Windows Pictures, a copied image or a link, credited in
two clicks) and exports the rice to share it. Every AI works; only the amount of copying changes:

| What you have | How | What you do by hand |
|---|---|---|
| **Claude Desktop** | *Connect* in the app (or `rice connect`) once, then talk to Claude | nothing: Claude reads, writes and checks your rice, looks at the desktop itself, and each change shows live |
| **An agent**: Claude Code, Copilot in VS Code, Cursor, Codex… | `rice edit my-rice`, then ask the agent | nothing |
| **An app that speaks MCP**: LM Studio, Jan… (a local model) | `rice connect --print`, paste the entry in the app | nothing |
| **Any chat in a browser**: claude.ai, ChatGPT, Gemini, Le Chat, DeepSeek… (free plans too) | *Start* in the app (or `rice chat my-rice "your idea"` in a terminal) | copy each answer: LARP writes the files, checks them and puts in the clipboard what the chat needs next; the app's **YOUR TURN** box says what to do |

The full guide, with tips for free accounts: **[docs/AI-RICING.md](docs/AI-RICING.md)**
(en français : [docs/AI-RICING.fr.md](docs/AI-RICING.fr.md)).

**By hand**, in a terminal of LARP (Super+Enter):

```bash
rice new my-rice --like base   # your own rice, starting from "Jade & Tide"
rice dev my-rice               # apply it and leave it running: every saved file shows at once
rice check my-rice             # check it before sharing
rice export my-rice ~/my-rice  # a folder of its own, ready to push to GitHub
rice install friend/their-rice # install a rice someone shared on GitHub
rice reset                     # back to "Jade & Tide", whatever happened
```

`rice` alone lists every command (`list`, `apply`, `info`, `shot`, `ai`…). The rice format:
[docs/RICES.md](docs/RICES.md) and the template [rices/_template-full/](rices/_template-full/).
Every tool you can rice with, installed or one line away: [docs/TOOLS.md](docs/TOOLS.md). Share
rices you made yourself, and credit every image and font you did not make (`[[credits]]`, never a
guessed license).

**Official rices:**

<!-- gallery:start (generated by: python3 extensions/ricing/ricekit.py gallery) -->
_None yet: the base look "Jade & Tide" is built in._
<!-- gallery:end -->

## Manage LARP

`larp` is the Windows command that looks after LARP (open a new terminal after installing):

```powershell
larp list            # LARP's WSL instances and their backups
larp check           # is LARP healthy?
larp backup          # a backup by hand (a .tar.gz of about 3 GB and its checksum)
larp update          # back up, apply the installed LARP, check that the desktop starts (-NoBackup: no backup)
larp restore         # put the last good backup back if something went wrong
larp move -To D:\LARP # move LARP and its backups to another disk (close the LARP window first)
larp report          # LARP-report.txt on your Desktop, to send to whoever helps you
larp ext list        # the extensions; larp ext install|remove ricing
larp uninstall       # remove LARP from Windows (backups are kept)
```

LARP works only in the instances it created (`larp list` shows them), backs up before every
update and keeps the last good backup as a way back.

## Why LARP?

The most beautiful and most efficient desktops are made on Linux, and shared by the thousand. On
a Windows PC, getting one has always meant a trade-off: reboot into another system, look after a
whole virtual machine, or stay in a bare WSL terminal. **LARP removes the trade-off.**

| On a Windows PC | Dual boot | Virtual machine | WSL alone | Containers | **LARP** |
|---|:-:|:-:|:-:|:-:|:-:|
| Linux and Windows at the same time | ✗ reboot | ✓ | ✓ | ✓ | ✓ |
| A complete Linux desktop | ✓ | ✓ | ✗ single apps | ✗ made for services | ✓ |
| Set up | disk and boot loader | an OS to install | then all by hand | display and GPU to wire | **one double-click** |
| Drawn on your GPU | ✓ | virtual GPU | ✓ | NVIDIA (CUDA) only | ✓ |
| Ready-made look, re-done with any AI | ✗ | ✗ | ✗ | ✗ | ✓ |
| A way back after a bad update | by hand | snapshots | by hand | rebuild the image | ✓ automatic backup |
| A wall between Linux and Windows | ✓ | ✓ | ✗ | partial | ✗ like WSL ([limits](#known-limits)) |

Why WSL rather than containers, Hyprland rather than GNOME, Arch before Ubuntu:
[docs/WHY.md](docs/WHY.md). Who LARP is for and how it compares with other tools:
[docs/VISION.md](docs/VISION.md).

## FAQ

<details>
<summary><b>Can it break Windows or my other WSL distros?</b></summary>

LARP only works in the WSL instances it created and lists in `%LOCALAPPDATA%\LARP\box.json`;
your own distros (such as `Ubuntu`) are never touched. Windows itself is not changed beyond WSL,
the LARP shortcut, the `larp` command and an entry in *Installed apps*.
</details>

<details>
<summary><b>Do I need to know Linux?</b></summary>

No. The desktop works with the mouse like any other, and a rice can be made by describing it to
an AI. Knowing a terminal helps for the `rice` and `larp` commands, which are listed above.
</details>

<details>
<summary><b>Can LARP speak French?</b></summary>

Yes. LARP Setup has **EN / FR** buttons at the top right: a new LARP gets that language, and an
update can switch an installed LARP to it (*LARP in English* in Options). Inside LARP, Settings ›
Region & Language switches the desktop (Settings, quick settings, the dock's menus, search,
Activities, the LARP menu, notifications) and *Make a rice* follows it.
</details>

<details>
<summary><b>Does it work with a free AI account?</b></summary>

Yes in a browser chat (claude.ai, ChatGPT, Gemini, Le Chat…), from *Make a rice* or with
`rice chat`: you copy the answers, LARP does the rest. Claude Desktop on a free plan should work
too, but nobody has tried it yet. Details: [docs/AI-RICING.md](docs/AI-RICING.md).
</details>

<details>
<summary><b>An update or a rice went wrong. How do I go back?</b></summary>

`rice reset` brings the base look back. `larp restore` puts the last good backup of the whole
instance back (it asks first, and saves the current state before).
</details>

<details>
<summary><b>Can LARP live on another disk?</b></summary>

Yes. With several disks, the installer asks which one to use (or pass `-Location D:\LARP`). The
instance, its backups and WSL's swap file then go there, so about 1 GB free on C: is enough. An
installed LARP moves without reinstalling: close the LARP window, then in a terminal
`larp move -To D:\LARP` (the instance goes to `D:\LARP\LARP-Arch`, its backups to
`D:\LARP\backups`). The disk must be a local NTFS disk that stays plugged in.
</details>

<details>
<summary><b>LARP does not start, or something is wrong. What do I send?</b></summary>

In a terminal: `larp check` says what is wrong in plain words, and `larp report` writes
`LARP-report.txt` on your Desktop (Windows, GPU, WSL, LARP's logs; it only reads). It holds your
Windows user name, PC name and folder paths: read it before you attach it to a public issue. If the
installer failed, its window has *Make a report* and *Copy the log*.
</details>

<details>
<summary><b>Where are my Windows files?</b></summary>

Under `/mnt/c` in LARP, as in any WSL distro. LARP's own files are in `\\wsl$\LARP-Arch` from
Windows' File Explorer.
</details>

## Known limits

LARP is young. What we know, plainly:

- **Tested on a few PCs so far:** the owner's (AMD Radeon 890M + NVIDIA RTX 5060, Windows 11)
  and a few testers', one on Windows 10 and one with an older AMD APU among them. Intel GPUs
  should work as WSL supports them, but are not tried: please tell us how it goes.
- **Not a security boundary.** All WSL instances share one Linux kernel and can reach your
  Windows files with your rights; the Linux user has `sudo` without a password. Do not run code
  you do not trust in LARP ([VISION.md §5](docs/VISION.md#5-what-larp-is-not)).
- **Some desktop pieces are slower under WSL:** the window pictures of Activities take 1–3 s to
  appear; the night light has no visible effect.
- **Keyboard:** to switch layout, use the Windows taskbar or LARP's Settings › Keyboard: in the LARP
  window, Win+Space and Alt+Shift go to Linux. A key the Windows side catches first (Super alone,
  some Alt combinations) may not reach LARP; the full hand test (touchpad gestures, sleep and resume) is
  still in progress.
- **Only Arch for now.** Ubuntu and Debian as other distros of the Box are set aside.

Found a bug, have an idea, or made a rice you love? [Open an issue](https://github.com/petishorus/larp/issues/new/choose).
A security problem: [SECURITY.md](SECURITY.md).

## How it is built

- **The Box** is the stable base on WSL: the Linux instances it creates and owns (Arch today), the
  `LARP.exe` window, the GPU path, the base desktop "Jade & Tide", backups and the way back
  ([decision 0017](docs/decisions/0017-box-and-extensions.md)).
- **Extensions** add to an instance and can be taken away cleanly. **Ricing** is the first one,
  installed by default: the `rice` command, the rice format, the MCP server for AI assistants and
  *Make a rice*. Without it, LARP is the same desktop with nothing to rice.

More: where it stands and what comes next in [ROADMAP.md](ROADMAP.md) and
[CHANGELOG.md](CHANGELOG.md) · why it is built this way in [docs/decisions/](docs/decisions/README.md)
and [docs/HISTORY.md](docs/HISTORY.md) · develop and test with [docs/DEVELOPING.md](docs/DEVELOPING.md)
and [CONTRIBUTING.md](CONTRIBUTING.md) · LARP Lite (XFCE in WSL) and the old VMware version are
kept for the record in [legacy/](legacy/).

## License

MIT, see [LICENSE](LICENSE). LARP's own pictures (logo, wallpapers, banner) are original, drawn by the
scripts in [tools/](tools/), and under the same license. Arch Linux, Hyprland, Ghostty, Firefox and the
other programs, icons and fonts are not in this repository: they are downloaded from their own
projects when you install, and keep their own licenses. What a look uses is listed in the credits
of its `rice.toml`.

LARP is an independent project, not affiliated with Microsoft, Arch Linux, Hyprland or the AI
services named here.
