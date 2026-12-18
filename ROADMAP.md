# Roadmap

What comes next, in order. Each item links to the decision that explains it.

## Now

The owner's order (2026-12-06): rices with any AI first, then the README, then the Box's guarantees.

- [ ] **Rices with any AI** — friends make rices with Claude Pro, Claude Free or another free
      model: `rice ai`, `rice chat` (web chats: the clipboard does the round trips; key i for
      your images, history for new chats), "Make a rice" in the LARP menu, MCP `screenshot`, `rice connect
      --print`, `AGENTS.md`, guide [AI-RICING.md](docs/AI-RICING.md)
      (+ French) → [0007](docs/decisions/0007-working-with-ai.md) (2026-12-06, PR to `next`). Left:
      `rice connect` on a real Claude Desktop (Pro, and Free: does its plan run local MCP servers?),
      a friend's first rice end to end with a free web chat (does the model follow EDIT / NEED?)

- [ ] **LARP as a Box** — a stable base on WSL, Arch as the default distro (Ubuntu 26.04
      later, same "Jade & Tide" desktop), extensions (Ricing first); LARP Lite and the VM set
      aside in `legacy/`. Accepted 2026-12-05 → [0017](docs/decisions/0017-box-and-extensions.md)
      - [x] 1. `next` synced with `main`
      - [x] 2. LARP Lite and the VM moved to `legacy/` (syntax checks only), README and docs about LARP
            on WSL only
      - [x] the vision ([VISION.md](docs/VISION.md)) and the reasoning ([WHY.md](docs/WHY.md))
      - [x] 3. moved to `box/`, `distros/arch/`, `extensions/ricing/` (no behaviour change)
      - [x] 4. base look applied without the rice engine: look engine in `box/desktop/look/`,
            `larp-look base`, Ricing as `extensions/ricing/install.sh` / `remove.sh` (2026-12-06)
      - [x] 5. Box manager v0: `larp list / check / backup / update / restore / install /
            remove`, `box.json`, a backup before every update (2026-12-06)
      - [x] 6. extension contract v0: `extension.toml` + install/remove/check, `larp-ext` in
            the instance, `larp ext` on Windows, Ricing as the first one (2026-12-06)
      - [x] 7. one-click installer: `Install LARP.cmd` (`box/windows/install.ps1`), a copy in
            `%LOCALAPPDATA%\LARP\app`, new installs named `LARP-Arch`, a window per instance,
            `larp uninstall` and an entry in Windows' installed apps (2026-12-06)
            → a graphical installer, `LARP-Setup.exe` in each release
            ([0020](docs/decisions/0020-graphical-installer.md), 2026-12-09); to test on a real
            Windows 10 and 11
      - [x] 8. Lite-only and VM-only code out of the Ricing extension: one `rice` script, a rice
            without `engine = "full"` (LARP Lite) refused (2026-12-06)
            9. Ubuntu 26.04, Debian: set aside by the owner (2026-12-06)
- [ ] **The base desktop with Ubuntu's ergonomics** ([0018](docs/decisions/0018-ubuntu-ergonomics.md)): dock that
      is also the taskbar, Activities, apps grid, sober top bar, Ubuntu's shortcuts, a Settings
      app, desktop right-click menu, apps' own icons, night light; checked against a reference
      Ubuntu 26.04 instance (`LARP-Ubuntu-Ref`) and GNOME 51. Clocks / Characters / Disks added,
      Ghostty's "+" for tabs, windows dropped on a screen edge (now on WSL too, with a preview
      frame), known icons for Ghostty / VS Code / Thunar, an Animations switch; GNOME's Alt+Tab
      with pictures, date menu with the notifications, search of files / settings / sums; no VS
      Code in the base, Disk Usage / Fonts / Logs added; Settings › Region & Language (English
      by default). Final audit 2026-12-06: go, bench back at the reference but for the workspace
      slide (~52 images/s). Left: the owner's hand test, window pictures of Activities slow on
      WSL (1–3 s)
