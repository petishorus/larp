# Roadmap

What comes next, in order. Each item links to the decision that explains it.

## Now

Version 2.6.0 (2026-12-27) is on `main`. The owner's order (2026-12-06): rices with any AI first
(done), then the README (done), then the Box's guarantees. In between, testers' reports come first.

- [ ] **Testers' reports and hand tests** — testers install Nakaniwa on their own PCs.
      - [x] keyboard layouts (2.5.0): Nakaniwa follows Windows' layout (tested by script in French, US and
            German, then by the owner)
      - [ ] a tester (2.4.1 → 2.4.2): minimize button doing nothing, not explained; their
            `naka report` after `naka update` if it still fails
      - [x] `LARP-Setup.exe` (2.6.0) from end to end on Windows 11, in French: a new install (4 min), an update
            with a backup (3 min 30) and without (40 s), *Stop* in the middle of one, then report, backup,
            restore, copy, move, remove and uninstall
      - [x] `Nakaniwa-Setup.exe` on Windows 11, before 3.0.0: a new install (3 min 37), a LARP 2.6.0 updated
            (3 min 12), restored and updated again, an update made to fail then run again, uninstall
      - [ ] the same update for a LARP named `LARP-Full-WSL` (the owner's own), and one on another disk
      - [ ] `naka move` of a Nakaniwa that has run: the `wsl --shutdown` it needs was never run for real (it stops
            every distro of the PC); then the same towards a second disk
      - [ ] the same on Windows 10, and on a PC where WSL is not installed yet
- [ ] **Rices with any AI** → [0007](docs/decisions/0007-working-with-ai.md),
      [AI-RICING.md](docs/AI-RICING.md). Done: `rice chat` (web chats through the clipboard),
      `rice ai`, `rice connect --print`, `AGENTS.md`, the **Make a rice** app pinned to the dock
      (2.2.0), guided step by step with pictures and credits (2.3.0), Claude Desktop live (2.4.0).
      Left: Claude Desktop on a Free plan (does it run local MCP servers?), a friend's first rice
      end to end with a free web chat

## Next

- [ ] **The Box's guarantees** (a decision record first): easy and ergonomic management of the WSL
      instances; the best use of an instance alongside Windows; security and reliability
      (hardening, the links between the instances and Windows: `/mnt/c`, Windows programs).
- [ ] **Maintenance over time** → [0019](docs/decisions/0019-maintenance.md),
      [MAINTENANCE.md](docs/MAINTENANCE.md) (accepted, running on `main`). Left: the first pin
      move (test on a copy, hand checklist), then a patch release.
- [ ] **Nakaniwa on WSL, what is left** → [0015](docs/decisions/0015-larp-on-wsl.md),
      [native-audit.md](docs/wsl-gpu/native-audit.md):
      - [ ] the owner's hand test: keyboard (AltGr, dead keys, Super), mouse, resize, F11,
            clipboard, sleep
      - [ ] workspace slide ~78 images/s (Hyprland ~100 distinct images/s, then LZ4 + send);
            ~60 images/s on battery; fluid in Windows' "Balanced" power mode (the owner keeps it)
      - [ ] window pictures of Activities slow on WSL (1–3 s)
      - [ ] touchpad gestures, a 1-hour run
      - [ ] Intel GPUs; a signed installer

## Done lately

- [x] **The look of Nakaniwa itself** ([0022](docs/decisions/0022-one-scene-one-icon-family.md), 2026-12-27): one scene, a
      vector logo and one icon family for the desktop, the start screen, Nakaniwa Setup and GitHub.
- [x] **The base desktop with Ubuntu's ergonomics** ([0018](docs/decisions/0018-ubuntu-ergonomics.md)):
      dock and taskbar, Activities, apps grid, quick settings, Settings app (Region & Language,
      Appearance…), GNOME's Alt+Tab, date menu with notifications, search; final audit "go"
      (2026-12-06). Ghostty is the terminal (~32 ms), foot the fallback
      ([0016](docs/decisions/0016-ghostty-on-wsl.md)); 3D apps on the dedicated GPU (`prime-run`).
- [x] **Nakaniwa as a Box** ([0017](docs/decisions/0017-box-and-extensions.md), steps 1–8, 2026-12-06):
      `box/`, `distros/arch/`, `extensions/ricing/`; look engine without the rice engine; `naka`
      (list, check, backup, update, restore, install, move, report, ext, uninstall), `box.json`;
      extension contract; one-click installer. Ubuntu 26.04 and Debian: set aside by the owner.
- [x] **Installer**: `Nakaniwa-Setup.exe` in each release ([0020](docs/decisions/0020-graphical-installer.md),
      2.2.0), detailed steps and log (2.3.0), EN/FR and optional backup (2.4.0); Nakaniwa on another
      disk (2.1.0); friendlier failures (WSL 3.0.5, virtualization, `naka report`, 2.1.x).
- [x] **English and French** everywhere ([0021](docs/decisions/0021-french-and-english.md), 2.4.0).
- [x] **README** rewritten (2026-12-06, 2.0.0; FAQ and French mirror), refreshed 2026-12-20 for 2.4.2.
- [x] **Hyprland on the GPU in WSL** ([0014](docs/decisions/0014-hyprland-gpu-in-wsl.md),
      [`docs/wsl-gpu/`](docs/wsl-gpu/)): headless on d3d12 with a patched aquamarine, Nakaniwa's own
      vsock viewer; ported to an Arch WSL instance (2026-12-04), then made the main engine,
      then called "LARP" ([0015](docs/decisions/0015-larp-on-wsl.md)).
- [x] Rename the GitHub repository to match the name (`petishorus/larp`; old links keep working).

## Later

- [ ] Rename the GitHub repository `petishorus/nakaniwa`, just before publishing 3.0.0
      ([0024](docs/decisions/0024-nakaniwa.md)).
- [ ] Re-test Hyprland in WSL when WSLg changes (`tools/hyprland/probe4.sh`).
- [x] First official rices, by Nakaniwa: Porcelain, Basalt, Vesper (`rices/`).
- [ ] More official rices from contributors; a gallery page; `rice shot base` (a preview of the
      base look).

## Set aside (decision [0017](docs/decisions/0017-box-and-extensions.md), code in `legacy/`)

LARP Lite on Ubuntu 26.04 ([0011](docs/decisions/0011-ubuntu-26-04.md), superseded); LARP Full
(VM) in the product, with its prototype ([0009](docs/decisions/0009-larp-full-vm.md)) and its
left-over checks (window dropped on an edge, cursor trail); the Caelestia-like rice for Lite
(`mushoku-v2`); sound in the VM; Ubuntu 26.04 and Debian as other distros of the Box.

## Done

See [CHANGELOG.md](CHANGELOG.md) and [docs/HISTORY.md](docs/HISTORY.md).
