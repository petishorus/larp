# 0001 — Purpose of the project and its name

**Status:** accepted (2026-11-28) · supersedes the name "WSL Desktop" (1.0 – 1.4) · the name superseded by [0024](0024-nakaniwa.md) (2026-12-28)

## Context

The project started as a heavily customised "hacker / cyber" XFCE desktop in WSL, opened when
needed from Windows. Its author keeps Windows as his main system and wants Linux one click away,
practical like Ubuntu but looking however he wants. The goal was clarified along the way:

- not specifically "cyber": a simple, clean, practical Linux desktop **from scratch**, then
  **riced** at will — "to larp with it";
- **reproducible by anyone** (from nothing to the finished desktop) and shared as a clean GitHub
  repository;
- **easy to make and share rices**, including for classmates using Claude, free accounts included;
- eventually **no limits** on rice tools — including GPU-based ones (Hyprland, Quickshell), which
  WSL cannot run (see [0008](0008-hyprland-on-wsl.md)).

Once a virtual machine became part of the plan ([0009](0009-larp-full-vm.md)), "WSL Desktop" no
longer described the project: WSL is one engine, not the point.

## Decision

The project is **LARP — Linux Aesthetic Rice Playground**: a clean, complete tool to make, try,
share and use Linux rices from Windows, with the larping spirit (look the part, have fun with it).

It has two engines under one brand, with the same `rice` command and rice format wherever possible:

- **LARP Lite** — the existing desktop: XFCE on X11 in a dedicated WSL instance. Light, nothing
  else to install, ideal for most rices (eww widgets, picom, GTK themes, tiling WMs).
- **LARP Full** — a virtual machine made to feel like a Windows app, for GPU-based tools
  (Hyprland, Quickshell…). Planned, pending a prototype.

## Alternatives considered

- *Keep "WSL Desktop"*: accurate for Lite only, wrong once a VM engine exists.
- *"Linux-Larping-Rice"*, *larpOS*, *Rice Larp*: "LARP" as an acronym that says exactly what the
  tool is (Linux, aesthetic, rice, playground) won.

## Consequences

- README, docs and visible names change ([0010](0010-visible-and-internal-names.md)); internal
  names stay to avoid breaking installs.
- The GitHub repository can be renamed (GitHub redirects old links and clones).
