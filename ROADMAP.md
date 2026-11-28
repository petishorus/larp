# Roadmap

What comes next, in order. Each item links to the decision that explains it.

## Now

- [ ] **LARP Full prototype** — VMware Workstation Pro + Ubuntu 26.04 + Hyprland on real hardware:
      fluidity, clipboard, shared folder, full screen as an app, suspend / resume.
      Scripts and steps: `tools/full-proto/`.
      → [0009](docs/decisions/0009-larp-full-vm.md)
- [ ] **LARP Lite on Ubuntu 26.04** — install in a fresh instance, fix differences, then default.
      → [0011](docs/decisions/0011-ubuntu-26-04.md)

## Next

- [ ] **LARP Full** (if the prototype is good): automatic VM creation, "LARP Full" app shortcut,
      `rice` command and AI workflows in the VM, Hyprland settings in the rice format.
- [ ] **Caelestia-like rice for Lite** (`mushoku-v2`): vertical bar, screen frame, tabbed
      dashboard, rofi launcher with wallpaper picker, colors from the wallpaper.
- [ ] Rename the GitHub repository to match the name (old links keep working).

## Later

- [ ] Re-test Hyprland in WSL when WSLg changes (`tools/hyprland/probe4.sh`).
- [ ] More official rices from contributors; a gallery page.

## Done

See [CHANGELOG.md](CHANGELOG.md) and [docs/HISTORY.md](docs/HISTORY.md).
