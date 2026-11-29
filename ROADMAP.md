# Roadmap

What comes next, in order. Each item links to the decision that explains it.

## Now

- [x] **LARP Full prototype** — VMware Workstation + Arch + Hyprland: fluid (glmark2 ~630), no
      memory leak, LARP Full window (resize, full screen, clipboard, pause / resume in 0.6 s,
      cold start ~21 s). Scripts and steps: `tools/full-proto/`.
      → [0009](docs/decisions/0009-larp-full-vm.md)
- [x] **LARP Full unattended install** — `tools/full-proto/install-full.ps1`: ISO to Hyprland in
      about 3 minutes (tested on a fresh VM, 2026-11-29).
- [ ] **LARP Lite on Ubuntu 26.04** — install in a fresh instance, fix differences, then default.
      → [0011](docs/decisions/0011-ubuntu-26-04.md)

## Next

- [ ] **Rices on LARP Full** (decision to write first): rice format for Hyprland / niri
      (`[packages] pacman`, Wayland components: waybar, eww, quickshell…), the `rice` command and
      the AI workflows (`rice connect`, MCP) inside the VM, the current test look turned into a
      base rice, `rice check` and CI for them.
- [ ] **LARP Full in the product** — from `tools/full-proto/` to `windows/` (install, update,
      launcher), README and docs.
- [ ] **Caelestia-like rice for Lite** (`mushoku-v2`): vertical bar, screen frame, tabbed
      dashboard, rofi launcher with wallpaper picker, colors from the wallpaper.
- [ ] Rename the GitHub repository to match the name (old links keep working).

## Later

- [ ] Re-test Hyprland in WSL when WSLg changes (`tools/hyprland/probe4.sh`).
- [ ] More official rices from contributors; a gallery page.

## Done

See [CHANGELOG.md](CHANGELOG.md) and [docs/HISTORY.md](docs/HISTORY.md).
