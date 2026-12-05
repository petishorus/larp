# Developing LARP

How the code is laid out, how to test it, and what was learned the hard way. Read the section of
the part you touch; `ROADMAP.md` says what is left, `docs/STATE.md` holds the latest session notes.

## Code map

### LARP Lite (WSL, released)

| Path | What |
|---|---|
| `windows/install.ps1`, `update.ps1`, `uninstall.ps1` | Windows side: creates the `WSL-Desktop` instance, runs the Linux install, shortcuts |
| `windows/launch.ps1` | the LARP Lite icon: WSLg (default) or RDP, full screen toggle, reopen after a rice |
| `linux/install.sh` | the Linux base system (XFCE, Xephyr session, tools); safe to re-run |
| `linux/lib.sh` | helpers for rices (`apt_install`, `write_xsettings`, `managed`…) and the default look |
| `linux/rice`, `linux/ricekit.py` | the `rice` command (bash) and its Python tooling (check, gallery, info, ask/take, bundle; stdlib only) |
| `linux/rice-mcp.py` | the `larp` MCP server for Claude Desktop (`rice connect`) |
| `linux/wsld-frame.py`, `linux/xephyr-session.sh` | the desktop window (title bar, resize) and the X session |
| `linux/eww-kit/`, `linux/components/` | widget kit and optional components (eww, polybar, rofi…) |
| `rices/` | official rices; `_template/` for new ones |

### LARP Full (VMware + Arch + Hyprland, in progress — still in `tools/full-proto/`)

| Path | What |
|---|---|
| `tools/full-proto/install-full.ps1` | unattended install: Arch ISO (sha256), CIDATA seed (cloud-init), VM creation, SSH key, `connect-claude.ps1` |
| `tools/full-proto/install-arch.sh`, `firstboot.sh` | guest install (pacstrap, systemd-boot) and first boot (runs setup-arch as the user) |
| `tools/full-proto/setup-arch.sh` | everything in the guest: packages, LARP tools in `~/.local/bin`, base Hyprland config, title bar plugin, launcher cleanup, re-applies the rice. **The way to apply the repository to the VM** (`tools/vm update`) |
| `tools/full-proto/window/LarpFull.cs` (+ `build-window.ps1`) | `LARP Full.exe`: hosts the VMware console window, snapshot transitions, DWM cloak, power-on with `vmrun`, bridge client (clipboard, frame colors, full screen) |
| `tools/full-proto/bridge.py`, `autofit.sh`, `clipboard.sh` | guest side of the window: `larp-bridge` (clipboard any size, notices, monitor.lua), screen size, clipboard |
| `tools/full-proto/connect-claude.ps1` | SSH key + `%LOCALAPPDATA%\LARP\ssh_config` (host `larp-full`) + Claude Desktop MCP entry |
| `tools/full-proto/vm.sh`, `tools/vm`, `dev-vm.sh` | the development loop (below) |
| `tools/full-proto/verify-*.sh` | probes kept for the record (each one answered a question; results in `.probe/`) |
| `linux/full/hyprland.lua` | the **protected base** config: monitor, env, free floating windows, title bars (hyprbars), binds, events; loads `settings.lua` then the rice's `rice.lua` with `pcall(require)` |
| `linux/full/lib.sh`, `rice-full.sh`, `dev.sh` | the rice engine for Full (`rice apply/reset/dev/shot/new` when the engine is `full`) |
| `linux/full/session.sh` (`larp-session`) | the rice's programs in process groups (wallpaper, bar, notifications…), welcome notice |
| `linux/full/run.sh` (`larp-run`) | terminal / launcher / files / browser / editor, overridable by the rice |
| `linux/full/menu.sh` + `menu.rasi` (`larp-menu`) | the LARP start menu (rofi grid), power, rices, shortcuts, clipboard, calendar (yad) |
| `linux/full/windows.sh` (`larp-windows`) | hide/restore, snap (halves, maximize), arrange (grid), show desktop, close all, desktop dots |
| `linux/full/edges.py` (`larp-edges`) | drop a dragged window on a screen edge (reads the left button from `/dev/input`) |
| `linux/full/plugins.sh` (`larp-plugins`) | builds hyprbars from source for the installed Hyprland, loads it, rebuilds after an update |
| `linux/full/base/` | the default rice "Jade & Tide": waybar (taskbar, desktops, calendar), rofi, mako, starship, fastfetch banner, Ghostty (+ glow and cursor-trail shaders), Firefox userChrome, GTK/Qt colors, jade folders |
| `linux/full/components/` | optional components a Full rice can require (waybar, quickshell, rofi, eww…) |

