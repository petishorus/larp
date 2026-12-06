# 0017 — LARP becomes a Box: a stable base on WSL, Arch as the default distro, and extensions (Ricing first)

**Status:** accepted (2026-12-05, by the owner; proposed the same day, then revised: Arch only for
now, Ubuntu later; LARP Lite and the VM set aside completely) — builds on
[0015](0015-larp-on-wsl.md); supersedes [0011](0011-ubuntu-26-04.md) (Ubuntu 26.04 becomes a
future distro of the Box instead of LARP Lite's base) and sets aside LARP Lite and the VM
([0002](0002-lite-engine-wsl-xephyr-x11.md), [0009](0009-larp-full-vm.md)), kept in `legacy/`.
Migration: steps 1–3 done (2026-12-05), steps 4, 5 (the Box manager `larp`), 6 (extension contract v0), 7 (one-click installer) and 8 (Ricing without Lite code) done (2026-12-06; step 4: the look engine in
`box/desktop/look/`, `larp-look base`, Ricing installed by `extensions/ricing/install.sh`).

## Context

LARP grew as three products side by side: LARP Lite (XFCE in `WSL-Desktop`, Ubuntu 24.04), LARP
Full (Arch + Hyprland in a VMware VM), and since [0015](0015-larp-on-wsl.md) "LARP": the same
Hyprland desktop in the Arch WSL instance `LARP-Full-WSL`, shown by `LARP.exe`. The repository
still mirrors that history: the main engine lives in `tools/wsl-gpu/` (a "prototype" folder),
its desktop in `linux/full/`, Lite in `windows/` + `linux/`, the VM in `tools/full-proto/`.

The owner wants to look at the project differently:

- a **Box** on top of WSL, secure and stable, that holds several WSL instances of different
  distributions (mainly Arch, Ubuntu, Debian);
- two **default distros**, clean and stable: **Arch** (today's LARP) and **Ubuntu 26.04**, both
  with the "Jade & Tide" look ([0012](0012-visual-identity.md));
- **extensions** added over time; the first one is **Ricing**, which has its own logic (rice
  format, engine, components, MCP, official rices);
- a project others can use: one-click install, updates that do not break, a clear list of what it
  offers.

### What Ubuntu 26.04 offers for the same desktop (checked 2026-12-05 on packages.ubuntu.com)

| Piece | Arch (pinned archive) | Ubuntu 26.04 (`resolute`) | Consequence |
|---|---|---|---|
| Hyprland | 0.57.2, Lua config | **0.53.3** — `.conf` only (Lua arrived in 0.55, `.conf` dropped in 0.57) | the protected base `hyprland.lua` and every `engine = "full"` rice cannot run on the archive's Hyprland |
| aquamarine | built and patched by LARP | 0.10.0 | LARP patches and builds it anyway (d3d12 headless) |
| Quickshell | packaged | **not packaged** (Debian sid has 0.2.1) | the control center (PR 10) needs a build |
| Ghostty / foot | yes | 1.3.0 / 1.25.0 | fine |
| waybar, rofi, hyprpaper, mako, starship, fastfetch | yes | 0.15.0, 2.0.0, 0.8.3, 1.10.0, 1.22.1, 2.57.1 | fine |
| hyprbars | built by `larp-plugins` against the installed Hyprland | same | fine once Hyprland is ours |

So "the same rice on Ubuntu" is feasible only if **LARP ships its own Hyprland 0.57.2 stack for
Ubuntu** (hyprutils, hyprlang, hyprgraphics, hyprcursor, hyprwayland-scanner, aquamarine patched,
Hyprland, Quickshell), the same versions as on Arch. Running the archive's 0.53 would mean a
second rice format ([0014](0014-hyprland-gpu-in-wsl.md) point 1 rejected that for Lite already).

### What the Box can and cannot promise

All WSL 2 instances share one VM and one kernel (Microsoft's), and each one can reach Windows
(`/mnt/c`, running `.exe`). The Box **cannot isolate distros from each other or from Windows** the
way separate VMs would, and must not claim it. What it can promise is stability and hygiene:
instances it owns and names, pinned versions, verified downloads, a backup before every change,
a way back, and never touching the user's other distros.

## Decision

### 1. Three layers

| Layer | What it is | What it owns |
|---|---|---|
| **Box** | the product: a Windows side and a common Linux layer | the instances it creates (create, update, back up, restore, remove), `LARP.exe` (window, larp-stream, clipboard, reconnection), the GPU path (patched aquamarine, `dxg-dmabuf-shim`), the **base desktop** (Hyprland 0.57 + protected `hyprland.lua`, session, menu, windows, "Jade & Tide" look), the extension contract |
| **Distros** | one recipe per distribution, on top of the Box's common layer | bootstrap, pinned package list, how the Hyprland stack is obtained (Arch: archive date; Ubuntu: LARP-built `.deb`s) |
| **Extensions** | optional, installed per instance | their own commands, files and docs; declared in a manifest the Box reads |

The default look is part of the Box: a fresh Arch or Ubuntu instance opens on the same "Jade &
Tide" desktop **without** any extension. **Ricing** is the first extension: the `rice` command,
the rice format ([0003](0003-rice-format.md), [0013](0013-rices-on-larp-full.md)), components,
the MCP server ([0007](0007-working-with-ai.md)), `rice dev/shot/new`, the official rices. It
changes the look; it is not needed to have one.

### 2. LARP Lite and the VM are set aside

Owner's choice (2026-12-05): the project goes fully into the Box on WSL with Arch. **LARP Lite**
(XFCE, `WSL-Desktop`) and **LARP Full on a VMware VM** (`tools/full-proto/`) are set aside
completely: no fixes, no features, no tests in CI beyond what keeps the repository green. Their
code is kept as it is in `legacy/` for the record and for anyone who wants to read it. Their
decision records stay, with a status saying they are set aside. Files they share with the Box
(`linux/ricekit.py`, `linux/rice-mcp.py`, the `rice` command, the rice format) are not
"legacy": they go to `extensions/ricing/`, and their Lite-only branches (engine `lite`, eww kit,
XFCE) are removed later from there, in their own step.

### 3. Distros: Arch now, Ubuntu later

The Box is designed for several distros from the start (the `distros/` layer, `box.json`, the
extension manifest's supported distros), but **Arch is the only default distro for now**
(owner's choice, 2026-12-05). Ubuntu needs a LARP-built Hyprland stack (see Context), a cost to
take on once the Box is stable on Arch.

- **Arch** (the default, the one we have): instance `LARP-Full-WSL` adopted as is (renaming a WSL
  instance means export + import, so existing installs keep the name, as in
  [0010](0010-visible-and-internal-names.md)); new installs are named `LARP-Arch`. Packages stay
  pinned to an Arch Linux Archive day; moving it is a deliberate re-test.
- **Ubuntu 26.04 LTS** (later, not a default yet): instance `LARP-Ubuntu`, Ubuntu's archive for everything
  except the Hyprland stack and Quickshell, which come from LARP-built packages pinned to the same
  versions as Arch. Same base desktop, same rices.
- **Debian**: after Ubuntu, same recipe.
- Each instance gets its own `LARP.exe` window; with Arch alone it is simply "LARP". When a
  second distro arrives, shortcuts become "LARP Arch", "LARP Ubuntu"…, and the default one keeps
  the "LARP" shortcut.

### 4. The desktop: Ubuntu's ergonomics, not GNOME itself

GNOME Shell is not run. Under WSL it would need its own headless GPU path through mutter, with
nothing reused from larp-stream, aquamarine or the rice engine. The base desktop keeps Hyprland
and may take up GNOME/Ubuntu's ergonomics (a dock, an overview of windows and desktops, a sober
top bar, the control center already there) — that layout is a choice for the base look, decided
in its own record after the move, for every distro at once.

### 5. Box rules (stability and security)

- Only instances the Box created or adopted are touched; their list is kept in
  `%LOCALAPPDATA%\LARP\box.json`. The owner's other distros (e.g. `Ubuntu`) are never touched.
- Every download is pinned and checked (sha256 or the distro's signatures).
- `update` = back up (`wsl --export`) → update → check → keep the backup until the next good
  update; `restore` puts the last good state back.
- Each instance's `wsl.conf` options (interop, automount, systemd) are set by the Box and
  documented, with the reason for each; no service listens outside the instance.
- An extension declares what it installs and must remove cleanly; `larp check` runs the Box's
  checks plus each extension's.

### 6. Extension contract (v0)

A folder `extensions/<name>/` with `extension.toml` (name, version, supported distros, Box
version, dependencies) and three entry points: `install.sh`, `remove.sh`, `check.sh`, run inside
an instance. The Ricing extension is the reference; the contract is kept minimal until a second
extension exists.

### 7. Target layout of the repository

```
box/
  windows/          LARP.exe (LarpView.cs, LarpFull.cs window), the Box installer and manager
  linux/            common layer: larp-stream, dxg-dmabuf-shim, aquamarine patch, bridge, session
  desktop/          base desktop: hyprland.lua, session/run/menu/windows/edges, plugins, base look
distros/
  arch/             bootstrap-root.sh, setup.sh, packages (archive date)
  (ubuntu-26.04/)   later: bootstrap, setup.sh, packages, recipe of the LARP-built Hyprland stack
extensions/
  ricing/           rice engine (rice-full.sh, lib.sh, dev.sh, ricekit.py, rice-mcp.py), components,
                    templates, official rices, docs (RICES-FULL.md)
legacy/
  lite/             LARP Lite (windows/*.ps1, linux/install.sh, XFCE rices), set aside
  vm/               tools/full-proto, set aside
docs/               box/, distros/, extensions/, decisions/, wsl-gpu/ (studies)
tools/              development only (check.sh, vm, probes)
```

### What becomes of the existing parts

| Today | Becomes |
|---|---|
| `tools/wsl-gpu/` (larp-stream, shim, patch, viewer, install-wsl.ps1) | `box/linux/`, `box/windows/`; `setup-wsl.sh` / `bootstrap-root.sh` → `distros/arch/` |
| `linux/full/` minus the rice engine | `box/desktop/` |
| `linux/full/base/` ("Jade & Tide") | `box/desktop/base/` — applied by the Box, still a valid rice for the engine |
| `linux/full/rice-full.sh`, `lib.sh`, `dev.sh`, `components/`, `linux/ricekit.py`, `linux/rice-mcp.py`, `rices/_template-full/` | `extensions/ricing/` |
| LARP Lite (`windows/`, `linux/*` XFCE, Lite rices) | `legacy/lite/`, set aside: kept as is, not maintained |
| LARP Full VM (`tools/full-proto/`) | `legacy/vm/`, set aside: kept as is, not maintained |
| [0011](0011-ubuntu-26-04.md) (Lite on 26.04) | superseded: Ubuntu 26.04 arrives later as a Box distro |
| `docs/wsl-gpu/` | stays (studies and measures) |

## Migration, in order

Each step is its own PR to `next`, with `tools/check.sh` green and the desktop re-applied in
`LARP-Full-WSL` before the next one.

1. **Accept this record** (owner). Sync `next` with `main` first (PR 10 went straight to `main`).
2. **Lite and VM to `legacy/`** (`legacy/lite/`, `legacy/vm/`): pure moves, shared files left
   in place for step 3; `check.sh` and CI stop checking `legacy/` beyond syntax; README and
   `CLAUDE.md` describe only LARP on WSL; records 0002, 0009, 0011 marked set aside or superseded.
3. **Pure moves, no behaviour change**: `tools/wsl-gpu` → `box/` + `distros/arch/`, `linux/full`
   → `box/desktop/` + `extensions/ricing/`, shared rice tooling (`ricekit.py`, `rice-mcp.py`,
   `rice`) → `extensions/ricing/`; every path in scripts, `check.sh`, CI, `CLAUDE.md`,
   `DEVELOPING.md` updated. Test: `setup.sh` re-run in `LARP-Full-WSL`, `rice apply base`,
   `LARP.exe` rebuilt.
4. **Split the base look from the rice engine**: the Box applies "Jade & Tide" without the
   `rice` command installed; the Ricing extension adds it. Test: an instance without the
   extension opens on the same desktop. Done: the look engine (`look.sh`, `lookkit.py`,
   components) moved to `box/desktop/look/`, `larp-look base` applies the base,
   `extensions/ricing/install.sh` / `remove.sh` add or take away `rice`, `LARP_EXTENSIONS=""`
   in setup-wsl.sh gives the Box alone; `tools/check.sh` applies the base from a copy of LARP
   without `extensions/`.
5. **Box manager v0** (Windows): `larp list / install / update / backup / restore / remove /
   check`, `box.json`, backup before update. Arch only. Done (2026-12-06):
   `box/windows/larp.ps1` (+ `larp.cmd` on the user's PATH), `box/linux/health.sh`. Backups are
   `wsl --export` tars, not `.vhdx` (the WSL VM keeps a stopped instance's disk attached until
   `wsl --shutdown`, which would stop the owner's other distros); one good backup kept at rest,
   two during an update; `update` re-applies the repository as it is (no download before the
   installer of step 7).
6. **Extension contract v0**: `extension.toml` + install/remove/check, Ricing as the first one.
   Done (2026-12-06): `box/linux/larp-ext.py` (`larp-ext` in the instance; `larp ext` on
   Windows); the manifest carries `contract = 0` rather than a Box version (the Box has no
   release number before step 7), `default` and `provides` (what install puts in `$HOME`, checked
   gone after remove); the installed set is kept across `larp update` (an extension removed stays
   removed), a fresh instance gets the `default` ones.
7. **One-click installer** for the Box (replaces `install-wsl.ps1`), README rewritten around Box
   + extensions, with the list of tools (inventory under way in another thread).
   Done (2026-12-06): `Install LARP.cmd` → `box/windows/install.ps1` (Windows and WSL checks, a
   copy in `%LOCALAPPDATA%\LARP\app` the window and `larp` run from, then `larp install` or
   `larp update`, `larp window`, `larp path`, an entry in Windows' installed apps calling
   `larp uninstall`); new installs are named `LARP-Arch`; each instance has its own window
   ("LARP" for the first one, "LARP <name>" and its own port for the others). No download yet:
   the repository is private, so the installer starts from a release zip or a clone; a web
   bootstrap (a release zip checked by sha256) comes when the repository is public.
8. **Clean the Ricing extension of Lite-only code** (engine `lite`, eww kit, XFCE helpers).
   Done (2026-12-06): one `rice` script (`rice-full.sh` merged in); `engine = "full"` stays required
   and a rice without it is a LARP Lite one, refused by check / apply / install and left out of
   `rice list`, the MCP server and the gallery; `rice kit`, `rice new --widgets`, the XFCE apply,
   `apt`, the X11 screenshot and the VM paths (VMware shared folders, `rice connect` over SSH) are
   gone: `rice connect` uses the WSL route; the MCP server is `larp` (tools `apt`, `kit_update` gone).
9. **Later, once the Box is stable on Arch — Ubuntu 26.04**: build the pinned Hyprland 0.57.2
   stack + Quickshell as `.deb`s in CI (an `ubuntu:26.04` container), published with the
   release; `distros/ubuntu-26.04/`; go / no-go with 0014's criteria (hand test, glmark2, 15 min
   memory, waybar/quickshell/Ghostty/rofi fluid, base rice unchanged). Then Debian, and new
   extensions.

## Alternatives rejected

- **Keep the current layout and only add Ubuntu**: the main engine would stay in a "prototype"
  folder, and Lite, VM and WSL keep mixing in `windows/`, `linux/`, `tools/`.
- **Ubuntu with its archive's Hyprland 0.53**: a second config format and a second rice target
  for the same look.
- **GNOME on Ubuntu, Hyprland on Arch**: two desktops, two looks to maintain, and no GPU path for
  GNOME under WSL.
- **One shared desktop showing apps from every distro** (the Wayland socket shared through
  `/mnt/wsl`, like Distrobox): lighter, and worth a probe later as an extension, but it does not
  give "a clean Ubuntu with its own desktop", which is what the owner asked for.
- **Arch and Ubuntu as defaults from the start**: doubles the testing and adds the Hyprland
  build for Ubuntu before the Box itself is stable; deferred, not dropped.
- **Ricing kept in the core**: the default look would depend on the rice engine, and a user who
  only wants a stable Linux box would carry the playground.

## Consequences

- One product with one name and one window; distros and extensions can be added without touching
  the Box.
- Arch alone keeps the work focused on one distro while the Box takes shape. When Ubuntu comes,
  LARP will build and publish a Hyprland stack for it (CI time, a re-build at each pinned version
  change): the price of one rice format.
- Lite and the VM are no longer maintained. Existing Lite installs keep working as they are;
  `update.ps1` from the new `main` will no longer find its files, which is accepted since Lite
  is set aside (the move is said in the release notes).
- The visible names drop "Lite" and "Full": the product is "LARP".
- The paths change once (step 2): branches open at that time must be rebased; internal names of
  installed instances stay ([0010](0010-visible-and-internal-names.md)).
- Security is described honestly: hygiene and a way back, not isolation.
