<p align="center">
  <img src="docs/banner.webp" alt="LARP — Linux Aesthetic Rice Playground" width="100%">
</p>

<p align="center">
  <a href="https://github.com/petishorus/larp/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/petishorus/larp?label=release&labelColor=121D47&color=3E9190"></a>
  <a href="https://github.com/petishorus/larp/actions/workflows/checks.yml"><img alt="Automatic checks" src="https://img.shields.io/github/actions/workflow/status/petishorus/larp/checks.yml?branch=main&label=checks&labelColor=121D47"></a>
  <img alt="Windows 11" src="https://img.shields.io/badge/Windows-11-3479D0?labelColor=121D47">
  <img alt="Arch Linux" src="https://img.shields.io/badge/Arch%20Linux-121D47?logo=archlinux&logoColor=4CC6EE">
  <img alt="Hyprland 0.57" src="https://img.shields.io/badge/Hyprland-0.57-3479D0?logo=hyprland&logoColor=4CC6EE&labelColor=121D47">
  <a href="LICENSE"><img alt="License MIT" src="https://img.shields.io/badge/license-MIT-9C7638?labelColor=121D47"></a>
</p>

<h3 align="center">A complete Linux desktop in a window on your Windows PC,<br>and an AI to give it any look you want.</h3>

<p align="center">
  <sub>One installer · Windows and Linux side by side, no dual boot or virtual machine to set up · free and open source</sub>
</p>

<p align="center">
  <a href="#quick-start"><b>Install</b></a> ·
  <a href="#why-larp">Why LARP</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#make-your-own-rice">Make a rice</a> ·
  <a href="#faq">FAQ</a> ·
  <a href="README.fr.md">🇫🇷 En français</a>
</p>

<p align="center">
  <img src="docs/screenshots/demo.webp" alt="Demo: LARP opens from Windows on a Linux desktop, an idea is typed in Make a rice (a cosy autumn evening), then the wallpaper, windows, terminal, bar and dock change one after the other, and the finished autumn desktop is used" width="100%">
</p>
<p align="center"><sub>The LARP window is a real recording; the Windows desktop around it is drawn.<br>The autumn look was prepared in advance, waiting times are cut and the typing is sped up.</sub></p>

## What is LARP?

LARP puts **a second desktop, a Linux one, inside a window of your Windows PC**. You open it from an
icon like any app, use it with the mouse, browse, write and code in it, and close it when you are done.
Windows stays as it is.

What makes it special is that **everything you see can be changed**: the bar, the menus, the colors,
the windows, the animations. You describe the look you want to an AI, and the desktop changes in
front of you. Such a look is called a **rice**. It is a simple folder, so you can keep several, go back,
or share yours.

## Why LARP?

A Linux desktop can look like anything you imagine, but getting one from Windows is hard: install
a second system or a virtual machine, then learn to write its configuration files. LARP does both
parts for you.

