# 0015 — LARP runs on WSL: the Hyprland desktop in WSL becomes the main engine, named "LARP"

**Status:** proposed (2026-12-04, owner's choice) — goes further than
[0014](0014-hyprland-gpu-in-wsl.md) (decision points 2 and 5); [0009](0009-larp-full-vm.md) is no
longer the path the product is built on

## Context

[0014](0014-hyprland-gpu-in-wsl.md) kept the VMware VM as LARP Full's engine and made Hyprland in
WSL an experimental second engine, with go / no-go criteria. Since then
([docs/wsl-gpu/full-on-wsl.md](../wsl-gpu/full-on-wsl.md)):

- criterion 2: the VM's desktop runs unchanged in the Arch WSL instance `LARP-Full-WSL`
  (Hyprland 0.57.2, the same config and base rice "Jade & Tide", the same `rice` command), in a
  window built from the VM window's code;
- criteria 3 to 5: the RTX 5060 works as well as the Radeon 890M, memory stays flat over 15 minutes
  of glmark2 and captures, quickshell reaches the screen's rate, kitty and workspace slides ~80
  images/s;
- the start is ~5 s instead of ~21 s, with nothing to install on Windows besides WSL (no VMware
  Workstation, no Broadcom account, no 8 GB reserved).

The owner's conclusion: this is the final solution. LARP stays on WSL and everything is built on
top of it, so the window should simply be called "LARP", with the LARP icon on the Desktop.

## Decision

1. **The Hyprland desktop in WSL is LARP's main engine.** New work (rices, components, the
   installer, the window) targets it first. Its rices are the `engine = "full"` rices of
   [0013](0013-rices-on-larp-full.md), unchanged.
2. **Its visible name is "LARP"**: `LARP.exe` in `%LOCALAPPDATA%\Programs\LARP`, window title and
   start screen "LARP", a "LARP" shortcut with the LARP logo (`assets/wsl-desktop.ico`) on the
   Desktop and in the Start menu, made by `tools/wsl-gpu/install-wsl.ps1`. The internal names stay
   (`LARP-Full-WSL` instance, `tools/wsl-gpu/`, `wsl-desktop` paths), as in
   [0010](0010-visible-and-internal-names.md).
3. **The VMware VM ("LARP Full") is kept as it is**, working and documented, but it is no longer
   where the product is built: no new features for it. Whether to remove it is decided later, once
   LARP on WSL has what the VM had (clipboard with Windows, sound, reconnection).
4. **LARP Lite is unchanged** (XFCE, its own rices) until a later record says otherwise.
5. 0014's criterion 1 (the owner's hand test of keyboard and mouse) is still to be confirmed;
   problems it finds are fixed on this path rather than reopening the choice.

## Alternatives rejected

- **Keep the VM as the engine (0014 as written)**: a heavier install (VMware, Broadcom account,
  8 GB reserved), a 4× slower start, and a second stack to maintain for the same rices.
- **Keep the name "LARP Full (WSL)"**: a name made for a second engine; as the main one it should
  be the product's own name.
- **Wait for tests on other machines before deciding**: the owner prefers to build on this path now;
  the risk is noted below.

## Consequences

- Dependence on undocumented WSL behaviour (`dxgresource` fds, the VmId in the registry,
  AF_HYPERV), on a patched aquamarine and on `dxg-dmabuf-shim.so`: each WSL, Mesa or Hyprland update
  needs a re-test; versions stay pinned (Arch Linux Archive date).
- Tested on one machine (Radeon 890M + RTX 5060). Other machines and GPU vendors are the first risk.
- To do on this path: clipboard with Windows, sound, reconnection when WSL restarts, an installer
  in `windows/` like LARP Lite's, and the items of "Rices on LARP Full" in `ROADMAP.md`.
- 0014's status becomes "superseded in part by 0015"; 0009's status says it is no longer the main
  path.
