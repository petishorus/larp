# 0013 — Rices on LARP Full: same format, an `engine`, a protected base

**Status:** accepted (2026-11-29)

## Context

LARP Full runs Arch + Hyprland in a VMware VM shown as a Windows app ([0009](0009-larp-full-vm.md)).
Its look is today a fixed test config written by `tools/full-proto/setup-arch.sh` (Jade & Tide
`hyprland.lua`, waybar, kitty, swaybg), with LARP's own plumbing mixed in: the window size
(`larp-autofit`, `larp-bridge`), the clipboard (`larp-clipboard`), the full screen shortcut, the
keyboard layout (French, hard-coded).

Rices exist for LARP Lite only ([0003](0003-rice-format.md)): XFCE on X11, Ubuntu packages, eww
widgets, the `rice` command and the AI workflows ([0007](0007-working-with-ai.md)). The goal of LARP
Full is the real thing on r/unixporn — Hyprland, Wayland bars and shells — so its rices need
Wayland tools, Arch packages and Hyprland settings, while keeping everything that made Lite rices
easy to make, check, share and work on with any AI.

## Decision (proposed)

**1. One format, one more key.** A LARP Full rice is the same folder (`rice.toml`, `preview.jpg`,
`assets/`, optional `apply.sh`) with `engine = "full"` (missing = `"lite"`, so every existing rice
stays valid). Each engine refuses the other's rices with a clear message. Shared sections keep
their meaning: metadata, `[wallpaper]`, `[terminal]` (kitty instead of xfce4-terminal), `[look]`
(GTK theme, icons, cursor, fonts for Wayland apps), `[window]` (title bar of the LARP Full window on
Windows, sent through `larp-bridge`), `[[download]]`, `[[credits]]`.

**2. What is new for Full:**
- `[packages] pacman = [...]`: official Arch repositories only for now (AUR: unreviewed build
  scripts run as the user, long builds; an allow-list can come later if a rice needs it). Anything
  else: `[[download]]` with sha256, as on Lite. Tools LARP builds itself from their upstream source
  (eww, as on Lite) are components, not packages.
- `[hyprland]`: the common settings, checked and applied live — gaps, border size and colors
  (gradient), rounding, opacity, blur, shadow, an animation preset (`"default"`, `"fast"`,
  `"none"`), the layout, the terminal and the launcher the base shortcuts open.
- `assets/hypr/rice.lua`: everything else, plain Hyprland Lua (binds, rules, curves, autostart of
  the rice's bar and widgets). Loaded after `[hyprland]`.
- `requires` with Wayland components: `waybar`, `eww` (built from its source, Wayland),
  `quickshell`, `rofi`, `fuzzel`, `mako`, `swaync`, `dunst`… one installer each, as on Lite; a
  component also links its config from `assets/<component>/` and starts it, so switching rices
  stops the old bar and starts the new one without a restart.

**3. A protected base.** `~/.config/hypr/hyprland.lua` belongs to LARP: monitor, the LARP helpers,
the full screen and exit shortcuts, the keyboard layout, then it loads the rice. A rice cannot
break the window size, the clipboard or the bridge, and the keyboard layout becomes a user setting
(from Windows at install, `larp settings` later) instead of part of a look.

**4. The same commands, in the VM.** LARP's `linux/` tooling is installed in the guest; `rice`
detects the engine. `rice apply` writes the files and reloads Hyprland, the bar and the wallpaper
(no desktop restart, unlike Lite); `rice dev` reloads on every save; `rice shot` uses `grim`;
`rice check` validates `[hyprland]`, `pacman` names and the Lua syntax. The current test look
becomes the `base` rice of LARP Full.

**5. Editing from Windows.** Rices are edited in a Windows folder (ideally the rice's GitHub clone,
[0004](0004-sharing-rices.md)) shared into the VM: `rice dev <id> --from C:\…` works as on Lite,
through the VMware shared folder instead of `/mnt/c`.

**6. AI.** `rice ask` / `rice take` work unchanged (clipboard through `larp-clipboard`). `rice
connect` registers the same MCP server, started in the VM over SSH with a key made at install
(Windows has an OpenSSH client), the VM address coming from the LARP Full window.

**7. niri later.** Hyprland first; `session = "niri"` with `assets/niri/config.kdl` once Hyprland
rices work end to end.

## Evidence (in the VM, `tools/full-proto/verify-rices.sh`, 2026-11-29)

| Question | Result |
|---|---|
| Can the base load the rice's Lua? | `require` works, also with an absolute path outside `~/.config/hypr` (the rice folder) |
| Live editing | Hyprland reloads by itself when the main file or a required file is saved; `hyprctl reload` also works |
| A broken rice | a syntax error drops that module only, Hyprland keeps running with the base; `pcall(require, …)` contains runtime errors |
| Lua version | Hyprland 0.57.2 links Lua 5.5; `luac` (package `lua` 5.5) checks syntax in `rice check` |
| Components in the official repositories | waybar, quickshell 0.3.2, rofi 2.1 (Wayland), fuzzel, wofi, mako, swaync, dunst, hyprpaper, swaybg, awww, hyprlock, hypridle, grim, slurp, jq, inotify-tools, kitty, foot, alacritty, ghostty, nwg-look, papirus-icon-theme, gtk-layer-shell, rust (with cargo) |
| Not in them | eww (AUR only): built by LARP from its source, as on Lite |
| Screenshots | `grim` works in the VM (2264×1344) |
| SSH from Windows | `ssh.exe` and `ssh-keygen.exe` are built in; non-interactive (`BatchMode`) reaches the VM |

Choices of the owner: Hyprland first, niri later; official packages only, AUR possible later;
`rice connect` over SSH.

## Alternatives considered

- *A separate format for Full* (dotfiles folder, no `rice.toml`): loses checks, credits, downloads,
  the gallery and the AI tooling, and splits the community in two.
- *Rices that target both engines*: X11 and Wayland tools differ (eww X11 vs Wayland, XFCE vs
  Hyprland); a rice per engine is simpler and honest. Shared pieces (wallpapers, palette) are copied.
- *Rice owns the whole `hyprland.lua`*: simplest, but one rice could break resizing, the
  clipboard and the full screen shortcut, and would hard-code a keyboard layout.
- *AUR packages*: most Hyprland shells are there, but builds take minutes and run unreviewed
  scripts; reconsider with an allow-list if official packages are not enough.

## Consequences

- Existing Lite rices, docs and tools keep working; `ricekit.py` and `rice` grow an engine switch.
- Full rices list `engine = "full"` in the gallery; Lite users do not see them as installable.
