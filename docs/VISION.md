# Nakaniwa — vision

**A managed Linux workstation on top of Windows: clean, stable, reversible, with a real desktop,
installed in one click.**

This page frames what Nakaniwa is for, who it serves, what it is not, how it differs from the tools
that already exist, and where it goes. It can be read as a presentation. The design reasoning
(why Hyprland, why Arch) is in [WHY.md](WHY.md); the architecture is
[decision 0017](decisions/0017-box-and-extensions.md). Facts about WSL and other tools were
checked on 2026-12-05; sources are at the end.

## 1. The problem

WSL 2 made Linux on Windows real: a genuine Linux kernel, the official distros, good file and
network integration, GPU access, and since 2025 an open-source code base [1]. But what a user
gets after `wsl --install` is a **raw terminal**, and everything after that is left to them:

- **No desktop.** WSLg shows single Linux apps; there is no full Linux desktop to work in.
- **No safety net.** A distro is updated by hand; a bad update has no automatic way back.
  Backups (`wsl --export`) exist but nobody runs them before updating.
- **Drift.** Each machine ends up different: packages, versions, settings typed once and
  forgotten. Two developers on the same team rarely have the same Linux.
- **Global, implicit settings.** `.wslconfig` (memory, CPU, networking) applies to every distro
  at once [2]; per-distro behaviour lives in a `wsl.conf` most people never open.
- **Sharp edges.** Instances stop when idle (15 s for a distro, 60 s for the VM by default) [2],
  every distro reaches the Windows files with the user's rights [3], and the defaults are made
  for convenience, not hygiene.

People who want "a proper Linux to work in, next to Windows" today choose between a raw WSL
distro they must look after themselves, a virtual machine (heavy, slow graphics, another OS to
manage), or dual boot (a reboot to switch).

## 2. What Nakaniwa is

Nakaniwa is a **Box** on top of WSL that creates and looks after its own Linux instances, opens them
on a **real desktop in a Windows window**, and accepts **extensions** for what comes next
([0017](decisions/0017-box-and-extensions.md)).

| Layer | Promise |
|---|---|
| **Box** | one-click install; instances it owns and names; pinned, checked downloads; backup before every update and a way back; documented WSL settings; never touches the user's other distros |
| **Desktop** | Hyprland on the GPU in its own window (`Nakaniwa.exe`), a finished default look ("Jade & Tide"), Ubuntu-like ergonomics, measured to stay light and fluid ([WHY.md](WHY.md)) |
| **Distros** | Arch today, pinned to a day of the Arch Linux Archive; Ubuntu 26.04 and Debian later, same desktop |
| **Extensions** | optional and removable; **Ricing** first (change the whole look with one command, alone or with an AI) |

## 3. Why it deserves to exist

1. **It fills a gap nobody fills.** Instance managers manage instances; container tools manage
   containers; none of them gives a working Linux desktop. Nakaniwa is the only one aiming at the
   whole workstation: instances, safety and desktop together (see §6).
2. **Stability by construction, not by luck.** Package versions are pinned; moving them is a
   deliberate, tested step. An update is *backup → update → check*, and `restore` puts the last
   good state back. A rolling distro becomes as calm as an LTS.
3. **Reversible.** Everything Nakaniwa adds is in instances it created. Removing Nakaniwa leaves Windows
   and the user's own distros as they were.
4. **Reproducible.** Same recipe, same versions, same desktop on every PC: a team can share one
   Linux environment instead of describing it in a wiki.
5. **A desktop you can actually work in.** Not a demo: GPU rendering, low latency, clipboard
   and sound with Windows, full screen, and a look that is finished on first start.
6. **Light.** No VM to configure, no second OS to boot: WSL's own VM and kernel, on the GPU.
7. **Honest.** The Box says what it guarantees and what it cannot (§5). That is what makes the
   rest credible.
8. **Open and extensible.** MIT, plain scripts and text configuration, an extension contract
   so features stay optional instead of piling up in the core.
9. **Fun on top.** Ricing turns the desktop into a playground: try looks, build one with an AI,
   share it. It brings people in; the Box keeps them.

## 4. Who it is for

| Who | What they get |
|---|---|
| **Individuals** curious about Linux | a beautiful Linux desktop in one click, with nothing to break and a way back |
| **Developers on Windows** | a stable Linux workstation for code, with a real desktop and Linux tools (and local containers inside it) |
| **Teams and companies** | the same standardised Linux dev environment on every Windows PC: pinned versions, documented settings, backups; a base that fits the controls IT already uses for WSL (Intune, Defender) [3][4] |
| **Ricers and tinkerers** | Hyprland that works under WSL, a rice format, live editing, AI help |

## 5. What Nakaniwa is not

Being clear here is part of the value.

- **Not a security boundary.** All WSL 2 distros run in one VM and share the kernel, network
  namespace, CPU, memory and swap [5]; each one reaches the Windows files with the permissions
  of the Windows user [3]. Microsoft's own WSL security model says WSL is not a sandbox for
  untrusted code, and that turning integration features off is not a security boundary unless
  documented as one [6]. The Box gives **hygiene and a way back**, not isolation. Code you do not
  trust belongs in a real VM.
- **Not per-instance resource isolation.** Memory and CPU limits are global to WSL [2]; Nakaniwa
  cannot give one instance a hard quota.
