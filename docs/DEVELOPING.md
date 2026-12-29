# Developing Nakaniwa

How the code is laid out, how to test it, and what was learned the hard way. Read the section of
the part you touch; `ROADMAP.md` says what is left, `docs/STATE.md` holds the latest session notes.

## Code map

### Set aside: `legacy/` (decision 0017)

`legacy/lite/` is LARP Lite (XFCE in the `WSL-Desktop` instance: `windows/`, `linux/`, its rices
and `docs/RICES.md`, README as it was); `legacy/vm/` is LARP Full on a VMware VM (the old
`tools/full-proto/`, driven by `legacy/vm/vm`, its README tells the dev loop). Kept for the record,
not maintained, checked for syntax only. The Ricing extension has no LARP Lite or VM code any more
(0017 step 8): a rice without `engine = "full"` is a LARP Lite one, refused by `rice check`, `rice
apply` and `rice install`, and left out of `rice list`, the MCP server and the README gallery.
`tools/check.sh` checks the rices git tracks, so a personal rice left untracked in `rices/` is skipped.

### Official rices (`rices/`)

`porcelain`, `basalt` and `vesper` started as copies of `box/desktop/base/`: a fix made in the base
(a `.qml` file, `apply.sh`, a script in `assets/bin/`) must be carried over to them by hand. What
differs on purpose: `assets/hypr/rice.lua`, `Theme.qml`, and the bars. Porcelain keeps waybar and has its
own `Dock.qml`; Basalt has `Taskbar.qml` and Vesper `Rail.qml` + `SkyClock.qml` instead of waybar and the dock
(`Apps.qml` holds the pins and windows logic, `Tray.qml` the tray). Their wallpapers are drawn by
`tools/make-rice-wallpapers.py [porcelain|basalt|vesper]` (numpy, scipy, Pillow; not run by the CI).
README.md's gallery is generated; the one in README.fr.md is translated by hand.

### The desktop (`box/desktop/`), its look engine (`box/desktop/look/`) and Ricing (`extensions/ricing/`)

