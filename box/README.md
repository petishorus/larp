# box/ — the LARP Box: Hyprland on the GPU in WSL (viewer, LARP on WSL)

Hyprland running headless on the GPU in WSL, shown in a Windows Direct3D window over vsock, with
the keyboard (any layout: the one Windows uses) and mouse sent back. Design and results: `docs/wsl-gpu/viewer.md`; background:
`docs/wsl-gpu/feasibility.md`. Two uses, never in the owner's own distros:

- **LARP** (decisions 0014, 0015, 0017; results `docs/wsl-gpu/full-on-wsl.md`): the desktop and
  rices in an Arch instance of the Box (`LARP-Arch`, or `LARP-Full-WSL` made before it), in the
  "LARP" window. Install: section "LARP on WSL" below.
- **The prototype** (Hyprland 0.53, `hyprland.conf`) in the throwaway Ubuntu instance `Hypr-Test`.

| File | Side | What |
|---|---|---|
| `linux/aquamarine-headless-d3d12.patch` | WSL | aquamarine patch (0.16.0): headless backend on a render node, d3d12-friendly GBM buffers, refresh period in present events |
| `linux/dxg-dmabuf-shim.c` | WSL | preloaded into Hyprland: accepts d3d12 (`dxgresource`) buffers from clients; waits for the GPU before a capture is "ready" |
| `linux/larp-stream.c` | WSL | screencopy → diff → LZ4 → vsock; virtual keyboard and pointer |
| `linux/hyprland.conf` | WSL | the prototype's Hyprland config |
| `linux/build.sh` | WSL | builds larp-stream and the shim into `~/.cache/larp-stream` |
| `linux/session.sh` | WSL | starts Hyprland if needed, creates output `LARP-1`, runs larp-stream |
| `windows/LarpView.cs` | Windows | the viewer (C#, raw D3D11, AF_HYPERV listener, keyboard hook, bench) |
| `windows/build-viewer.ps1` | Windows | builds `LarpView.exe` (prototype) or, with `-Full`, `LARP.exe` (shortcuts "LARP" on the Desktop and in the Start menu), in `%LOCALAPPDATA%\Programs\LARP` |
| `windows/install.ps1` | Windows | the one-click installer (decision 0017 step 7; `Install LARP.cmd` at the top runs it): WSL checks, the installed copy in `%LOCALAPPDATA%\LARP\app`, then `larp install` or `larp update`, `larp window`, `larp path` |
| `windows/larp.ps1` | Windows | the Box manager `larp`: `install` creates an instance and runs the two scripts below, `window` builds its window; `list`, `check`, `backup`, `update`, `restore`, `remove`, `ext`, `uninstall` |
| `windows/install-wsl.ps1` | Windows | kept for older notes: `install.ps1 -Dev` |
| `../distros/arch/bootstrap-root.sh` | WSL (root) | pacman keyring, packages pinned to one day of the Arch Linux Archive, the user |
| `../distros/arch/setup-wsl.sh` | WSL | packages, patched aquamarine, larp-stream, LARP tools, the current rice; re-run to update |
| `linux/bridge-wsl.sh` | WSL | `larp-bridge` for WSL: notices (title bar colors, full screen) to the window through larp-stream |

## Set up (once)

In the test instance (Ubuntu 26.04, Hyprland 0.53 installed):

1. Build aquamarine 0.10.0 with the patch into `/opt/aqp` (the system library stays as it is):
   `patch -p1 < aquamarine-headless-d3d12.patch`, then
   `cmake -B build -DCMAKE_INSTALL_PREFIX=/opt/aqp && cmake --build build && sudo cmake --install build`.
2. `sudo apt install gcc pkg-config libwayland-bin libwayland-dev libxkbcommon-dev liblz4-dev libgbm-dev wayland-protocols curl foot`
3. `bash box/linux/build.sh`

On Windows (PowerShell, no admin):

```powershell
powershell -ExecutionPolicy Bypass -File box\windows\build-viewer.ps1 -Distro Hypr-Test
```

## Run

```powershell
& "$env:LOCALAPPDATA\Programs\LARP\LarpView.exe"
```

The viewer starts the WSL side itself (`wsl.exe -d Hypr-Test -- bash .../session.sh`). Log:
`%LOCALAPPDATA%\LARP\wslview.log`. Options: `--distro`, `--port`, `--streams N`, `--size WxH`,
`--args "<larp-stream options>"` (capture: `--damage` (default), `--hybrid`, `--poll`; `--shm`;
`--render-hz N`: Hyprland renders at N Hz, the window stays at the screen's rate), `--no-launch` (start
`session.sh --port P` by hand).

Measure (prototype): `LarpView.exe --bench bench.txt` (latency, images/s, then VNC on the same Hyprland if
`wayvnc` is installed); `--bench-vnc-only --vnc-fps 60`; `--bench-keys` (types the AZERTY test line).

Restart Hyprland: `bash box/linux/session.sh --restart --hyprland-only`.

## LARP on WSL

Install (from Windows, no admin; about 10 minutes the first time): `LARP-Setup.exe` from a release,
or double-click `Install LARP.cmd` at the top of the repository (same window, decision 0020), or,
to run everything from this checkout (development):

```powershell
powershell -ExecutionPolicy Bypass -File box\windows\install.ps1 -Dev
```

It creates the WSL instance `LARP-Arch`, or keeps `LARP-Full-WSL` made before the Box (official Arch Linux image; other instances and
WSL's own settings are not touched), pins its packages to one day of the Arch Linux Archive
(`/etc/larp-archive-date`: Hyprland 0.57.2 and aquamarine 0.16.0, the VM's versions), installs
everything with the rice "Jade & Tide", and builds `LARP.exe` (a "LARP" icon on the Desktop and in the
Start menu). To apply the repository again after a change, run it again, or only
`wsl -d LARP-Full-WSL -- bash /mnt/c/.../distros/arch/setup-wsl.sh`.

Open "LARP", or `& "$env:LOCALAPPDATA\Programs\LARP\LARP.exe"` (`--stats`
shows images/s in the title). The desktop takes the window's size, refresh rate and Windows
scaling (`LARP_SCALE=N` in the instance forces a scale); the clipboard (text) is shared with
Windows; if the connection drops (WSL restarted), the window reconnects by itself. Inside, the `rice` command works (extension Ricing). Restart Hyprland:
`wsl -d LARP-Full-WSL -- bash /mnt/c/.../box/linux/session.sh --full --restart --hyprland-only`.
Logs: `%LOCALAPPDATA%\LARP\wslview.log` (window and larp-stream), `~/.cache/wsl-desktop/hyprland.log` in the
instance. Remove an instance: `larp remove <name>`; everything: `larp uninstall` (backups are kept).

Measure (results: `docs/wsl-gpu/smoothness.md`): `LARP.exe --bench-full bench.txt` (key -> screen in
Ghostty and foot, images/s and frame pacing for glmark2, Ghostty printing and the workspace slide; ~3 minutes,
per-stage times in the log). Inside the instance, without the window:
`~/.cache/larp-stream/larp-stream --probe-sync 300` (captures read before Hyprland finished them;
must be 0) and `--probe-changes 4` (images/s that really change). `LARP_SYNC=0` in Hyprland's
environment turns off the GPU wait of `dxg-dmabuf-shim.so` (only to measure).
