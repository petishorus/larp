<p align="center">
  <img src="docs/banner.png" alt="WSL Desktop" width="100%">
</p>

<p align="center">
  <img alt="Windows 10/11" src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?logo=windows&logoColor=white">
  <img alt="WSL 2" src="https://img.shields.io/badge/WSL-2-4E9A06?logo=linux&logoColor=white">
  <img alt="Ubuntu 24.04" src="https://img.shields.io/badge/Ubuntu-24.04-E95420?logo=ubuntu&logoColor=white">
  <img alt="XFCE" src="https://img.shields.io/badge/Desktop-XFCE-2284F2?logo=xfce&logoColor=white">
  <img alt="License MIT" src="https://img.shields.io/badge/License-MIT-yellow">
</p>

<p align="center">
  <b>A real Linux desktop inside Windows, one click away — then rice it however you like.</b>
</p>

WSL Desktop installs an **XFCE** desktop in **WSL (Ubuntu 24.04)** and opens it from Windows in a regular window. No dual boot, no virtual machine, no login screen. Windows stays your main system; Linux is there whenever you need it.

Then change the whole look with **rices**: complete themes (colors, top bar, dock, terminal, wallpapers…) you can apply, remove and share with a single command.

```bash
rice list            # show available rices
rice apply hacker    # apply one
rice reset           # back to the default look
rice new my-rice     # start your own
```

## Screenshots

| Default look (`base`) | `hacker` rice |
|---|---|
| <img src="docs/screenshot-base.jpg" alt="Default macOS-like look"> | <img src="docs/screenshot-hacker.jpg" alt="Hacker rice"> |

---

## Contents