| On a Windows PC | Dual boot | Virtual machine | WSL alone | **LARP** |
|---|:-:|:-:|:-:|:-:|
| Linux and Windows at the same time | ✗ reboot | ✓ | ✓ | ✓ |
| A complete Linux desktop | ✓ | ✓ | ✗ single apps | ✓ |
| Set up | disk and boot loader | an OS to install | one command, then all by hand | **one double-click** |
| Drawn on your graphics card | ✓ | virtual GPU | ✓ | ✓ |
| A finished look, re-done with any AI | ✗ | ✗ | ✗ | ✓ |
| A way back after a bad update | by hand | snapshots | by hand | ✓ automatic backup |
| A wall between Linux and Windows | ✓ | ✓ | ✗ | ✗ like WSL ([limits](#known-limits)) |

It is for you if you are curious about Linux, if you code on Windows, or if you simply love beautiful
desktops. More: [who it is for](docs/VISION.md) and [the choices behind it](docs/WHY.md).

## How it works

```mermaid
flowchart TB
  you(["You"]) -- "describe a look" --> ai["Your AI: Claude, ChatGPT, Gemini…"]
  ai -- "writes the rice" --> pc
  subgraph pc["Your Windows PC"]
    direction LR
    rice[("Rice<br>text files")] -- "gives its look to" --> desk["Linux desktop<br>inside WSL"]
    desk -- "shown in" --> win["LARP window"]
  end
```

1. **Windows runs Linux.** WSL, made by Microsoft, does that part; LARP installs its own Linux in it and
   leaves any other alone.
2. **LARP adds the desktop** and shows it in a window, drawn by your graphics card, with sound and
   copy-paste shared with Windows.
3. **A rice gives the desktop its look.** The AI writes its files, LARP checks them and shows each change
   at once.
4. **You can always go back.** `rice reset` brings the first look back, and every update starts with a
   backup.

| Word | What it means here |
|---|---|
| **WSL** | the part of Windows that runs Linux |
| **Arch Linux** | the Linux system LARP installs, with versions LARP has tested together |
| **Hyprland** | the program that draws the desktop: windows, effects, animations |
| **Rice** | a complete look for the desktop, in one folder. "Ricing" is making one |

LARP itself has two parts: **the Box** (the Linux it installs, its window, the desktop, the backups) and
**extensions** you can add or remove. Ricing is the first one
([decision 0017](docs/decisions/0017-box-and-extensions.md)).

## What you get

<p align="center">
  <img src="docs/screenshots/looks.webp" alt="The same LARP desktop with four looks: Jade &amp; Tide, a moonlit sea between jade peaks; Porcelain, white with cobalt ink and gold seams; Basalt, black stone with an ember line; Vesper, dunes at dusk" width="100%">
</p>
<p align="center"><sub>One desktop, four looks that come with LARP: <b>Jade &amp; Tide</b> (the default), <b>Porcelain</b>, <b>Basalt</b> and <b>Vesper</b>.</sub></p>

- **A desktop ready to use:** dock, apps, quick settings, Firefox, files, a terminal, and four
  finished looks, one click apart. In English or in French.
- **Make a rice**, an app that guides you with the AI you already have, free plans included.
- **A fluid window:** about 33 ms from key to screen in the terminal
  ([measures](docs/wsl-gpu/smoothness.md)).
- **Careful updates:** a backup first, then versions LARP has tested
  ([maintenance](docs/MAINTENANCE.md)).
- **Open source (MIT)**, in plain text you can read and change.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/activities.webp" alt="Activities: the open windows and the four desktops"><br><sub><b>Activities</b> (Super): your windows and desktops, a search box</sub></td>
    <td width="50%"><img src="docs/screenshots/apps.webp" alt="The apps grid"><br><sub><b>Apps</b> (Super+A): everyday apps, already themed</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/quick-settings.webp" alt="Quick settings panel"><br><sub><b>Quick settings</b> (Super+S): sound, do not disturb, screenshot, clipboard…</sub></td>
    <td width="50%"><img src="docs/screenshots/larp-menu.webp" alt="The LARP menu"><br><sub><b>The LARP menu</b> (Super+Escape): everything in one place, <i>Make a rice</i> included</sub></td>
  </tr>
</table>

## Quick start

**You need** Windows 11 (64-bit), a GPU with a recent driver, **16 GB** free and about **10 minutes**.

1. **Download [`LARP-Setup.exe`](https://github.com/petishorus/larp/releases/latest/download/LARP-Setup.exe).**
2. **Double-click it** and follow the window. The installer is not signed yet, so Windows shows
   "Windows protected your PC": **More info › Run anyway**.
3. **Open LARP** from its new icon on your Desktop. **Ctrl+Alt+Tab** takes you back to Windows.

To **update**, run the new `LARP-Setup.exe`: it makes a backup first. To **uninstall**, use Windows'
*Installed apps*; your backups are kept.

LARP is young and tested on a few PCs so far: see the [known limits](#known-limits).

<details>
<summary><b>Requirements in detail</b></summary>

- Windows 10 21H2 or later is accepted, but much less tested.
- WSL 3.0.5 or later: the installer offers to install or update it.
- Virtualization on: it is on most PCs, and the installer tells you if not.
- LARP takes about 10 GB and each backup about 3 GB, on the Windows disk or another one: the
  installer asks which when you have several.
- GitHub builds the installer from this repository, with
  [release.yml](.github/workflows/release.yml). All versions: [releases](https://github.com/petishorus/larp/releases)
  (take 2.0 or later: 1.x is the old LARP Lite).
</details>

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

**From a clone** or the **Source code (zip)**: double-click **`Install LARP.cmd`**, it opens the same
window. Without the window, from PowerShell: `powershell -ExecutionPolicy Bypass -File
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
  <img src="docs/screenshots/make-a-rice.webp" alt="The Make a rice app on the Vesper desktop: the list of rices, the picture of Vesper, and the button Make my own from it" width="80%">
</p>

1. **Open Make a rice** in the dock (the rice bowl with a brush).
2. **Create a rice:** a name, what it starts from, your idea, your AI.
3. **Follow the *next step* card.** You say what you want, the AI changes the files, LARP checks them
   and shows each change at once.

You can undo the AI's last change, save versions to go back to, add your own pictures and fonts, and
export the rice to share it.

Every AI works; only the amount of copying changes:

| What you have | What you do by hand |
|---|---|
| **Claude Desktop** | nothing: *Connect* once, then talk to Claude |
| **An agent**: Claude Code, Copilot in VS Code, Cursor, Codex… | nothing: `rice edit my-rice`, then ask the agent |
| **An MCP app**: LM Studio, Jan… (a local model) | nothing: `rice connect --print` once, paste the entry in the app |
| **Any chat in a browser**: claude.ai, ChatGPT, Gemini, Le Chat, DeepSeek… (free plans too) | copy each answer: LARP does the rest |

The full guide, with tips for free accounts: **[docs/AI-RICING.md](docs/AI-RICING.md)**.

<details>
<summary><b>By hand</b>, in a terminal of LARP</summary>

```bash
rice new my-rice --like base   # your own rice, starting from "Jade & Tide"
rice dev my-rice               # apply it and leave it running: every saved file shows at once
rice check my-rice             # check it before sharing
rice export my-rice ~/my-rice  # a folder of its own, ready to push to GitHub
rice install friend/their-rice # install a rice someone shared on GitHub
rice reset                     # back to "Jade & Tide", whatever happened
```

`rice` alone lists every command. The format: [docs/RICES.md](docs/RICES.md) and the template
[rices/_template-full/](rices/_template-full/). The tools you can rice with:
[docs/TOOLS.md](docs/TOOLS.md).
</details>

Share rices you made yourself, and credit every image and font you did not make (`[[credits]]`,
never a guessed license).

**Official rices:**

<!-- gallery:start (generated by: python3 extensions/ricing/ricekit.py gallery) -->
| Preview | Rice |
|---|---|
| <img src="rices/basalt/preview.jpg" width="360" alt="Basalt"> | **Basalt**<br>Black stone, straight edges, one ember: a single taskbar, monospaced and quick, no blur<br><sub>by LARP · MIT</sub><br><code>rice apply basalt</code> |
| <img src="rices/porcelain/preview.jpg" width="360" alt="Porcelain"> | **Porcelain**<br>A bright desktop: white glaze, cobalt ink and a seam of gold, floating islands and a dock<br><sub>by LARP · MIT</sub><br><code>rice apply porcelain</code> |
| <img src="rices/vesper/preview.jpg" width="360" alt="Vesper"> | **Vesper**<br>Dunes at dusk: plum glass, amber and rose light, one floating rail and the time in the sky<br><sub>by LARP · MIT</sub><br><code>rice apply vesper</code> |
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

## Learn more

| | |
|---|---|
| [ROADMAP.md](ROADMAP.md) · [CHANGELOG.md](CHANGELOG.md) | where LARP stands, what comes next, what each version changed |
| [docs/AI-RICING.md](docs/AI-RICING.md) · [docs/RICES.md](docs/RICES.md) | make a rice with an AI, and the format of a rice |
| [docs/VISION.md](docs/VISION.md) · [docs/WHY.md](docs/WHY.md) | who LARP is for, and why it is built this way |
| [docs/decisions/](docs/decisions/README.md) · [docs/HISTORY.md](docs/HISTORY.md) | every design choice, with its reasons |
| [CONTRIBUTING.md](CONTRIBUTING.md) · [docs/DEVELOPING.md](docs/DEVELOPING.md) | share a rice, report a problem, change and test LARP |
| [legacy/](legacy/) | LARP Lite and the old VMware version, kept for the record |

## License

MIT, see [LICENSE](LICENSE). LARP's own pictures (logo, wallpapers, banner) are original, drawn by the
scripts in [tools/](tools/), and under the same license. Arch Linux, Hyprland, Ghostty, Firefox and the
other programs, icons and fonts are not in this repository: they are downloaded from their own
projects when you install, and keep their own licenses. What a look uses is listed in the credits
of its `rice.toml`.

LARP is an independent project, not affiliated with Microsoft, Arch Linux, Hyprland or the AI
services named here.