| Path | What |
|---|---|
| `extensions/ricing/rice`, `extensions/ricing/ricekit.py` | the `rice` command (bash, one script: list, apply, reset, new, dev, shot, ask/take, connect…) and its Python tooling (check, gallery, info, ask/take, bundle, install; stdlib only) |
| `extensions/ricing/app/` | `rice make` = the **Make a rice** app: `shell.qml` (Quickshell, `//@ pragma AppId naka-make-rice` so the dock groups it with its pin; Jade & Tide like the Settings app, `Theme.qml` a copy of the Settings one) over `app.sh` (`get` = JSON state, `desk` = `rice connect --status`, one verb per button; their output goes to `~/.cache/nakaniwa/make-a-rice.log`, shown at the bottom) and `apptool.py` (the Python side: state with each rice's `assets`, `lang` and the `session`; `pictures` = the 60 newest images of the Windows Pictures/Downloads/Desktop; `credit`/`uncredit`/`wallpaper` edit `rice.toml`, checked with `tomllib`). English and French (`tr(en, fr)`, `lang` pref or Nakaniwa/Windows language). A session (`~/.cache/nakaniwa/make-a-rice.session` = `<id> <ai>`) decides the rice page's "next step" card; with a chat in the browser `app.sh start` runs `chat.sh` with `RICE_CHAT_APP=~/.cache/nakaniwa/make-a-rice-chat`: no terminal, its YOUR TURN lines go to `todo`, copied images to `images`, and the buttons write `<key>\t<answer>…` lines to the FIFO `cmd` (`app.sh chat <key> [answers]`). Pictures: `browse` (the Windows OpenFileDialog, via PowerShell -STA with a TopMost owner form), `add`/`add-many`/`paste` (`ricekit get`; .ttf/.otf → assets/fonts, .svg → assets/icons, else assets/wallpapers), `asset-folder <id> [assets/<sub>]`, `credit`, `wallpaper`, `remove-asset`, `tell`. `kill_tree` stops parents before children, or bash prints the killed pipeline into the log. A shared rice is installed in two steps, as the window has no terminal to answer in: `stage <source>` (`ricekit stage`: fetched and checked in `~/.cache/nakaniwa/make-a-rice-install`, JSON of what it holds, `code_of` lists what it runs) then `install` (`ricekit install-staged`, on the user's yes). Live preview = `rice dev` in the background (`app.sh live`); versions = tar.gz in `~/.local/share/nakaniwa-rices/versions/<id>` (saved on creation, before each AI session and before a restore; 30 kept). `install.sh` installs `naka-make-rice.desktop`, the icon `naka-make-rice.svg` (hicolor) and pins it to the dock once (`dock-pins`, mark `.make-a-rice-pinned`). Test `app.sh` in a temporary `HOME` with `NAKA_ROOT` = the repository; the window only in Nakaniwa (`timeout 15 qs -n -p …/app` shows QML errors) |
| `extensions/ricing/make.sh` | `rice make --menu` (and `rice make` without Quickshell): the rofi version of Make a rice (Nakaniwa menu, apps grid via `naka-make-rice.desktop` written by `install.sh`, *Change the look*): rofi dialogs (rice, AI, idea), then opens the chat's page on Windows (`explorer.exe`) and a terminal with `rice chat`, or the Claude Desktop sentence in the clipboard + `rice dev`, or `rice edit`. Test it with stub `rofi` / `ghostty` / `explorer.exe` in `PATH` |
| `extensions/ricing/chat.sh` | `rice chat`: the web-chat loop (compact first message, `rice dev` in the background, a PowerShell clipboard watcher sending text, files copied in the Explorer and images (T / F / I lines, base64), FILE / EDIT / NEED answers written by `ricekit.py take`, screenshot with grim into the clipboard, key i = `ricekit.py get` of the copied image, a history per rice for new chats via `RICE_HISTORY`; one YOUR TURN box per step, French when `--fr`, `RICE_LANG`, `LANG`, the Windows display language or its formats say so (exported as `RICE_LANG`: ricekit asks the AI to answer in French); `read_key` takes a key only when pressed alone, so a paste in the window fires nothing; its own screenshot is skipped for 8 s via `SKIP_UNTIL`; with `RICE_CHAT_APP=<dir>` it is driven by the Make a rice app, see above). Test it with stub `powershell.exe` / `wslpath` / `cmd.exe` / `grim` / `hyprctl` in `PATH` driven by pexpect |
| `extensions/ricing/rice-mcp.py` | the MCP server for AI assistants (`rice connect` for Claude Desktop, `rice connect --print` for any MCP app). `write_file` / `delete_file` / `undo` end with LIVE or NOT SHOWN YET: when the rice is the current one and no `dev.sh` watches it, `_live` starts `dev.sh` (log: make-a-rice.log) and writes the changed files again so it applies them |
| `docs/AI-RICING.md`, `docs/AI-RICING.fr.md` | making a rice with any AI (the four ways); `rice ai` prints its short version. Keep the French page in step with the English one |
| `box/desktop/hyprland.lua` | the **protected base** config: monitor, env, free floating windows, title bars (hyprbars), binds, events; loads `settings.lua` then the rice's `rice.lua` with `pcall(require)` |
| `box/desktop/look/look.sh`, `lookkit.py` | the Box's **look engine** (0017 step 4): applies a look folder (`rice.toml` + `assets/` + `apply.sh`): packages, components, GTK, wallpaper, `rice.lua` / terminals / window colors, the look's programs. No file of `extensions/` is needed, but `ricekit.py fetch` for a rice's `[[download]]` |
| `box/desktop/look/naka-look.sh` (`naka-look`) | `naka-look base`: the default look "Jade & Tide" without any extension (setup-wsl.sh uses it when the current look is `base` or Ricing is absent); `naka-look current` |
| `extensions/ricing/lib.sh`, `dev.sh` | `lib.sh` sources the look engine and adds `KIT` (ricekit); `dev.sh` is `rice dev` (live mode) |
| `extensions/ricing/extension.toml`, `install.sh`, `remove.sh`, `check.sh` | Ricing as an extension (contract v0, below): the `rice` link in `~/.local/bin`; `remove.sh` puts the default look back if a rice was in place (your rices are kept); `check.sh`: `rice` linked and answering, the rice in place passes `rice check`, the MCP server answers |
| `box/desktop/session.sh` (`naka-session`) | the rice's programs in process groups (wallpaper, bar, notifications…), welcome notice |
| `box/desktop/run.sh` (`naka-run`) | terminal / launcher / files / browser / editor, overridable by the rice; overview / apps / settings / calendar (the rice's Quickshell IPC, else the launcher, the Nakaniwa menu and its calendar) |
| `box/desktop/menu.sh` + `menu.rasi` (`naka-menu`) | the Nakaniwa start menu (rofi grid), power, rices, shortcuts, clipboard, calendar (yad) |
| `box/desktop/windows.sh` (`naka-windows`) | hide/restore, snap (halves, maximize), arrange (grid), show desktop, close all, desktop dots |
| `box/desktop/edges.py` (`naka-edges`) | drop a dragged window on a screen edge (reads the left button from `/dev/input`, on WSL from naka-stream's FIFO `$XDG_RUNTIME_DIR/naka-buttons`); while held on an edge, the rice's Quickshell shows where it goes (`qs ipc call snap place left NAKA-1`, `SnapPreview.qml`) |
| `box/desktop/terminal.sh` (`naka-terminal`) | starts Ghostty for `naka-run terminal`, the dock's Ghostty entry (a copy in `~/.local/share/applications` without D-Bus activation) and the Nakaniwa menu. Ghostty needs OpenGL 4.3; Mesa d3d12 offers what the GPU and its Windows driver allow (Hyprland needs only GLES 3). Mode found once per PC and cached with the Ghostty / Mesa / GPU it was found with (`~/.cache/nakaniwa/terminal-mode`, key prefixed `v2`): `gpu`; `gpu-compat` when d3d12 offers 4.2 and lacks only 4.3 extensions Ghostty does not use (old AMD APUs: `GL_ARB_texture_view`, needs D3D12 relaxed format casting), started with `MESA_GL_VERSION_OVERRIDE=4.3` (inherited by what runs in that terminal); `software` (llvmpipe, `env=` gives the GPU back to the shell's programs) otherwise or when Ghostty quits within 3 s or logs an EGL / surface failure; `foot` when both fail. Log `~/.cache/nakaniwa/terminal.log`; `--report` for bug reports, `--test` tries each mode in its own window, `--use MODE` forces one, `--reset` to try again. Simulate an old GPU on a recent one: `MESA_EXTENSION_OVERRIDE=-GL_ARB_texture_view` (d3d12 then offers 4.2) |
| `box/desktop/prime-run.sh` (`prime-run`) | start a program on the discrete GPU (`MESA_D3D12_DEFAULT_ADAPTER_NAME`, NVIDIA found with `nvidia-smi -L`, or `~/.config/nakaniwa/full/dgpu`); the desktop stays on the integrated one. The rice's `Pins.run` uses it for apps whose desktop file has `PrefersNonDefaultGPU=true`, and for "Launch using Discrete Graphics Card" (right click in the dock and the apps grid) |
| `box/desktop/plugins.sh` (`naka-plugins`) | builds hyprbars from source for the installed Hyprland, loads it, rebuilds after an update |
| `box/desktop/base/` | the default rice "Jade & Tide": Ubuntu's ergonomics (record 0018): a sober waybar (Activities, desktops, clock, quick settings), a Quickshell dock + Activities (search of apps, sums, settings, files) + apps grid + control center + Alt+Tab switcher + date menu (notifications, calendar), rofi, mako, starship, fastfetch banner, Ghostty (+ glow and cursor-trail shaders), Firefox userChrome, GTK/Qt colors, jade folders |
| `box/desktop/look/components/` | components a look can require (waybar, quickshell, rofi, eww…), installed by the look engine (the base needs waybar, mako, rofi, quickshell) |

Decision records behind it: 0013 (rices on Full), 0015 (Nakaniwa on WSL), 0017 (the Box: the desktop in
`box/desktop/`, the rice engine in `extensions/ricing/`, step 3; the look engine in the Box, step 4).

### Nakaniwa on WSL (`box/linux/`, `box/windows/`, `distros/arch/`: the main engine)

Hyprland headless on the GPU in WSL, shown by our own Windows viewer over vsock. Build, run and
bench: `box/README.md`; design and results: `docs/wsl-gpu/viewer.md`. Test only in the
throwaway instance `Hypr-Test`. Pitfalls: Windows cannot connect into the WSL VM over vsock, the
guest connects out to the host (AF_HYPERV on the VM's id, no admin); Hyprland needs
`dxg-dmabuf-shim.so` preloaded to accept d3d12 capture buffers; Windows has no Python, run
`tools/check.sh` inside WSL.

**Nakaniwa on WSL** (the main engine, decisions 0014 and 0015; `docs/wsl-gpu/full-on-wsl.md`):
the same `box/desktop/` desktop and rices in an Arch instance of the Box (`Nakaniwa-Arch` for new
installs, `LARP-Full-WSL` on the owner's PC, adopted as it is), set up by
`naka install` (bootstrap-root.sh, then setup-wsl.sh, the WSL counterpart of
`legacy/vm/setup-arch.sh`, whose section is still called "LARP tools and rices"), shown by `Nakaniwa.exe`
(`build-viewer.ps1 -Full`: `NakaniwaView.cs` and its start screen `StartScreen.cs`, plus the "Nakaniwa"
shortcut on the Desktop and in the Start menu). Apply the repository:
`wsl -d LARP-Full-WSL -- bash /mnt/c/.../distros/arch/setup-wsl.sh`. Look at the desktop
without taking the user's focus: `grim -o NAKA-1` inside the instance (with
`HYPRLAND_INSTANCE_SIGNATURE`, `XDG_RUNTIME_DIR`, `WAYLAND_DISPLAY=wayland-1`). Packages are pinned
to an Arch Linux Archive day (`distros/arch/pins.env`, copied to `/etc/naka-archive-date`): moving
it is a deliberate re-test, and `naka update` then moves each instance forward to it (record 0019,
`docs/MAINTENANCE.md`). `tools/arch-build.sh pinned|latest` (CI workflow `upstream`, or Docker)
builds the Arch side in a throwaway Arch container: never run it in an instance.
Pitfalls: `wsl.exe -d X -- bash -c '$VAR'` expands the variable in an outer shell (use `-e`);
a shell from `wsl.exe` has WSLg's `WAYLAND_DISPLAY=wayland-0`, where the bar, mako and swaybg
cannot start (`naka-session` takes Hyprland's socket from `hyprctl instances`); a Hyprland started
by `session.sh --hyprland-only` with no window attached spins at ~100 % of a core: measure with
`Nakaniwa.exe` open;
naka-stream ignores `SIGCHLD`, so a `system()` whose result matters goes through `run_wait()`;
Hyprland 0.57 dispatchers are Lua (`hyprctl dispatch 'hl.dsp.focus({ workspace = 2 })'`); a
GLX program started from a shell with WSLg's `DISPLAY` opens in WSLg, not on the Nakaniwa desktop
(use the Wayland build, e.g. `glmark2-es2-wayland`). Measure before and after a change to the
display path, PC plugged in (on battery everything is capped near 60 images/s):
`Nakaniwa.exe --bench-full FILE`, and `naka-stream --probe-sync 300` must stay at 0
(`docs/wsl-gpu/smoothness.md`, `box/README.md`). What "native" means and where Nakaniwa
stands, criterion by criterion: `docs/wsl-gpu/native-audit.md`. The window and naka-stream speak a
small protocol (`input_msg` types, `LVN1` notices, `LVP1` clipboard in `naka-stream.c`): change
both sides together; naka-stream ignores message types it does not know. The window reconnects
by itself when the connection drops (`Lost` / `Reconnect` in `NakaniwaView.cs`).

**The Box manager** (decision 0017, step 5): `box/windows/naka.ps1`, the `naka` command
(`naka path` puts `%LOCALAPPDATA%\Nakaniwa\bin\naka.cmd` on the user's PATH; the installer runs it).
`list`, `check [-Start]`, `backup`, `update`, `restore [-From file] [-As name]`, `install
[-User] [-ArchiveDate] [-Extensions] [-Location]`, `move -To`, `remove`, `window`, `report` (`box/windows/report.ps1`: `Nakaniwa-report.txt` on the Desktop, read-only, every command with a time limit), `uninstall`. Its state is `%LOCALAPPDATA%\Nakaniwa\box.json` (instances the Box owns, each backup's file,
sha256, reason and whether the instance was healthy when it was made); backups go to
`%LOCALAPPDATA%\Nakaniwa\backups\<instance>\`, or `<location>\backups\<instance>\` when the
instance has a `location` in `box.json` (`install -Location D:\Nakaniwa` = `wsl --install --location
D:\Nakaniwa\<name>`; `move -To` = `wsl --manage <name> --move`, after `wsl --shutdown` when WSL holds the disk (`Clear-DiskHold`: from an instance's first start until WSL stops whole, even once the instance is stopped), then its backup files follow, and the `.wslconfig` swap file if it was in the old location (`Move-SwapFile`); the
instance's real folder is WSL's `BasePath` in `HKCU\…\Lxss`, shown by `naka list`). Space checks
use `IO.DriveInfo` of the target (`Assert-FreeSpace`); `Resolve-Location` refuses network paths
and non-NTFS disks, and turns a bare `D:` into `D:\Nakaniwa`. `LARP-Full-WSL`, `LARP-Arch` and `Nakaniwa-Arch` are
adopted as they are; any other WSL distro is refused. `update` = backup, `setup-wsl.sh`, then
`box/linux/health.sh --start` (pieces there, look in place, Mesa d3d12, Hyprland answers with
output NAKA-1); on success the `keep` newest good backups stay (1 by default: the one from before
the update). `restore` checks the sha256, saves the current state, unregisters and imports into
`%LOCALAPPDATA%\Nakaniwa\instances\<name>`, or `<location>\<name>` (the Linux user comes back from `/etc/wsl.conf`). Test a
restore with `-As <throwaway name>`, then `naka remove <it>`: the owner's instance is not touched.
Pitfalls: backups are `.tar.gz` (`wsl --export --format tar.gz`, 1.5 to 3 GB, 2 to 3 minutes; `.part` until complete, cleared by the next backup), not `.vhdx`: the WSL VM keeps a
stopped instance's disk attached, so `--format vhd` fails with `ERROR_SHARING_VIOLATION` until a
`wsl --shutdown`, which would stop the owner's other distros; the Nakaniwa window must be closed
before a backup (it reconnects, and so restarts the instance): `Stop-Instance` does it.

**The one-click installer** (decision 0017, step 7): `Install Nakaniwa.cmd` at the top of the
repository runs `box/windows/install.ps1`: Windows and WSL checks (`wsl --version` ≥ 3.0.5, whose kernel has the vgem node `/dev/dri/renderD128` that aquamarine's headless backend needs, else Hyprland dies with `CBackend::create() failed!`; offers
`wsl --install --no-distribution` elevated, or `wsl --update`), a copy of what the Box uses to
`%LOCALAPPDATA%\Nakaniwa\app` (`box`, `distros`, `extensions`, `rices`, `docs`, `assets`, not
`legacy/` nor `tools/`; `.installed-from` says from where), then `naka list` (adoption), `naka
update` + `naka window` for an instance the Box has, else `naka install` (default `Nakaniwa-Arch`;
with more than one local NTFS disk it asks which, `Select-Location`, Enter = WSL's default place;
each disk's type comes from `Get-Partition`/`Get-PhysicalDisk` (`Get-MediaType`: SSD, HDD or unknown), and an HDD asks first; `-Location` skips the question; under 15 GB free on the target it asks before going on; on
another disk than C: it needs only 1 GB on C: and moves WSL's swap file there with
`Set-WslSwapFile`: the `swapFile` line of `[wsl2]` in `%USERPROFILE%\.wslconfig`, the rest kept,
old file saved as `.wslconfig.bak`; it applies once WSL restarts, `wsl --shutdown` is offered,
never done with `-Yes` because it stops the owner's other distros),
then `naka path`. `naka window` also writes the entry `HKCU\…\Uninstall\Nakaniwa` (its UninstallString
is `naka.ps1 uninstall`): each time the installer calls it, by hand only when it is missing. `Nakaniwa.exe` compiles in the WSL path of `session.sh`, so the window and `naka` run
from the installed copy; `-Dev` keeps everything on the checkout it was started from
(`install-wsl.ps1` is now that, for older notes). Windows: each instance has its own
(`box.json`: `window`, `port`): the first one "Nakaniwa" on port 50600, the others "Nakaniwa <name
without Nakaniwa- or LARP->" on 50610, 50620… (`build-viewer.ps1 -Name -Port`, `BuildInfo.Title/Port/Log`,
log `wslview-<instance>.log`), so a test instance never replaces the owner's `Nakaniwa.exe`, and
`Stop-Instance` closes only that instance's window. `naka remove` takes its window and shortcuts
away too. Test the installer on a throwaway name (`-Distro Nakaniwa-Install-Test`), then `naka remove`
it; it rewrites `naka.cmd` (to the installed copy) and the uninstall entry: run `naka.ps1 path`
from the checkout afterwards. The public download is `Nakaniwa-Setup.exe`, attached to each
release.

**Nakaniwa Setup, the installer's window** (decision 0020): `box/windows/Setup.cs` (WinForms, C# 5,
painted: no designer), built by `box/windows/build-setup.ps1` with the .NET Framework's `csc`.
`-Run` (what `Install Nakaniwa.cmd` does with no option) builds `%LOCALAPPDATA%\Nakaniwa\setup\Nakaniwa
Setup.exe` and opens it with `--source <checkout>`; `-Payload -Out dist\Nakaniwa-Setup.exe` (CI) puts
a zip of the installed items inside as `Nakaniwa.payload.zip`, unpacked to `…\setup\payload`. The
window runs `install.ps1 -Probe` (prints `@@probe <key> <value>` and `@@disk
<C:>|<label>|<free>|<SSD/HDD/>|<1 = Windows>`, changes nothing), then `install.ps1 -Yes
[-Location X:\Nakaniwa]` hidden, with `NAKA_SETUP_GUI=1`: `Mark` in install.ps1 and naka.ps1 prints
`@@step check|copy|instance|window|path`, `@@need restart`, `@@fail
virtualization|wsl-old|update|space`, `@@done`; exit code 3010 = restart (or virtualization, with
its `@@fail`). Every line goes to `%LOCALAPPDATA%\Nakaniwa\install.log` (the run before:
`install.prev.log`; `naka report` includes both), and to the window's log pane (painted, not a
RichTextBox: the same in mono, scroll with the wheel), cleaned of the colors and `\r` redraws of
the scripts inside the instance. Each `==> ` line (`Say` in PowerShell, `say` in the bash
scripts) is a **detailed step**: Running shows those of the current main step under it, with
their times and pacman's `(n/m) installing` counter; `Steps.Known` in Setup.cs gives each known
one its French/English label and its milestone in the long step (the percentage between
milestones moves with time; it never goes back). A new `say` in setup-wsl.sh shows as it is: add
it to `Steps.Known` for a translated label and a milestone. At the end, install.log lists every
detailed step with its time (`<- stopped here` on a failure); Failed names that step, and *Copy
the log* puts the whole log on the clipboard. Pages: Welcome, Options (disk, `-User`,
`-Extensions none`, open at the end), Running, Done/Failed/Restart. The window closes an open Nakaniwa window before an
update. Look at it without Windows: `mcs -langversion:5` (package mono-devel) and a small harness
that sets the page and probe fields by reflection, under `xvfb-run mono` (fonts differ). The CI's
Windows job builds `Nakaniwa-Setup.exe` (artifact `Nakaniwa-Setup`, 14 days) and runs `-Probe`;
`release.yml` attaches it to each release.

**French and English** (decision 0021): Nakaniwa's own words follow Settings › Region & Language
(`LANG`). In Quickshell (`box/desktop/base/assets/quickshell/`, `box/desktop/settings/`) write
`Theme.t("English", "Français")`; in the desktop's shell scripts `t "English" "Français"` (a
3-line helper at their top, from `LANG`); never translate a string that is compared or used as an
id. On Windows, `%LOCALAPPDATA%\Nakaniwa\language` (`fr`/`en`) is read by Nakaniwa Setup (`T.Fr`) and
Nakaniwa.exe (`Nakaniwa.Words`); the installer's EN / FR buttons write it only when Nakaniwa has no language yet;
`naka install|update -Language fr|en` writes it and passes
`NAKA_LANGUAGE` to setup-wsl.sh, and Region & Language writes it through Windows interop.
Backups (`naka backup`, before `naka update` unless `-NoBackup`) are `.tar.gz` with pacman's cache
emptied first.

**Extensions** (decision 0017, step 6: contract v0): a folder `extensions/<name>/` with
`extension.toml` (`name` = the folder's name, `version`, `description`, `contract = 0`,
`distros` = IDs of `/etc/os-release`, `requires`, `default` = installed on a fresh instance,
`provides` = paths under `$HOME` that `install.sh` puts in place and `remove.sh` takes away) and
`install.sh`, `remove.sh`, `check.sh`, run as the normal user with `NAKA_ROOT` set; `install.sh`
must be safe to re-run (each `naka update` re-runs it). `box/linux/naka-ext.py`, installed as
`naka-ext` by setup-wsl.sh: `list`, `install`, `remove`, `check`, `sync [--fresh]`. It refuses a
manifest of another contract, a distro not listed, a removal another installed extension needs,
and checks `provides` after install and after remove. The installed set is
`~/.config/nakaniwa/extensions` (without it, the extensions whose `provides` are all there
count as installed: instances from before step 6). setup-wsl.sh runs `naka-ext sync`: the set is
kept across updates, a fresh instance gets the `default` ones, `NAKA_EXTENSIONS="a b"` sets it
(`""`: the Box alone). On Windows: `naka ext list|check [instance]`, `naka ext install|remove
<extension> [instance]`; `naka check` (health.sh) ends with `naka-ext check`. A second extension
needs nothing else: `tools/check.sh` installs, checks and removes every folder of `extensions/`
in a temporary HOME (`NAKA_DISTRO=arch`). No backup before `naka ext`: an extension changes
files in the home only and goes away with `remove`.

**Settings** (record 0018): `box/desktop/settings.sh` (installed as `naka-settings`: `get`, `set KEY
VALUE`, or no argument to open the window) and its window `box/desktop/settings/shell.qml`
(Quickshell, a process of its own while open; edits reload live). A new setting is a key in
`get`, a case in `set_`, and a row in a page; settings Hyprland reads go through `write_lua`
(the `-- naka-settings:` block of `settings.lua`). Settings that are Windows' open
`ms-settings:` pages through `explorer.exe`. The language (Region & Language) is `hl.env("LANG")` in
that block plus `~/.config/locale.conf`; the bar and dock restart through Hyprland to read it. The
offered locales are generated by `setup-wsl.sh` (English (US) is the system default).

**Windows' Start menu** (record 0023): `box/linux/start-menu.py` (installed as `naka-start-menu`: `hide`, `show`,
`status`, `sync`; the choice is in `~/.config/nakaniwa/full/start-menu`). WSLg copies the apps of
`/usr/share/applications` to the Start menu unless they have `NoDisplay=true`: the tool adds that line and keeps a
copy without it in `~/.local/share/applications`. `setup-wsl.sh` runs it, and so does a pacman hook
(`/etc/pacman.d/hooks/zz-naka-start-menu.hook`) after each package. So a script that reads an app's entry in
`/usr/share/applications` finds `NoDisplay=true` there: that is not the app's own choice.

### An installed LARP (`box/linux/from-larp.sh`, `box/windows/from-larp.ps1`)

Until 2.6.0 the project was LARP; `naka update` converts what it left ([0024](decisions/0024-nakaniwa.md)):

- **In the instance**, `setup-wsl.sh` first runs `from-larp.sh`: it moves `~/.local/share`, `~/.config` and `~/.cache`'s
  `wsl-desktop*` to `nakaniwa*`, and puts the new names in the lines `setup-wsl.sh` looks for (`~/.bashrc`,
  `~/.bash_profile`, app entries, Thunar's settings). What LARP built and is still the same code (aquamarine, the title
  bars) is not built again.
- **`from-larp.sh --links`** keeps the `larp-*` commands and the old folders as links. `setup-wsl.sh` runs it once the new
  commands are there, and again after the look; the first time, it also puts the new names in LARP's settings (`full/`,
  Firefox's; never a rice). `NAKA_TEST=1` skips what needs root; `tools/check.sh` runs it in a temporary HOME.
- **An update that fails leaves a LARP that opens as it was**: its settings change, and its programs and app entries go,
  only once Nakaniwa's are there; its window goes only once the new one is built. `/etc/larp-archive-date` is renamed
  last: as long as it is there, the next run converts again.
- **On Windows**, `naka.ps1` and `install.ps1` load `from-larp.ps1`: `Copy-LarpBox` copies LARP's `box.json` and language,
  `Remove-LarpWindow` removes one old window once the new one is built, `Remove-LarpRest` takes LARP's command off the
  PATH and its entry out of Windows' apps, then deletes its programs once no old window is left. Instances and backups
  in `%LOCALAPPDATA%\LARP` stay where they are: WSL and `box.json` hold their paths.
- **A backup made by LARP, put back by `naka restore`**: `session.sh` finds the old folders and runs the instance's own
  `session.sh`, so it opens in the Nakaniwa window as it was; `naka update` converts it again.
- **A rice made with LARP** is never edited: when it is applied, `look.sh` links `naka-notify` and the others to its
  `larp-*` programs, and puts Nakaniwa's logo in the applied copy when the terminal's greeting is still LARP's own.
- A new name for something a rice can use (a command, a variable, a file) needs its old one kept there too.

### Pictures: logo, icons, wallpapers, screenshots (`tools/make-*.py`)

What each script draws, and in which order: [BRAND.md](BRAND.md), *Draw everything again*. They are run by hand (the
CI does not) and their results are committed.

- `box/windows/build-setup.ps1` embeds `assets/naka-panorama.jpg` (Nakaniwa Setup's header) and `assets/setup/*.png`;
  `Nakaniwa.exe` embeds `assets/nakaniwa.png` and the default wallpaper (start screen).
- A new entry in the Nakaniwa menu needs an icon in `tools/make-menu-icons.py`.
- **Screenshots** are taken in a throwaway instance whose machine name is `nakaniwa` (write it to
  `/proc/sys/kernel/hostname`: a WSL instance takes the PC's name). Fix the screen with `hl.monitor` (2560x1600, scale
  1.6; a config reload undoes it), change the language in `/etc/locale.conf`,
  `~/.config/locale.conf`, and `settings.lua` and `settings.env` of `~/.config/nakaniwa/full/`, then open a new session;
  never with `naka-settings` (it also writes the Windows side), and apply the rices with `HYPRLAND_INSTANCE_SIGNATURE` and
  `WAYLAND_DISPLAY` unset, or the dock loses its icons. Then `tools/make-shots.py`.
- **The demo** is the Nakaniwa window filmed off the screen with `PrintWindow` by a private build of `NakaniwaView.cs`, put
  in a drawn Windows desktop with Pillow. Pointer and keys come from a small client of `zwlr_virtual_pointer_v1` and
  `box/linux/vkey.c`. No crossfade in it: animated WebP leaves blocks behind. The scripts are in `tools/demo/`.
- `tools/check.sh` fails in an instance whose desktop is open ("rice shot ran outside the desktop"): run it with the
  desktop closed.

## The development loop

On Nakaniwa (WSL): edit the repository on Windows, then apply it to the instance with
`wsl -d LARP-Full-WSL -- bash /mnt/c/.../distros/arch/setup-wsl.sh` (or copy one changed file to
where setup-wsl.sh's "Nakaniwa tools and rices" section puts it), reload Hyprland, and look with
`grim -o NAKA-1` (see the section above). The old VM loop (`legacy/vm/vm`) is in
`legacy/vm/README.md`.

Copying one file is fine for a Quickshell `.qml` or a rice asset, but a change to
`box/desktop/hyprland.lua` (Hyprland's own config, `~/.config/hypr/hyprland.lua`) or to a
`box/desktop/*.sh` installed in `~/.local/bin` only lands with setup-wsl.sh. On 2026-12-06 Alt+Tab
did nothing for the owner: the switcher had been tested with `hyprctl dispatch
'hl.dsp.global(...)'`, but the instance still ran the old `hyprland.lua`, whose Alt+Tab only
cycled windows. Test a shortcut through the window's key path: `box/linux/vkey.c` (build and use
in its header) presses keys with naka-stream's keymap and reaches Hyprland's binds; `wtype` does
not.

### Test a whole installation without touching the PC's Nakaniwa

Never `naka uninstall`, `naka restore` or a new `Nakaniwa-Setup.exe` against the owner's profile. Start them
from a shell whose `USERPROFILE`, `HOMEPATH`, `LOCALAPPDATA`, `APPDATA`, `TEMP` and `TMP` point at a scratch
folder: Nakaniwa keeps everything there (`box.json`, `Nakaniwa.exe`, backups, shortcuts, language). Four things are
not in the profile: the PATH in `HKCU\Environment`, the entry `HKCU\…\Uninstall\Nakaniwa` and the instance itself
(`naka uninstall` in that profile removes the three), and the real `%LOCALAPPDATA%\Nakaniwa\language`, which Linux
writes through `cmd.exe` as soon as a language is set (save it first, put it back).
From a packaged app (Claude Desktop), `HKCU` is a private copy, `HKCU\Environment` excepted: read the real one
through WMI (`StdRegProv`).
- Put a small `wsl.exe` of your own first in the PATH, which refuses `--shutdown` and any instance but the
  test one: `naka` adopts `LARP-Full-WSL` by its name otherwise.
- Windows: open them on a desktop of their own (`CreateDesktop`, `STARTUPINFO.lpDesktop`), click with
  `PostMessage` and take pictures with `PrintWindow`: nothing shows on the owner's screen. WinForms
  ignores a posted click when another window covers the point.
- Keys inside Nakaniwa: `box/linux/vkey.c`; pointer without the window: a small client of
  `zwlr_virtual_pointer_v1` (protocol files in `~/.cache/naka-stream`). Pictures: `grim`.
- `rice apply` from `wsl.exe`: with `NAKA_OUTSIDE=1`, or the dock loses its icons. `QS_NO_RELOAD_POPUP=1`
  hides Quickshell's pop-up.
- `tools/check.sh` in an instance: on a copy of the repository in Linux (`/mnt/c` is slow) and with an
  empty `XDG_RUNTIME_DIR`, or the `rice dev` test finds the live desktop.

## Pitfalls learned the hard way

- Hyprland 0.57 is configured in **Lua**. Dispatch with `hyprctl dispatch 'hl.dsp.…'`;
  old-style dispatchers (`dispatch workspace 2`, waybar's `hyprland/workspaces` clicks) are
  silently ignored. API stubs: `hl.meta.lua`, dumped from the VM into `tools/full-proto/.probe/stubs/` on the owner's PC (not in git).
  Window dispatchers act on the focused window unless given `window = "address:0x…"`.
- An unknown config key or keysym shows an error on screen; inside a repeating timer it floods the
  screen with notifications, even under `pcall` (`hl.is_key_down` knows no mouse button).
- App minimize/maximize buttons send nothing to Hyprland, and GTK 3 apps ignore `GTK_CSD`: hence
  hyprbars title bars, and `gtk-decoration-layout=menu:` to hide the apps' own buttons.
- hyprbars: `hyprpm` fails here, `naka-plugins` builds it; `hl.plugin.load` from `hyprctl eval`
  does nothing, `hyprctl plugin load` works; its button actions act on the focused window, so
  Nakaniwa's actions use `--cursor`; its clicks never reach binds.
  The v0.57.0 tag lacks two input fixes of hyprland-plugins' main (a window hidden from its own
  button left its bar armed: stuck clicks): `naka-plugins` applies them (`patch_src`, `PATCH=` in
  the version marker rebuilds), and `tools/arch-build.sh` builds the patched source in CI.
- The end of a drag is invisible to the config: `naka-edges` reads `/dev/input` (user in `input`).
  In the VM window the pointer stops ~20–30 px before the screen edges: edge zones are 32 px.
  On WSL `/dev/input` has no mouse (the clicks come from the window through naka-stream's virtual
  pointer): naka-stream writes `1` / `0` for the left button into the FIFO naka-edges makes
  (`$XDG_RUNTIME_DIR/naka-buttons`; no reader, nothing written). Test without a mouse:
  `printf 1 > $XDG_RUNTIME_DIR/naka-buttons`, move the window and the cursor with `hyprctl
  dispatch`, `printf 0 > …`; the log is `~/.cache/nakaniwa/full/edges.log`.
- The keyboard layout is **naka-stream's**, not Hyprland's: a virtual keyboard that sends its own
  keymap keeps it (Hyprland's `setKeymap` returns early, "keymap is overridden"), so `kb_layout`
  in a config has no effect on the window's keys. NakaniwaView sends Windows' layout (KLID mapped to
  xkb names in `XkbLayout`, message `IN_LAYOUT`) at start, when the window comes back in front and
  on `WM_INPUTLANGCHANGE`; Settings > Keyboard can choose one (`kb_layout` / `kb_variant` in
  `settings.env`, then `SIGUSR1` to the pid in `$XDG_RUNTIME_DIR/naka-keyboard`, which also says
  the layout in use and where it comes from). Layouts without Latin letters load as `us,<x>`
  locked on the last group: Hyprland reads shortcuts in the first group, so Super+E still works.
- A Quickshell IPC function must not be called `show`: `qs ipc call TARGET show …` is read as
  `qs ipc show` (hence `snap place` / `snap hide`).
- Quickshell's live reload does not see a **new** `.qml` file ("X is not a type"): restart it
  (`naka-session restart`, through Hyprland). A reload while a view is open can leave its
  layer on screen with nothing behind it: if it took the keyboard (the switcher), no window gets
  the focus any more; `hyprctl layers` shows it, a restart clears it.
- Alt+Tab (record 0018): Hyprland sends global shortcuts (`quickshell:switcher-next / -prev /
  -commit`) to the shell; Alt's release is watched with `hl.on("input.keyboard.key", function
  (xkb_code, _, pressed))` (64 = Alt_L), as a release bind on Alt may not fire after Tab. Test
  without a keyboard: `hyprctl dispatch 'hl.dsp.global("quickshell:switcher-next")'`, then
  `…switcher-commit`; wtype's keys reach the switcher (Escape, Alt_L) but use their own key codes.
- The date menu hides notifications through `~/.cache/nakaniwa/notify-cleared` (mako's pid,
  then ids: mako numbers them again from 1 when it restarts). mako's config takes no comment at
  the end of a line: one there and mako does not start (`notify-send`: "unit failed").
- A daemon started by Hyprland survives Super+M: new copies must replace old ones
  (`naka-edges` kills the previous pid), else they talk to a dead instance. Same for
  `hyprctl` from scripts: pick the runtime dir whose `hyprctl` answers (`hypr_env`).
- rofi 2 refuses an empty mouse binding (`me-select-entry: ""`).
- Private-use characters (Nerd Font icons U+E000–F8FF) were lost by some writing pipelines; write
  them as escapes (``) and check with `grep -c`. Plane-15 icons (U+F0000+) were fine.
- `managed` and other lib.sh helpers must keep their loop variables `local`.
- Arch's `/etc/bash.bashrc` sets the terminal title through `PROMPT_COMMAND` (an array): append
  to it (`PROMPT_COMMAND+=(…)`) to win.
- Ghostty: Nakaniwa draws the title bar (hyprbars); Ghostty draws only its bar of tabs under it, with
  the "+" button (`window-decoration = client`, `gtk-titlebar-style = tabs`, styled in the base
  rice's `tabs.css`); its window buttons stay hidden because GTK's `gtk-decoration-layout` is
  `menu:`. `window-theme = ghostty` gives the bar the terminal's own background (with adwaita's,
  a darker rounded block showed above a lighter strip); no hover transitions in `tabs.css`
  (under cairo a fading highlight trailed behind the pointer). Tab and window titles: the folder
  at the prompt, the command while it runs (a DEBUG trap in the base's bashrc; starship uses PS0
  on bash 5). Shaders take absolute paths.
- `pkill -USR2 waybar` recreates the bar, so it comes back after the dock: the layer rule
  `naka-bar-first` (`order = 1`, `box/desktop/hyprland.lua`) makes it reserve its edge first;
  without it the bar starts right of the dock.
- `naka-session wallpaper` does nothing when the same image is already shown (command, date and
  size of the file in `~/.cache/nakaniwa/full/wallpaper.key`), and otherwise stops the old
  swaybg only once the new one is on the screen: stopping it first shows Hyprland's empty
  background, faded, for half a second. The layer rule `naka-wallpaper` (`no_anim`) keeps Hyprland
  from fading the old one out over the new one.
  On WSL, GTK 4 draws with cairo (`GSK_RENDERER`, set in `hyprland.lua`) and a moving shader
  must not be added: Ghostty's animation loop costs more than a core there (native-audit.md).
- foot: `box/desktop/foot.ini` (installed as `~/.config/foot/foot.ini`) includes the rice's
  `naka-rice.ini` (from `[terminal]`, then `assets/foot/foot.ini`); foot reads it at start only.
  foot starts the shell before its window has its final size: the banner waits for it.
- The Nakaniwa window shows Hyprland's screencopy: what Hyprland does at the output (hyprsunset's
  color matrix, `decoration:screen_shader`) is not in it. Anything meant to be seen goes in a
  surface (the night light is a click-through overlay layer, `box/desktop/nightlight/`).
- All WSL instances share one VM and its `/dev/dri`. Another instance running systemd (udev)
  re-owns `card0` / `renderD128` with its own group ids, and Hyprland then fails at start
  (`CBackend::create() failed!`). The reference instance `LARP-Ubuntu-Ref` runs with
  `systemd=false` for that; to repair: `chgrp video /dev/dri/card0; chgrp render /dev/dri/renderD128`
  as root in `LARP-Full-WSL`.
- They share its network too: when the reference instance booted with systemd, `eth0` of
  `LARP-Full-WSL` lost its IPv4 address and DNS failed (`Could not resolve host`). Repair as root:
  `ip addr add <old address>/20 dev eth0; ip route add default via <gateway>; ip addr add
  10.255.255.254/32 dev lo` (the addresses from `ip -4 addr` before), or `wsl --shutdown`.
- A `qs` started from a `wsl.exe` shell (setup-wsl.sh, `rice apply` from Windows) lacks Hyprland's
  env (`QT_QPA_PLATFORMTHEME=qt6ct`: wrong icons); restart the session through Hyprland
  (`hyprctl dispatch 'hl.dsp.exec_cmd("…/naka-session restart")'`) before judging the look.
- **Settings and Make a rice are drawn by the CPU** (`QT_QUICK_BACKEND=software` in `settings.sh` and
  `app.sh`): they open in 0.2 to 0.3 s instead of 2 to 4 s (starting Mesa d3d12 is what takes the time).
  Nothing that needs a shader shows there: no `ShaderEffect`, `MultiEffect`, `layer.effect`, nor
  Quickshell's `ClippingRectangle`. For a picture with round corners, use their `Rounded` component.
  The desktop itself (dock, bar, overview: `base/assets/quickshell/`) is still drawn by the GPU.
- Qt draws an SVG without its `clipPath`, masks and filters: the logo in Settings is a picture
  (`icons/nakaniwa.png`, from `tools/make-icon.py`).
- A Quickshell menu that must close with Escape or a click elsewhere needs `HyprlandFocusGrab` with
  `active: menu.backingWindowVisible` (`DockMenu.qml`, `Desktop.qml`): with `grabFocus` alone, the
  window under it keeps the keyboard. A rice that carries its own copy of these files needs it too.
- The file manager lists no disk: setup-wsl.sh takes gvfs' udisks2 monitor away (`NoExtract` in
  pacman.conf), else every WSL disk of the PC shows as a "1.1 TB Volume" that asks for a password.
- `wsl.exe` writes its own errors in UTF-16 (a NUL after each letter): start it with `WSL_UTF8=1`, or
  take the NULs out.
- App icons: `Papirus-Jade` links each app's own icon (hicolor, else pixmaps) into `apps-own`;
  putting `hicolor` first in `Inherits` is not enough for Qt.
- Windows `.ps1`: UTF-8 with BOM and CRLF, PowerShell 5.1 (`-cnotmatch` for case-sensitive
  checks, `$LASTEXITCODE` after native commands).

## Conventions

- Branch `next` for work; `main` gets `--no-ff` merges when the owner wants to publish.
- `bash tools/check.sh` before every commit: syntax, ShellCheck (CI), Python, encodings, rices,
  README gallery, `rice` command smoke tests (engine `full`); `legacy/` syntax only.
- Messages, docs and code in English; the owner speaks French.
- Keep `docs/DEVELOPING.md` true when you change how something works; end a session with
  `/session-end` (updates `ROADMAP.md` and `docs/STATE.md`).

## Working from a claude.ai chat (no access to the PC)

A chat can read the repository on GitHub (`petishorus/nakaniwa`) but cannot drive the desktop. Use chats for
decisions, reviews and plans. Start a chat with: "Read CLAUDE.md, ROADMAP.md and docs/STATE.md of
petishorus/nakaniwa, then …".

The owner's Claude project works this way since 2026-12-04: its chat is for thinking, deciding and
reviewing; each piece of work gets a thread, a cloud session with this repository that makes a
branch and a PR to `next` itself (merges and releases only with the owner's written OK). What
needs his PC (a build on Windows, a look at the desktop, a hand test) goes through a Remote
Control session on it, or Claude Code there.
