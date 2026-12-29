# Decision records

Why Nakaniwa is built the way it is. Each record keeps the **context**, the **decision**, the
**alternatives** that were considered and why they lost, and the **consequences** — so a choice can
be justified, questioned, or revisited with the facts that led to it.

| # | Decision | Status |
|---|---|---|
| [0001](0001-purpose-and-name.md) | Purpose of the project and its name: LARP — Linux Aesthetic Rice Playground | accepted — the name superseded by [0024](0024-nakaniwa.md) |
| [0002](0002-lite-engine-wsl-xephyr-x11.md) | LARP Lite: XFCE on X11, in a dedicated WSL instance, shown by WSLg through Xephyr | accepted — set aside by [0017](0017-box-and-extensions.md) |
| [0003](0003-rice-format.md) | Rice format v2: `rice.toml` first, `apply.sh` for the rest, checked by `rice check` | accepted |
| [0004](0004-sharing-rices.md) | Each rice lives in its own GitHub repository (private allowed) | accepted |
| [0005](0005-clipboard.md) | Clipboard: read Windows directly, watch its change counter | accepted |
| [0006](0006-eww-kit-and-lint.md) | Widgets: a tested eww kit to assemble, and an eww lint in `rice check` | accepted |
| [0007](0007-working-with-ai.md) | Making rices with any AI: `rice connect` (MCP), `rice ask`/`take`, rice `CLAUDE.md` | accepted |
| [0008](0008-hyprland-on-wsl.md) | Hyprland and GPU-based tools cannot run properly in WSL (investigation) | accepted — superseded in part by [0014](0014-hyprland-gpu-in-wsl.md) |
| [0009](0009-larp-full-vm.md) | LARP Full: a VMware virtual machine made to feel like a Windows app | proposed — prototype: niri fluid, Hyprland stalls; no longer the main path ([0015](0015-larp-on-wsl.md)); set aside by [0017](0017-box-and-extensions.md) |
| [0010](0010-visible-and-internal-names.md) | Rename what users see, keep internal names (`wsl-desktop` paths, `rice`) | superseded by [0024](0024-nakaniwa.md) |
| [0011](0011-ubuntu-26-04.md) | Move LARP Lite to Ubuntu 26.04 LTS | superseded by [0017](0017-box-and-extensions.md) |
| [0012](0012-visual-identity.md) | Visual identity "Jade & Tide", drawn from code | accepted |
| [0013](0013-rices-on-larp-full.md) | Rices on LARP Full: same format with `engine = "full"`, a protected Hyprland base, the same commands in the VM | accepted |
| [0014](0014-hyprland-gpu-in-wsl.md) | Hyprland on the GPU in WSL: an experimental second engine for LARP Full rices, no Lite mode, the VM stays | proposed — superseded in part by [0015](0015-larp-on-wsl.md) |
| [0015](0015-larp-on-wsl.md) | LARP runs on WSL: the Hyprland desktop in WSL becomes the main engine, named "LARP", icon on the Desktop | proposed |
| [0016](0016-ghostty-on-wsl.md) | Ghostty on WSL: GTK draws with cairo, no moving shader; foot dressed like Ghostty as a fallback | proposed |
| [0017](0017-box-and-extensions.md) | LARP becomes a Box: a stable base on WSL, Arch as the default distro (Ubuntu later), extensions (Ricing first); LARP Lite and the VM set aside in `legacy/` | accepted |
| [0018](0018-ubuntu-ergonomics.md) | The base desktop takes Ubuntu's ergonomics in Hyprland: a dock that is also the taskbar, Activities, an apps grid, quick settings, Ubuntu's shortcuts | accepted |
| [0019](0019-maintenance.md) | Keeping LARP working: packages pinned in `distros/arch/pins.env`, `larp update` moves instances to the pin, a weekly upstream watch issue, the pin moved on purpose | accepted |
| [0020](0020-graphical-installer.md) | A graphical installer: `LARP-Setup.exe` (one file in each release, LARP inside) and `Install LARP.cmd` open a "Jade & Tide" window over `install.ps1`, which stays the only installer | accepted |
| [0021](0021-french-and-english.md) | LARP in French and in English (one setting: Region & Language; LARP Setup chooses it for a new LARP); lighter backups (`.tar.gz`, caches emptied) that an update can skip | accepted |
| [0022](0022-one-scene-one-icon-family.md) | "Jade & Tide" drawn again: one scene behind the desktop, the start screen, LARP Setup and GitHub, a vector logo, one icon family for LARP's own entries | accepted — its logo replaced by [0024](0024-nakaniwa.md) |
| [0023](0023-start-menu.md) | Windows' Start menu shows LARP, not its 33 Linux apps (`larp-start-menu show` brings them back) | in place, to be confirmed by the owner |
| [0024](0024-nakaniwa.md) | LARP becomes Nakaniwa, everywhere: visible and internal names, instances converted by the update, the old names kept as links for older rices | accepted |

Records before 0024 call the project LARP, its name until 2.6.0.

The story in order is in [docs/HISTORY.md](../HISTORY.md); what comes next in
[ROADMAP.md](../../ROADMAP.md).

New record: copy the structure of an existing one, next number, add it to the table. A record is
not rewritten when a decision changes: a new record supersedes it, and the old one says so.
