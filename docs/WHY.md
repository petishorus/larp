# Why Nakaniwa — what it is for, and the choices behind it

A short read for anyone who wonders why Nakaniwa exists and why it is built the way it is (WSL
rather than containers, Hyprland rather than GNOME, Arch before Ubuntu). Each
point links to the decision record that holds the evidence; this page only gives the reasoning.

## What Nakaniwa is for

Windows is where most people already work. Linux desktops are where the best-looking, most
efficient and most configurable desktops are made ("rices"). Nakaniwa puts a **clean, fast Linux
desktop one click away from Windows**, in its own window, with nothing to dual-boot and no
virtual machine to manage:

- a **Box** on top of WSL that creates and looks after its own Linux instances (updates with a
  backup first, a way back, never touching the user's other distros);
- a **default distro, Arch**, that opens on a desktop ready for real work, with the
  "Jade & Tide" look ([0012](decisions/0012-visual-identity.md));
- **extensions**, the first one being **Ricing**: change the whole look with one command, alone
  or with an AI, and share it ([0017](decisions/0017-box-and-extensions.md)).

The default desktop has to be good enough to work in every day. The ricing is on top, not instead.

## GNOME or Hyprland?

GNOME (Ubuntu's desktop) and Hyprland are both Wayland compositors: the program that owns the
screen, places the windows and draws the effects. They are built on opposite ideas.

| | GNOME | Hyprland |
|---|---|---|
| Idea | a complete desktop, ready as installed; windows are moved by hand | windows tile themselves (side by side, no overlap); floating windows are possible too |
| Daily use | easy with the mouse, discoverable | driven mostly from the keyboard; one rule per app (where it opens, its size, its desktop); very efficient for code and several screens |
| Weight | many services (shell in JavaScript, settings daemons, indexer, online accounts…) | one compositor; a bar, a launcher and a notifier are added only if wanted |
| Configuration | mostly through a settings app; deep changes need extensions that break at each GNOME release | **everything is text files** (Lua since 0.55), so a setup can be versioned, diffed, shared and re-applied: the very thing a rice is |
| Effects | sober by design | blur, rounded corners, shadows, animation curves, shaders, all configurable |
| **Under WSL** | would need its own headless GPU path through mutter; nothing done, nothing guaranteed | **done and measured**: Hyprland on the GPU through d3d12, its own window (`Nakaniwa.exe`), low latency ([0014](decisions/0014-hyprland-gpu-in-wsl.md), [0015](decisions/0015-larp-on-wsl.md), [native audit](wsl-gpu/native-audit.md)) |
| Weak spot | — | less "finished" out of the box (system settings, integrations), and it moves fast between versions |

**The deciding point is WSL.** The whole chain that makes Nakaniwa feel native (GPU through d3d12,
the patched aquamarine, naka-stream, the window, reconnection, clipboard) is built around a
headless Hyprland. GNOME Shell would mean starting that chain again, with no guarantee it can
work. Hyprland's weak spot is exactly what the Box and the base desktop fill: settings, a control
center, a clean default look, pinned versions so an update cannot break the desktop.

## Ubuntu's ergonomics, without GNOME

Ubuntu's desktop is a good model for a default: sober, readable, known by many people, made to
work in. So Nakaniwa **reproduces its ergonomics in Hyprland** instead of running GNOME:

- a dock on the left with the pinned apps and the open windows;
- a sober top bar with the clock in the middle and quick settings on the right;
- an "Activities" overview showing the windows and the desktops, and a grid of apps;
- Ubuntu's keyboard shortcuts (Super for the overview, Super+A for the apps…), next to
  Hyprland's own.

The user gets the comfort of a known desktop, and keeps Hyprland's speed, effects and text
configuration. The rule for every piece of it: **light, stable, fluid**. Nothing polls in a loop,
idle CPU is measured before and after each change, and a feature that costs smoothness is left
out.

## Arch or Ubuntu 26.04 as the distro?

Both are good distros; the question is which one can run *this* desktop cleanly under WSL today
(checked on 2026-12-05, details in [0017](decisions/0017-box-and-extensions.md)):

| | Arch | Ubuntu 26.04 LTS |
|---|---|---|
| Hyprland | 0.57.2, Lua config, the version Nakaniwa is built and tested on | 0.53.3, old `.conf` format only: the base config and every rice would need a second version |
| Quickshell (control center) | packaged | not packaged |
| Rest of the desktop (Ghostty, foot, waybar, rofi, mako…) | yes | yes |
| Release model | rolling; Nakaniwa pins a whole day of the Arch Linux Archive, so nothing moves until Nakaniwa re-tests and moves the date | fixed release, 5 years of support |
| Cost for Nakaniwa | none: it is what runs today | build and publish its own Hyprland stack (7 libraries + Quickshell) for each pinned version |

**Arch first**, because it runs the desktop as it is, and pinning the archive removes the usual
fear of a rolling release ("an update broke everything"). **Ubuntu 26.04 later**, as a second
distro of the Box, once Nakaniwa builds its own Hyprland packages for it: then both distros show the
same desktop and run the same rices.

## WSL or containers?

Containers (Docker, Podman, Microsoft's WSL containers `wslc`) are a natural question: they also
give "a Linux on Windows", from an image anyone can rebuild. For a **desktop you live in**, they
are the wrong tool; for **building and testing** Nakaniwa, they are a good one. Checked on 2026-12-06,
sources below.

| | WSL distro (what Nakaniwa uses) | Container on Windows |
|---|---|---|
| Where it runs | WSL 2's lightweight VM and Linux kernel | **in that same WSL 2 VM** by default: Docker Desktop uses WSL 2 wherever it can [1], Podman's machine is a WSL 2 instance unless Hyper-V is chosen [2], `wslc` is part of WSL [3]. A container adds a layer on top of WSL; it replaces nothing |
| Made for | a long-lived system: you install apps, change settings, keep your files; systemd runs as usual [4] | a disposable process built from an image; Docker's own guide asks for containers that can be stopped, destroyed and rebuilt at any time [5]. Running a whole desktop (systemd, session, many services) goes against that |
| Display and GPU | Nakaniwa's path is built and measured: Hyprland on the GPU through d3d12 (AMD, NVIDIA, Intel), its own window `Nakaniwa.exe` ([0014](decisions/0014-hyprland-gpu-in-wsl.md), [0015](decisions/0015-larp-on-wsl.md)) | everything would have to be passed through again: the display sockets and the GPU device. Docker Desktop's documented GPU support is NVIDIA only, for CUDA workloads [6] |
| Speed | the WSL VM itself | at best the same (same VM, same kernel), with one more layer to manage |
| Safety | no wall between distros and Windows (see below) | namespaces between containers, but the same VM and kernel underneath: not a wall against Windows either |
| Where it wins | the desktop: persistent, integrated, already working | **reproducible images**: build the same system from a recipe, test it from scratch, throw it away |

**So:** the desktop stays a WSL distro, and containers are a tool next to it, not under it. Two
uses fit the Box well ([0017](decisions/0017-box-and-extensions.md)): building the Nakaniwa image
reproducibly from a recipe, and testing rices automatically in a throwaway system (the CI already
runs the rice checks on every pull request). And inside Nakaniwa, Docker, Podman or `wslc` work as
usual for your own projects.

Sources (2026-12-06):
1. Docker, *Docker Desktop WSL 2 backend on Windows* — <https://docs.docker.com/desktop/features/wsl/>
2. Podman Desktop, *Installing on Windows* (WSL 2 by default, Hyper-V as an option) —
   <https://podman-desktop.io/docs/installation/windows-install>
3. Microsoft, *WSL containers now generally available* (2026-09-29) —
   <https://blogs.windows.com/windowsdeveloper/2026/09/29/wsl-containers-now-generally-available/>
4. Microsoft Learn, *Use systemd to manage Linux services with WSL* —
   <https://learn.microsoft.com/windows/wsl/systemd>
5. Docker, *Building best practices*, "Create ephemeral containers" —
   <https://docs.docker.com/build/building/best-practices/>
6. Docker, *GPU support in Docker Desktop for Windows* —
   <https://docs.docker.com/desktop/features/gpu/>

## What Nakaniwa does not promise

All WSL 2 instances share one VM and one kernel, and each can reach Windows. The Box gives
**hygiene and a way back** (its own instances, pinned and checked downloads, backups before each
update), **not isolation** from Windows or between distros. It says so plainly.

## Read more

- What Nakaniwa is for, who it serves, how it compares: [VISION.md](VISION.md)
- The decisions, with the alternatives that lost: [decisions/](decisions/README.md)
- How the project got here: [HISTORY.md](HISTORY.md)
- What is left: [ROADMAP.md](../ROADMAP.md)
