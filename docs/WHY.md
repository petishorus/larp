# Why LARP — what it is for, and the choices behind it

A short read for anyone who wonders why LARP exists and why it is built the way it is. Each
point links to the decision record that holds the evidence; this page only gives the reasoning.

## What LARP is for

Windows is where most people already work. Linux desktops are where the best-looking, most
efficient and most configurable desktops are made ("rices"). LARP puts a **clean, fast Linux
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
| **Under WSL** | would need its own headless GPU path through mutter; nothing done, nothing guaranteed | **done and measured**: Hyprland on the GPU through d3d12, its own window (`LARP.exe`), low latency ([0014](decisions/0014-hyprland-gpu-in-wsl.md), [0015](decisions/0015-larp-on-wsl.md), [native audit](wsl-gpu/native-audit.md)) |
| Weak spot | — | less "finished" out of the box (system settings, integrations), and it moves fast between versions |

**The deciding point is WSL.** The whole chain that makes LARP feel native (GPU through d3d12,
the patched aquamarine, larp-stream, the window, reconnection, clipboard) is built around a
headless Hyprland. GNOME Shell would mean starting that chain again, with no guarantee it can
work. Hyprland's weak spot is exactly what the Box and the base desktop fill: settings, a control
center, a clean default look, pinned versions so an update cannot break the desktop.

## Ubuntu's ergonomics, without GNOME

Ubuntu's desktop is a good model for a default: sober, readable, known by many people, made to
work in. So LARP **reproduces its ergonomics in Hyprland** instead of running GNOME:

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
| Hyprland | 0.57.2, Lua config, the version LARP is built and tested on | 0.53.3, old `.conf` format only: the base config and every rice would need a second version |
| Quickshell (control center) | packaged | not packaged |
| Rest of the desktop (Ghostty, foot, waybar, rofi, mako…) | yes | yes |
| Release model | rolling; LARP pins a whole day of the Arch Linux Archive, so nothing moves until LARP re-tests and moves the date | fixed release, 5 years of support |
| Cost for LARP | none: it is what runs today | build and publish its own Hyprland stack (7 libraries + Quickshell) for each pinned version |

**Arch first**, because it runs the desktop as it is, and pinning the archive removes the usual
fear of a rolling release ("an update broke everything"). **Ubuntu 26.04 later**, as a second
distro of the Box, once LARP builds its own Hyprland packages for it: then both distros show the
same desktop and run the same rices.

## What LARP does not promise

All WSL 2 instances share one VM and one kernel, and each can reach Windows. The Box gives
**hygiene and a way back** (its own instances, pinned and checked downloads, backups before each
update), **not isolation** from Windows or between distros. It says so plainly.

## Read more

- What LARP is for, who it serves, how it compares: [VISION.md](VISION.md)
- The decisions, with the alternatives that lost: [decisions/](decisions/README.md)
- How the project got here: [HISTORY.md](HISTORY.md)
- What is left: [ROADMAP.md](../ROADMAP.md)