- [What you get](#what-you-get)
- [Requirements](#requirements)
- [Install](#install)
- [Update](#update)
- [Daily use](#daily-use)
- [Rices](#rices)
- [Develop and test](#develop-and-test)
- [How it works](#how-it-works)
- [Troubleshooting](#troubleshooting)
- [Uninstall](#uninstall)

## What you get

| | |
|---|---|
| **Default look** | Clean, macOS-like desktop: slim top bar (app menu, clock), centered dock with zoom, window buttons on the left, rounded corners and soft shadows, dark WhiteSur theme, Papirus icons, Inter font, custom wallpaper. |
| **`hacker` rice** (example) | Black + neon green, Kali-style top bar (`root`, *recon / exploit / dev / misc* workspaces, CPU · RAM · IP), neon glow, Kali-style prompt, fastfetch, rotating matrix wallpapers, `cmatrix` / `hollywood`. |
| **Windows integration** | A **WSL Desktop** icon on your desktop and Start menu. Opens straight into Linux, keeps WSL running while the window is open, releases it when you close it. Links open in your Windows browser. |

The desktop shares everything with your usual WSL: same files, same tools, same terminal and VS Code environment. Your Windows drives are under `/mnt/c`, `/mnt/d`…

## Requirements

- Windows 11, or Windows 10 22H2, fully updated
- Virtualization enabled (it is on most PCs)
- ~2 GB of free disk space and an internet connection
- Administrator rights **only** if WSL is not installed yet

## Install

1. **Get the project**
   - Click **Code › Download ZIP** on GitHub and extract it, **or**
   - `git clone https://github.com/petishorus/wsl-desktop-larp.git`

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

4. **Open "WSL Desktop"** from your desktop or Start menu.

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

**Your existing WSL distros are never modified.** WSL Desktop creates its own dedicated instance, `WSL-Desktop` (Ubuntu 24.04), next to them. Re-running the installer detects that instance and your previous settings and reuses them. If another distro is running its own Remote Desktop server (which would block port 3390), the installer asks before touching it.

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

**The window.** WSL Desktop opens in its own window, with a slim dark title bar:
- **move** it by dragging the bar; **resize** it from the left, right and bottom edges;
- **full screen**: the bar's button, a double-click on the bar, or `Ctrl` + `Alt` + `F`. In full screen, bring the mouse to the top of the screen for an **Exit full screen** button;
- its size and position are remembered. The Start menu also has **WSL Desktop (Full screen)** and **WSL Desktop (Window)**; the default is set with `install.ps1 -Fullscreen` or `-Windowed`.

**Copy and paste** work between Windows and the desktop (text). In the terminal: `Ctrl` + `V` pastes, `Ctrl` + `Shift` + `C` copies (`Ctrl` + `C` stops the running program, as usual on Linux).

Closing the window is enough — WSL is released automatically. When you apply a rice from inside the desktop, it closes and **reopens by itself** with the new look.

## Rices

A *rice* is a complete look for the desktop. Run these in any Linux terminal (inside the desktop, or Ubuntu in Windows Terminal):

| Command | Effect |
|---|---|
| `rice list` | List rices (`*` = active) |
| `rice apply <name>` | Apply a rice |
| `rice reset` | Back to the default look |
| `rice current` | Show the active rice |
| `rice new <name>` | Create your own rice from the template, in `~/.config/wsl-desktop/rices/<name>` |
| `rice log` | Show the output of the last apply / reset |

Run from inside the desktop, the rice is applied, then the desktop closes and reopens with the new look. Run from Windows Terminal, the desktop is closed first; reopen it with the icon afterwards. Applying a rice always starts from the default look, so you can switch between rices without leftovers.

### Make your own rice

1. `rice new my-rice`
2. Edit `~/.config/wsl-desktop/rices/my-rice/apply.sh`. The template is commented step by step: theme, icons, fonts, wallpaper, effects, dock, CSS, prompt. Put your own files (images, CSS…) in the same folder.
3. `rice apply my-rice`, tweak, repeat.

Helpers you can use in a rice (see the template header and `linux/lib.sh`):

| Helper | Purpose |
|---|---|
| `apt_install <packages>` | Install packages |
| `write_xsettings <gtk> <icons> <font> <mono>` | Theme, icons, fonts (scaling handled) |
| `write_xfwm <gtk> <title font> ["a b c d"] ["CHM\|"]` | Window borders, workspace names, button layout |
| `set_wallpaper <image or folder> [minutes]` | Wallpaper (a folder = random rotation) |
| `autostart <name> <command>` | Run something every time the desktop opens |
| `on_first_session <id> <script>` | Run a script once, inside the next desktop session |
| `shell_rc <<'EOF' … EOF` | Prompt and aliases for the terminal |
| `set_session <command>` | Use another window manager for this rice (e.g. `i3`, `bspwm`); default is XFCE |
| `managed <path>` | Mark a file to be removed by `rice reset` |

The `hacker` rice (`rices/hacker/`) is a complete working example.

### Share your rice

Copy your rice folder to `rices/<name>/` in this repository and open a pull request. A good rice:

- starts with `rice_begin <name>` and ends with `rice_end`;
- marks every file it creates outside XFCE settings with `managed`, so `rice reset` removes it;
- has a `# description:` line (shown by `rice list`);
- only downloads from trusted sources (Ubuntu repositories, official project pages on GitHub).

## Develop and test

The project is meant to be edited and tested directly on your own PC.

1. **Clone** the repository into a Windows folder ([Git for Windows](https://git-scm.com/download/win) or `winget install Git.Git`):
   ```powershell
   git clone https://github.com/petishorus/wsl-desktop-larp.git C:\Users\<you>\Projects\wsl-desktop-larp
   ```
2. **Edit** the files (e.g. `code C:\Users\<you>\Projects\wsl-desktop-larp`).
3. **Test** your change:

   | You changed… | Test with |
   |---|---|
   | a rice (`rices/…`), `linux/lib.sh`, `linux/base/…` | `.\windows\install.ps1 -Quick` (~1 min) |
   | packages or `linux/install.sh` | `.\windows\install.ps1` (full) |
   | `windows/…` | `.\windows\install.ps1 -Quick` |

   Then reopen **WSL Desktop**. From Ubuntu, the equivalent is `bash linux/install.sh --quick` run from the repo folder (via `/mnt/c/...`).
4. **Check** before committing: `bash tools/check.sh` (script syntax, PowerShell file encoding).
5. **Commit and push**: `git add -A`, `git commit -m "…"`, `git push`. Others get your change with `update.ps1`.

Every install copies the repository into Ubuntu (`~/.local/share/wsl-desktop`), so what you test is always the version in your folder. Check the installed version with `cat ~/.config/wsl-desktop/installed`.

### Project layout

```
wsl-desktop-larp/
├── windows/
│   ├── install.ps1      install or update (entry point)
│   ├── update.ps1       git pull + install, keeps your setup
│   ├── launch.ps1       used by the icon: starts WSL, opens the desktop
│   └── uninstall.ps1    removes the Windows integration
├── linux/
│   ├── install.sh       base system: XFCE, xrdp, session, `rice` command
│   ├── lib.sh           shared helpers + default look
│   ├── base/            default look files (effects, menus, first session)
│   └── rice             the `rice` command
├── rices/
│   ├── _template/       commented template for new rices
│   └── hacker/          example rice
├── tools/check.sh       pre-commit checks
├── assets/              icon + default wallpaper
├── docs/                README images
└── VERSION
```

## How it works

```
WSL Desktop icon ─► launch.ps1 ─► starts the WSL-Desktop instance and keeps it running
                                └► wsld-xephyr-session (Linux)
                                     ├► wsld-frame.py : the window, shown by WSLg (title bar, move, resize, full screen)
                                     │     └► Xephyr : an X server drawn inside that window
                                     └► ~/.xsession ─► XFCE (X11) + your rice
```

- **WSLg** (built into Windows 11) shows the window: smooth, no network or login involved.
- **Xephyr** gives XFCE a full X11 screen of its own inside the window; it follows the window size.
- **Clipboard**: text is synced between the desktop and WSLg, which syncs it with Windows.
- `~/.xsession` forces XFCE to use **X11** (otherwise it tries WSLg's Wayland display: black screen).

**Remote Desktop fallback** (`install.ps1 -Transport rdp`, or the Start menu entry *WSL Desktop (Remote Desktop)*): the same session through xrdp on port **3390** (3389 stays free for Windows' own Remote Desktop), opened with `mstsc`; your Linux password is stored in the **Windows Credential Manager** to skip the login screen. Always sharp, a bit less smooth.

## Troubleshooting

| Problem | Fix |
|---|---|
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

MIT — see [LICENSE](LICENSE).

Built on: XFCE, xrdp, Plank, picom, [WhiteSur GTK Theme](https://github.com/vinceliuice/WhiteSur-gtk-theme), [Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme), [Tokyonight GTK Theme](https://github.com/Fausto-Korpsvart/Tokyonight-GTK-Theme), [Nerd Fonts](https://www.nerdfonts.com/), [starship](https://starship.rs/), [fastfetch](https://github.com/fastfetch-cli/fastfetch).