- [ ] **LARP on WSL, the main engine** — the Hyprland desktop of LARP Full in the WSL instance
      `LARP-Full-WSL`, window `LARP.exe` ("LARP" icon on the Desktop), installed by `Install LARP.cmd`
      (`box/windows/install.ps1`). → [0015](docs/decisions/0015-larp-on-wsl.md). Left:
      - [ ] the owner's hand test: keyboard (AltGr, dead keys, Super), mouse, resize, F11,
            clipboard, sleep → list in [native-audit.md](docs/wsl-gpu/native-audit.md)
      - [x] native-feel audit, first pass: XWayland, key repeat, Caps/Num Lock, scale and refresh
            rate per screen, clipboard with Windows (text), reconnection, sound through WSLg
            → [native-audit.md](docs/wsl-gpu/native-audit.md)
      - [x] glitches and latency: incomplete captures fixed, key -> screen 33 ms in Ghostty,
            15 ms in foot, glmark2 117 images/s → [smoothness.md](docs/wsl-gpu/smoothness.md)
      - [x] Ghostty: GTK draws with cairo on WSL (key -> screen ~40 -> ~32 ms), no shader
            animation loop (113 % -> 2 % CPU idle); foot dressed like Ghostty as a fallback
            → [0016](docs/decisions/0016-ghostty-on-wsl.md)
      - [ ] the owner's choice: Ghostty (~32 ms, ligatures, glow) or foot (~15 ms) as the terminal
      - [ ] workspace slide ~78 images/s (Hyprland ~100 distinct images/s, then LZ4 + send); Ghostty
            ~32 ms (its own read-back left: a patched Ghostty); ~60 images/s on battery
      - [x] the Radeon 890M ~64 images/s even on mains (2026-12-06, not LARP's code): 3D programs
            on the RTX 5060 while the desktop stays on the Radeon (`prime-run`, "Launch using
            Discrete Graphics Card", `PrefersNonDefaultGPU`): glmark2 69 -> 105 images/s
            → [native-audit.md](docs/wsl-gpu/native-audit.md)
      - [ ] night light: hyprsunset has no visible effect on WSL (output CTM not in the capture);
            confirm by eye, then drop or replace the control center button → [TOOLS.md](docs/TOOLS.md)
      - [ ] touchpad gestures, a 1-hour run (volume control: done, in the base rice's bar and control center)
      - [x] an installer (0017 step 7); [ ] tests on other machines and GPUs, a public download
- [x] **LARP Full prototype** — VMware Workstation + Arch + Hyprland: fluid (glmark2 ~630), no
      memory leak, LARP Full window (resize, full screen, clipboard, pause / resume in 0.6 s,
      cold start ~21 s). Scripts and steps: `legacy/vm/` (set aside, 0017).
      → [0009](docs/decisions/0009-larp-full-vm.md)
- [x] **LARP Full unattended install** — `legacy/vm/install-full.ps1`: ISO to Hyprland in
      about 3 minutes (tested on a fresh VM, 2026-11-29).

- [ ] **Testers' reports** — a tester (2026-12-18, 2.4.1): terminal in foot mode,
      minimize button, stuck clicks → PR 51; keyboard layouts → PR 43. Left: the owner's hand
      tests, the tester's `larp report` if the minimize button still does nothing.

## Next

- [ ] **README** on GitHub: complete, clean, appealing (screenshots, gallery, the AI ways).
      Rewritten 2026-12-06 (PR to `next`): new screenshots in `docs/screenshots/`, quick start for
      invited friends (private repository: ZIP or clone of `main`, `Install LARP.cmd`), shortcuts,
      *Make a rice* and the four AI ways, `larp` commands, known limits; short `README.fr.md`.
      Then (same day): one name, "LARP" (no more Lite / Full outside `legacy/` and the history),
      `docs/RICES.md`, anonymized screenshots, new banner and brand board, version 2.0.0 and its
      release. Left: the owner's review; a public release once the repository opens.
- [ ] **The Box's guarantees** (a decision record first): easy and ergonomic management of the WSL
      instances; the best use of an instance alongside Windows; security and reliability
      (hardening, the links between the instances and Windows: `/mnt/c`, Windows programs).
- [ ] **Maintenance over time** → [0019](docs/decisions/0019-maintenance.md),
      [MAINTENANCE.md](docs/MAINTENANCE.md): the pin in `distros/arch/pins.env`, `larp update`
      moves instances forward to it, weekly `upstream` workflow + issue, Dependabot, *Broken after
      an update* form, `upstream/pin` prepared by the watch, releases by CI (2026-12-06, accepted,
      on `main`). Left: the first pin move (test on a copy, hand checklist), then a 2.0.1 release.

- [ ] **Rices on LARP Full** — design and engine done ([0013](docs/decisions/0013-rices-on-larp-full.md)):
      `rice` command, components, MCP over SSH, base rice "Jade & Tide" (title bars with
      hyprbars, Windows-like placement, taskbar, desktops, start menu, calendar, terminal with
      starship + fastfetch + shaders, Firefox/GTK/Qt themes). Left:
      - [ ] check on the VM: window dropped on an edge (larp-edges, 32 px zone), cursor trail
      - [x] Jade & Tide as a full daily desktop: everyday apps dressed (VS Code, Neovim, Zathura,
            Loupe, mpv, btop…), new bar (sound, notifications, player), Quickshell control center,
            Ghostty tabs; idle desktop ~10 % -> ~1 % of a core
      - [ ] a LARP taskbar: icon + short title, hidden windows dimmed, grouped by app
      - [ ] test a personal rice end to end: `rice new demo`, `rice apply`, `rice dev`, `rice reset`,
            `connect-claude.ps1` + MCP
      - [ ] `rice shot base` (preview) and `rice check` [ok] for the base
- [x] Rename the GitHub repository to match the name (`petishorus/larp`; old links keep working).

## Later

- [ ] Re-test Hyprland in WSL when WSLg changes (`tools/hyprland/probe4.sh`).
- [x] **Hyprland on the GPU in WSL, study + viewer prototype** (`docs/wsl-gpu/`): headless on
      d3d12 with patched aquamarine, own vsock viewer at 115 images/s, ~22 ms key → screen.
- [ ] **WSL GPU as an experimental second engine for LARP Full rices** — go / no-go, in order:
      owner's hand test of keyboard/mouse; port to an Arch WSL instance with Hyprland 0.57 and
      the base rice unchanged; RTX forced (and another GPU); 1 h without memory growth; waybar,
      quickshell, kitty, rofi fluid. No Lite mode; the VM stays the engine.
      → [0014](docs/decisions/0014-hyprland-gpu-in-wsl.md)
      Port done (2026-12-04): `LARP-Full-WSL`, Hyprland 0.57.2, base rice unchanged, window like
      LARP Full's; RTX, 15 min memory and components checked → [docs/wsl-gpu/full-on-wsl.md](docs/wsl-gpu/full-on-wsl.md).
      Then made the main engine, named "LARP" → [0015](docs/decisions/0015-larp-on-wsl.md)
      (item in "Now").
- [ ] More official rices from contributors; a gallery page.

## Set aside (decision [0017](docs/decisions/0017-box-and-extensions.md), code in `legacy/`)

LARP Lite on Ubuntu 26.04 ([0011](docs/decisions/0011-ubuntu-26-04.md), superseded); LARP Full
(VM) in the product; the Caelestia-like rice for Lite (`mushoku-v2`); sound in the VM.

## Done

See [CHANGELOG.md](CHANGELOG.md) and [docs/HISTORY.md](docs/HISTORY.md).