Decision records behind it: 0009 (VM), 0013 (rices on Full). The Windows window and installer
move to `windows/` when LARP Full joins the product (ROADMAP).

### WSL GPU prototype (`tools/wsl-gpu/`, not part of the product)

Hyprland headless on the GPU in WSL, shown by our own Windows viewer over vsock. Build, run and
bench: `tools/wsl-gpu/README.md`; design and results: `docs/wsl-gpu/viewer.md`. Test only in the
throwaway instance `Hypr-Test`. Pitfalls: Windows cannot connect into the WSL VM over vsock, the
guest connects out to the host (AF_HYPERV on the VM's id, no admin); Hyprland needs
`dxg-dmabuf-shim.so` preloaded to accept d3d12 capture buffers; Windows has no Python, run
`tools/check.sh` inside WSL.

**LARP on WSL** (the main engine, decisions 0014 and 0015; `docs/wsl-gpu/full-on-wsl.md`):
the same `linux/full/` desktop and rices in the Arch instance `LARP-Full-WSL`, set up by
`tools/wsl-gpu/install-wsl.ps1` (bootstrap-root.sh, then setup-wsl.sh, the WSL counterpart of
`setup-arch.sh`: keep their "LARP tools and rices" sections in step), shown by `LARP.exe`
(`build-viewer.ps1 -Full`, which compiles `LarpFull.cs` in for the window and puts the "LARP"
shortcut on the Desktop and in the Start menu; `Larp.StartScreen.Title` is "LARP" there, "LARP
Full" in the VM window). Apply the repository:
`wsl -d LARP-Full-WSL -- bash /mnt/c/.../tools/wsl-gpu/setup-wsl.sh`. Look at the desktop
without taking the user's focus: `grim -o LARP-1` inside the instance (with
`HYPRLAND_INSTANCE_SIGNATURE`, `XDG_RUNTIME_DIR`, `WAYLAND_DISPLAY=wayland-1`). Packages are pinned
to an Arch Linux Archive day (`/etc/larp-archive-date`): moving it is a deliberate re-test.
Pitfalls: `wsl.exe -d X -- bash -c '$VAR'` expands the variable in an outer shell (use `-e`);
larp-stream ignores `SIGCHLD`, so a `system()` whose result matters goes through `run_wait()`;
Hyprland 0.57 dispatchers are Lua (`hyprctl dispatch 'hl.dsp.focus({ workspace = 2 })'`); a
GLX program started from a shell with WSLg's `DISPLAY` opens in WSLg, not on the LARP desktop
(use the Wayland build, e.g. `glmark2-es2-wayland`). Measure before and after a change to the
display path, PC plugged in (on battery everything is capped near 60 images/s):
`LARP.exe --bench-full FILE`, and `larp-stream --probe-sync 300` must stay at 0
(`docs/wsl-gpu/smoothness.md`, `tools/wsl-gpu/README.md`). What "native" means and where LARP
stands, criterion by criterion: `docs/wsl-gpu/native-audit.md`. The window and larp-stream speak a
small protocol (`input_msg` types, `LVN1` notices, `LVP1` clipboard in `larp-stream.c`): change
both sides together; larp-stream ignores message types it does not know. The window reconnects
by itself when the connection drops (`Lost` / `Reconnect` in `LarpView.cs`).

## The development loop on LARP Full

The repository on Windows is shared with the VM as `/mnt/hgfs/larp`; the VM is reached over SSH
(host `larp-full`). With the LARP Full window open:

```bash
bash tools/vm doctor        # the whole chain: SSH, shared folder, sudo, Hyprland, grim
bash tools/vm update        # apply the repository to the VM (setup-arch.sh, ~1 min)
bash tools/vm restart       # restart Hyprland (needed for larp-edges, plugins, waybar changes)
bash tools/vm reload        # only re-read hyprland.lua
bash tools/vm open ghostty  # start an app on the desktop
bash tools/vm shot          # screenshot → tools/full-proto/.probe/screen.png (look at it)
bash tools/vm state         # windows, desktops, monitors, plugins, LARP daemons
bash tools/vm logs          # Hyprland errors, edges.log, rice log
bash tools/vm run hyprctl clients -j
bash tools/vm sh 'any command'
```

For one changed file, copying it is faster than `update`: e.g.
`bash tools/vm sh 'install -m 755 /mnt/hgfs/larp/linux/full/windows.sh ~/.local/bin/larp-windows'`
(see the "LARP tools and rices" section of `setup-arch.sh` for where each file goes).

Once per VM: `tools/full-proto/dev-vm.sh` (sudo without a password, tools) — see README of
`tools/full-proto/`.

Snapshots (`vmrun` is in `C:\Program Files\VMware\VMware Workstation\`): take and restore them
**with the VM powered off** (`vmrun -T ws stop "<vmx>" soft`, then `snapshot` /
`revertToSnapshot`). Restoring a snapshot taken while running leaves the guest with a stale
screen size, a broken shared folder (I/O errors) and no network: power it off and on again.
`vmrun` shows no progress; a click in the PowerShell window pauses it (QuickEdit) until a key.
The VM's file is `Documents\Virtual Machines\LARP Full Arch\LARP Full Arch.vmx` (the folder
`LARP Full` is the old Ubuntu prototype).

Testing LARP Lite: `.\windows\install.ps1 -Quick` from Windows, then reopen LARP Lite; the WSL
instance is `WSL-Desktop` (`wsl -d WSL-Desktop`).

## Pitfalls learned the hard way

- Hyprland 0.57 is configured in **Lua**. Dispatch with `hyprctl dispatch 'hl.dsp.…'`;
  old-style dispatchers (`dispatch workspace 2`, waybar's `hyprland/workspaces` clicks) are
  silently ignored. API stubs: `tools/full-proto/.probe/stubs/hl.meta.lua` (dumped from the VM).
  Window dispatchers act on the focused window unless given `window = "address:0x…"`.
- An unknown config key or keysym shows an error on screen; inside a repeating timer it floods the
  screen with notifications, even under `pcall` (`hl.is_key_down` knows no mouse button).
- App minimize/maximize buttons send nothing to Hyprland, and GTK 3 apps ignore `GTK_CSD`: hence
  hyprbars title bars, and `gtk-decoration-layout=menu:` to hide the apps' own buttons.
- hyprbars: `hyprpm` fails here, `larp-plugins` builds it; `hl.plugin.load` from `hyprctl eval`
  does nothing, `hyprctl plugin load` works; its button actions act on the focused window, so
  LARP's actions use `--cursor`; its clicks never reach binds.
- The end of a drag is invisible to the config: `larp-edges` reads `/dev/input` (user in `input`).
  In the VM window the pointer stops ~20–30 px before the screen edges: edge zones are 32 px.
- A daemon started by Hyprland survives Super+M: new copies must replace old ones
  (`larp-edges` kills the previous pid), else they talk to a dead instance. Same for
  `hyprctl` from scripts: pick the runtime dir whose `hyprctl` answers (`hypr_env`).
- rofi 2 refuses an empty mouse binding (`me-select-entry: ""`).
- Private-use characters (Nerd Font icons U+E000–F8FF) were lost by some writing pipelines; write
  them as escapes (``) and check with `grep -c`. Plane-15 icons (U+F0000+) were fine.
- `managed` and other lib.sh helpers must keep their loop variables `local`.
- Arch's `/etc/bash.bashrc` sets the terminal title through `PROMPT_COMMAND` (an array): append
  to it (`PROMPT_COMMAND+=(…)`) to win.
- Ghostty: `window-decoration = none` (LARP draws the title bar); shaders take absolute paths.
  On WSL, GTK 4 draws with cairo (`GSK_RENDERER`, set in `hyprland.lua`) and a moving shader
  must not be added: Ghostty's animation loop costs more than a core there (native-audit.md).
- foot: `linux/full/foot.ini` (installed as `~/.config/foot/foot.ini`) includes the rice's
  `larp-rice.ini` (from `[terminal]`, then `assets/foot/foot.ini`); foot reads it at start only.
  foot starts the shell before its window has its final size: the banner waits for it.
- Windows `.ps1`: UTF-8 with BOM and CRLF, PowerShell 5.1 (`-cnotmatch` for case-sensitive
  checks, `$LASTEXITCODE` after native commands).

## Conventions

- Branch `next` for work; `main` gets `--no-ff` merges when the owner wants to publish.
- `bash tools/check.sh` before every commit: syntax, ShellCheck (CI), Python, encodings, rices,
  README gallery, `rice` command smoke tests, LARP Full smoke test.
- Messages, docs and code in English; the owner speaks French.
- Keep `docs/DEVELOPING.md` true when you change how something works; end a session with
  `/session-end` (updates `ROADMAP.md` and `docs/STATE.md`).

## Working from a claude.ai chat (no access to the PC)

A chat can read the repository on GitHub (`petishorus/larp`) but cannot drive the VM. Use chats for
decisions, reviews and plans; ask Claude Code on the PC to do and test the work. Start a chat
with: "Read CLAUDE.md, ROADMAP.md and docs/STATE.md of petishorus/larp, then …".
