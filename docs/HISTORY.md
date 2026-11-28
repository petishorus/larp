# History — how LARP got here

The project in the order things happened, with the reason behind each step. Details of each choice
are in [docs/decisions/](decisions/); every change is in [CHANGELOG.md](../CHANGELOG.md).

## 1. A Linux desktop one click away (1.0, November 2026)

The starting idea: a customised "hacker / cyber" Linux desktop inside Windows, opened only when
needed, without dual boot and without touching the author's personal WSL distribution. It quickly
became broader: a **clean, complete, practical desktop from scratch, then riced at will** — and
reproducible by anyone from a single command.

Version 1.0: XFCE in a dedicated WSL instance, opened through Remote Desktop (xrdp) in a window, a
macOS-like default look, a re-runnable installer, and a first rice system (`rice apply`), with the
`hacker` rice as example. → [0002](decisions/0002-lite-engine-wsl-xephyr-x11.md)

## 2. Smoother: its own window through WSLg (1.1)

Remote Desktop felt remote. The desktop moved into Xephyr, inside a window drawn from Linux and
shown by WSLg: own title bar, resize, full screen, sharp text, shared clipboard, its own taskbar
icon. Several attempts (moving the WSLg window from Windows, letting WSLg manage it) failed before
the window was drawn and managed entirely from Linux.

## 3. Rices for everyone (1.2 – 1.3)

To let others make and share rices safely, the rice became a folder with a declarative
`rice.toml`, checked by `rice check` and the CI, with live editing (`rice dev`), previews, a
gallery, components (eww, i3, polybar…) and the eww `command-center` rice.
→ [0003](decisions/0003-rice-format.md)

Classmates joined, working with Claude Desktop, which cannot open WSL folders: rices moved to their
owners' own GitHub repositories (private allowed), edited from Windows folders (`--from`).
→ [0004](decisions/0004-sharing-rices.md)

Copy and paste needed three rounds of fixes (sync start, empty text from WSLg, the Windows
Snipping Tool blocked by polling). → [0005](decisions/0005-clipboard.md)

## 4. A first personal rice: Mushoku Tensei

Building a rich, anime-themed rice (navy glass widgets, typographic title, RPG-style status card,
quest board, weather, power menu, lock screen) showed every trap of eww and of layout on a HiDPI
screen. Version 0.8 lives in its own private repository. Inspiration for what comes next: the
Caelestia shell on Hyprland.

## 5. Any AI, any account (1.4)

Goal: someone on a free Claude account with Sonnet must be able to make a complete rice. The traps
met with Mushoku became a **tested eww kit** and an **eww lint**; three ways to work with an AI were
built and tested end to end on Windows with Sonnet: `rice connect` (MCP server for Claude Desktop),
`rice ask` / `rice take` (any chat), and notes in every rice. Five real bugs were found by those
tests and fixed. → [0006](decisions/0006-eww-kit-and-lint.md), [0007](decisions/0007-working-with-ai.md)

## 6. The GPU wall: Hyprland in WSL (November 28)

Hyprland and GPU-based shells allow far richer rices. Four probes in an Ubuntu 26.04 instance
showed why they cannot run properly in WSL: no GPU buffer sharing (dma-buf), a placeholder render
device, missing Wayland features in WSLg, and containers inheriting the same limits. The remaining
hacks only give CPU rendering through VNC. → [0008](decisions/0008-hyprland-on-wsl.md)

## 7. WSL Desktop becomes LARP (1.5)

To have no limits, a second engine is needed: a virtual machine with real 3D acceleration (VMware),
disguised as a Windows app. WSL is no longer the point, so the project becomes **LARP — Linux
Aesthetic Rice Playground**, with **LARP Lite** (WSL, today) and **LARP Full** (VM, prototype
next). → [0001](decisions/0001-purpose-and-name.md), [0009](decisions/0009-larp-full-vm.md),
[0010](decisions/0010-visible-and-internal-names.md)

A worked visual identity followed the same day: **Jade & Tide** — night tide and jade mist joined
by a thread of gold — with a new logo, three wallpapers, the banner and default desktop colors, all
drawn from code. → [0012](decisions/0012-visual-identity.md), [BRAND.md](BRAND.md)
