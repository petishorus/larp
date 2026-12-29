# History — how Nakaniwa got here

The project in the order things happened, with the reason behind each step. Details of each choice
are in [docs/decisions/](decisions/); every change is in [CHANGELOG.md](../CHANGELOG.md). Each step uses the name
of its time: WSL Desktop, then LARP (step 7), then Nakaniwa (step 14).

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

Other people joined, working with Claude Desktop, which cannot open WSL folders: rices moved to their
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

## 8. A virtual machine, then the GPU in WSL after all (late November – December 4)

LARP Full was built on VMware Workstation: Arch and Hyprland installed unattended in about three
minutes, fluid, in a window that looked like an app, with the same rice format
(`engine = "full"`). → [0009](decisions/0009-larp-full-vm.md), [0013](decisions/0013-rices-on-larp-full.md)

In parallel, the GPU wall of step 6 was taken down: Hyprland runs headless on Mesa's d3d12 driver
with a patched aquamarine, and LARP's own viewer (`LARP.exe`, over vsock) shows it at more than
100 images/s. The whole LARP Full desktop was ported to an Arch WSL instance, unchanged, and became
the main engine, named simply "LARP"; Ghostty was tuned for WSL. No VM to look after any more.
→ [0014](decisions/0014-hyprland-gpu-in-wsl.md), [0015](decisions/0015-larp-on-wsl.md),
[0016](decisions/0016-ghostty-on-wsl.md), [wsl-gpu/](wsl-gpu/)

## 9. A Box with extensions, and Ubuntu's ergonomics (December 5–6)

LARP became a **Box**: a stable base on WSL that creates and owns its instances (Arch first), backs
them up before every update and can put the last good state back, with **extensions** on top
(Ricing first). LARP Lite and the VM were set aside in `legacy/`. The base desktop took Ubuntu's
ergonomics (a dock that is also the taskbar, Activities, an apps grid, quick settings, a Settings
app) so that it is usable every day before any rice.
→ [0017](decisions/0017-box-and-extensions.md), [0018](decisions/0018-ubuntu-ergonomics.md),
[VISION.md](VISION.md), [WHY.md](WHY.md)

## 10. One name: LARP 2.0 (December 6)

Version 2.0.0: one name, "LARP", a one-click installer (`Install LARP.cmd`), rices with any AI for
friends on free plans (`rice chat` with the clipboard, `rice ai`, `rice connect --print`,
[AI-RICING.md](AI-RICING.md)), a new README, and a maintenance policy: packages pinned to one day
of the Arch Linux Archive, a weekly watch of upstream, releases made by CI.
→ [0019](decisions/0019-maintenance.md), [MAINTENANCE.md](MAINTENANCE.md)

## 11. Friends install it (2.0.1 – 2.1.7, December 8–9)

The first installs on other PCs found what one PC could not: Ghostty needs OpenGL 4.3, which some
GPUs do not offer through WSL (`larp-terminal` picks a way that works); a PC with little room on
C: (LARP on another disk, `larp move`); a WSL too old to have the GPU render node (WSL 3.0.5
required); virtualization off in the BIOS (clear steps); `larp report` to see why LARP does not
start; `rice chat` made simpler for newcomers.

## 12. An installer, an app, two languages (2.2 – 2.4, December 9–18)

`LARP-Setup.exe`, a real installer window in each release, over the same `install.ps1`
([0020](decisions/0020-graphical-installer.md)). **Make a rice**, an app pinned to the dock,
guides each AI step by step, with live preview, versions, pictures and credits, and Claude
Desktop's changes shown live. LARP speaks English and French, and backups got lighter and
optional ([0021](decisions/0021-french-and-english.md)). Testers' reports then fixed a keyboard
layout error bar (2.4.1), the terminal in its fallback mode and stuck clicks after hiding a window
(2.4.2).

## 13. Public (2.5 – 2.6, December 26–27)

The keyboard follows Windows' layout, live mode stops flickering, and the repository opens to everyone,
with a README written for someone who knows neither Arch nor ricing. Then the first three official rices
(Porcelain, Basalt, Vesper), a redrawn identity (logo, wallpapers, installer, start screen), and a full
check on a real installation: together, 2.6.0.

## 14. A new name: Nakaniwa (3.0, late December 2026)

"LARP" is a common word and a meme of the moment: once the project was public, nobody could find it by its name. It
became **Nakaniwa** (中庭, the garden inside a Japanese house): Windows is the house, the Linux desktop the garden you
arrange. The acronym went, and every name with it, internal ones included; a new logo writes 中庭 on the moon of the
Jade & Tide scene. An installed LARP is converted by its update, after a backup, and rices made for LARP still apply.
→ [0024](decisions/0024-nakaniwa.md)