- **Not containers in the Docker / Kubernetes / LXC sense.** A WSL distro looks like one
  (its own files and processes, exportable as an image) but is a long-lived, mutable workstation
  that shares a lot with its neighbours. For containers, use containers (Docker, Podman, or
  Microsoft's new WSL containers `wslc` [7]), inside or next to Nakaniwa.
- **Not a server platform.** Microsoft states that WSL is primarily a tool for developers and is
  designed for inner-loop development, not production [8]; instances stop when idle [2] and live
  with the Windows session. Services for a company run on servers, VMs or Kubernetes. Nakaniwa is
  where you *develop* them, and can run them locally for that.
- **Not a replacement for an IT management suite.** Nakaniwa does not enforce policy; Intune,
  Defender or Canonical's Landscape do [4][9]. Nakaniwa is designed to sit well under them.

## 6. Other tools, and how Nakaniwa differs

| Tool | What it does | What Nakaniwa adds or does differently |
|---|---|---|
| **WSL itself** (`wsl.exe`, WSL Settings app) | install, export/import, global settings [2] | owned instances, pinned versions, automatic backup before update, a desktop |
| **WSL Manager** (bostrot) [10] | free GUI (GPL-3.0) to install, copy, back up and configure distros, from rootfs or Docker images; Pro tier with AI and dashboard | Nakaniwa is not a generic manager of every distro: it manages *its* instances end to end (versions, safe updates, restore) and gives them a desktop. The two can live side by side |
| **Docker Desktop** [11] | containers and Kubernetes on Windows, WSL 2 backend by default; paid for companies over 250 employees or $10M revenue | containers, not a workstation. Runs fine next to Nakaniwa |
| **Rancher Desktop** [12], **Podman Desktop** [13] | open-source container and Kubernetes desktops | same: container tooling, no Linux desktop |
| **WSL containers (`wslc`)** [7] | Microsoft's built-in Linux containers on Windows (GA 2026-09), with Intune registry allow-lists | the right place for disposable, isolated workloads; Nakaniwa is the long-lived workstation around them |
| **Dev Containers** [14] | an open spec (`devcontainer.json`) for a per-project dev environment in a container | per project and editor-centred; Nakaniwa is the machine-wide environment those projects run in |
| **Ubuntu Pro for WSL + Landscape** [9] | Canonical's tooling to deploy, monitor and secure Ubuntu WSL instances at scale | enterprise management of Ubuntu; Nakaniwa is about the environment itself and its desktop, and is distro-agnostic by design |
| **VM (VMware, Hyper-V, VirtualBox)** | full isolation, any desktop | heavier, separate OS to manage, weaker graphics integration; Nakaniwa trades isolation for lightness |

**In one line:** others manage instances *or* containers; Nakaniwa delivers a **finished, safe Linux
workstation** — instances, updates, way back and desktop — as one product.

## 7. Roadmap: Box first, then extensions

The order matters: a solid base before features
([0017](decisions/0017-box-and-extensions.md), [ROADMAP.md](../ROADMAP.md)).

1. **Box foundations** — the repository reorganised into `box/`, `distros/`, `extensions/`;
   the base look applied without the rice engine.
2. **Box manager** — `naka list / install / update / backup / restore / remove / check`,
   backup before every update, `box.json` listing what Nakaniwa owns.
3. **Extension contract** — `extension.toml` + install/remove/check; Ricing as the reference.
4. **One-click installer** — replaces the tester script; README rewritten around Box +
   extensions.
5. **Hardening** — documented `wsl.conf` per instance (the reason for each option), no service
   listening outside the instance, a `naka check` that reports drift.
6. **More distros** — Ubuntu 26.04 (with a Nakaniwa-built Hyprland stack), then Debian.
7. **More extensions** — candidates: a developer extension (toolchains, local containers with
   Docker/Podman or `wslc`, Dev Containers), a team profile (one shared recipe for a whole team).

## Sources

Checked on 2026-12-05.

1. Microsoft, *The Windows Subsystem for Linux is now open source* (2025-05-19) —
   <https://blogs.windows.com/windowsdeveloper/2025/05/19/the-windows-subsystem-for-linux-is-now-open-source/>
2. Microsoft Learn, *Advanced settings configuration in WSL* (`.wslconfig` is global; memory
   default 50 % of RAM; `instanceIdleTimeout` 15 s, `vmIdleTimeout` 60 s) —
   <https://learn.microsoft.com/windows/wsl/wsl-config>
3. Microsoft Learn, *Enterprise environment: set up WSL for your company* (Windows file access
   with the Windows user's permissions; firewall rules; controlling which distros users can
   access listed as currently unsupported) — <https://learn.microsoft.com/windows/wsl/enterprise>
4. Microsoft Learn, *Intune settings for WSL* — <https://learn.microsoft.com/windows/wsl/intune>
5. Microsoft Learn, *What is WSL?* (shared network namespace, device tree, CPU, kernel, memory,
   swap) — <https://learn.microsoft.com/windows/wsl/about>
6. microsoft/WSL, *SECURITY.md*, section "WSL security model" —
   <https://github.com/microsoft/WSL/blob/master/SECURITY.md>
7. Microsoft, *WSL containers now generally available* (2026-09-29) —
   <https://blogs.windows.com/windowsdeveloper/2026/09/29/wsl-containers-now-generally-available/>
8. Microsoft Learn, *WSL FAQ* ("Who is WSL for?", "Can I use WSL for production scenarios?") —
   <https://learn.microsoft.com/windows/wsl/faq>
9. Canonical, *Ubuntu on WSL documentation* (Ubuntu Pro for WSL, Landscape) —
   <https://ubuntu.com/wsl/docs/latest/>
10. WSL Manager — <https://github.com/bostrot/wsl2-distro-manager>
11. Docker, *Install Docker Desktop on Windows* (backends, licence conditions) —
    <https://docs.docker.com/desktop/setup/install/windows-install/>
12. Rancher Desktop — <https://docs.rancherdesktop.io/>
13. Podman Desktop — <https://podman-desktop.io/>
14. Development Containers specification — <https://containers.dev/>
