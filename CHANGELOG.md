# Changelog

## 1.5.0 — 2026-11-28

**WSL Desktop becomes LARP — Linux Aesthetic Rice Playground**, with two engines: **LARP Lite** (this
desktop, in WSL) and **LARP Full** (a virtual machine for GPU-based tools, in progress). Why: see
[docs/decisions/0001](docs/decisions/0001-purpose-and-name.md).

- **The reasons behind the project, written down**: [docs/decisions/](docs/decisions/README.md) — one
  record per important choice (engine, transport, rice format, sharing, clipboard, widgets, AI
  workflows, Hyprland in WSL, LARP Full, names, Ubuntu 26.04) with context, alternatives and
  evidence; [docs/HISTORY.md](docs/HISTORY.md), the story in order; [ROADMAP.md](ROADMAP.md).
- **Hyprland in WSL investigated**: four probes (`tools/hyprland/`) show why Hyprland and other
  GPU-based tools cannot run properly in WSL (no GPU buffer sharing, placeholder render device,
  Wayland features missing in WSLg; containers inherit the same limits) —
  [0008](docs/decisions/0008-hyprland-on-wsl.md).
- **New name everywhere people see it**: README, banner (`tools/make-banner.py`), docs, window title
  and taskbar name **LARP Lite**, shortcuts **LARP Lite** (the old "WSL Desktop" ones are removed),
  installer and `rice` messages. The Claude Desktop connector is now **larp**: run `rice connect`
  again (it replaces the old `wsl-desktop` entry). Internal names are kept so nothing breaks
  (`WSL-Desktop` distro, `wsl-desktop` folders, `rice`) — [0010](docs/decisions/0010-visible-and-internal-names.md).
- **Visual identity**: the LARP logo — a white "L" whose foot is a pink terminal cursor, with a
  prompt `>`, on the navy → violet → crimson gradient — as the app icon (shortcuts, window, taskbar),
  in the banner and the README (`tools/make-icon.py`, `tools/make-banner.py`).
- **Repository renamed `petishorus/larp`** (GitHub redirects old links and clones; `update.ps1` also
  points existing clones at the new name).
- CONTRIBUTING: a design change comes with a decision record.

## 1.4.0 — 2026-11-25

Rich rices made easy — for everyone, with any AI (free accounts included).

- **eww kit** (`linux/eww-kit/`): ready-made, tested widgets to assemble instead of writing — bar pieces (workspaces, clock, system line, power menu), cards, rings, gauges, big clock, weather, calendar, processes, network, dock and launch cards — all themed by a few `$kit-…` colors. `rice kit <name>` copies / updates it in a rice; reference `KIT.md`.
- **`rice new <name> --widgets`**: a rice that already has a top bar, a dock and desktop cards built from the kit. **`rice new <name> --like <rice>`**: start from a copy of an existing rice (credits kept).
- **`rice connect`: Claude Desktop works on your rices directly.** A local MCP server (`linux/rice-mcp.py`, run through `wsl.exe`, stdlib only) gives any model the tools an assistant with a terminal has: guide (full documentation), list / create rices, list / read / write / delete files (inside the rice only, built-in rices read-only, backups and undo), check, logs, installed themes / icons / fonts / tools, apt lookups, downloads, sha256, kit update. `rice connect` adds it to Claude Desktop's config (Store version too), keeping other servers. It never drives the desktop.
- **`rice ask` / `rice take`: a plain AI chat (claude.ai, any model, free accounts included) can do everything an assistant with file access does.** `ask` copies to the clipboard the answer format, the full documentation (guide, recipes, kit, components, helpers, a complete example rice), what is installed (themes, icons, cursors, fonts, tools), recent `rice apply` and eww errors, every text file of the rice and the check result; `--update` resyncs the same chat, `--file` sends files it asks for. `take` writes and deletes the files of the answer (inside the rice only, never the kit), checks them, flags apt packages that do not exist, says when `rice apply` is needed, and keeps a backup (`--undo`).
- **`rice get <name> <url> <assets/…/>`** downloads an image, font or config into a rice (type and size checked, credits template printed); **`rice sha <url>`** gives the sha256 for `[[download]]`.
- **`rice check` lints eww**: CSS properties GTK3 rejects (which disable the whole `eww.scss`), `#rrggbbaa`, negative margins, labels cut by letter-spacing, window names clashing with CSS classes, unbalanced parentheses, windows of `[eww] open` that do not exist, missing scripts, includes and imports.
- Rice template: a short step-by-step `CLAUDE.md` and **`RECIPES.md`** (palette, wallpapers, a new card, a vertical bar, themes and fonts, prompt, what-I-see → fix table), so smaller models follow exact steps.
- **`rice dev`** shows exactly the windows of `[eww] open` after every save — new, renamed or removed windows included, no restart, no leftover window — and follows changes of that list in `rice.toml`.
- Kit details from the first real tests: the `--widgets` starter hides the XFCE panel and the Plank dock and keeps windows clear of the bar and dock; `kit-clock :vertical true` for side bars; opaque power menu.
- `rice take` and `check` while you work: a missing preview is a note, not a failure (still required to share). `rice take --as <path>` writes a single copied code block; chat answers are read however the app copied them, and damaged ones are refused.
- `rices/command-center`: fixed the issues the new lint found (cut labels, window/class clashes).
- Docs: README "With an AI" (three ways), docs/RICES.md, CLAUDE.md, CONTRIBUTING, `/new-rice`, rice template; `rice` help lists every option.
- Default picom: no shadow or rounded corner on dock / desktop windows (eww bars and cards draw their own).
- `tools/probe-hyprland.sh`: experimental test of Hyprland nested in WSLg, for a throwaway Ubuntu 26.04 instance.

Tested end to end on Windows 11 with Claude Desktop (Sonnet, via `rice connect`) and claude.ai (Sonnet, via `rice ask` / `rice take`).

## 1.3.3 — 2026-11-22

- **Fixed** the Windows screenshot tool (and other apps using the clipboard) could fail while WSL Desktop was open: the clipboard watcher read the Windows clipboard several times a second. It now watches the clipboard's change counter, which needs no access, and reads the text once after each change.

## 1.3.2 — 2026-11-22

- **Fixed** pasting from Windows into the desktop: WSLg sometimes announces the Windows text but hands over an empty one. The clipboard sync now reads the Windows clipboard directly (a small PowerShell watcher); WSLg stays the fallback. Copying from the desktop to Windows is unchanged.

## 1.3.1 — 2026-11-22

- **Fixed** copy and paste with Windows could stop working: the clipboard sync sometimes started before the desktop accepted connections and quit at once, and quit on any hiccup. It now waits for the desktop, survives hiccups, runs once per desktop, and is (re)started with every session.
- `rice dev` reloads eww when it starts (it could show the config of the last apply).
- AI notes: eww labels with letter-spacing need `:show-truncated false`; `eww.scss` is GTK3 CSS (one unsupported property disables the whole file).

## 1.3.0 — 2026-11-22

Your rice in its own GitHub repository, public or private.

- **Private repositories**: `rice install` / `rice update` try without a password, then use the GitHub sign-in of Git for Windows (Git Credential Manager) — friends invited to a private repository install it like a public one. Clearer error with what to do when it fails.
- **`rice export <name> <folder>`**: copies your rice into a folder of its own (typically a clone of its GitHub repository) with a README (preview + install command, filled from the repository) and a `.gitignore`.
- `rice apply/dev --from` remember the folder: `rice shot` copies `preview.jpg` back to it.
- Docs: *Your rice = your GitHub repository* in docs/RICES.md (the recommended way to work and share), README, CONTRIBUTING, rice template `CLAUDE.md`.

## 1.2.2 — 2026-11-22

- **Edit a rice from a Windows folder** (Claude Desktop and other Windows tools cannot open WSL folders): `rice apply <name> --from <folder>` copies it in and applies it; `rice dev <name> --from <folder>` copies every change within a second and shows it live. Windows paths (`C:\…`) accepted. Documented in docs/RICES.md, the README and the rice template's CLAUDE.md.

## 1.2.1 — 2026-11-22

Fixes from a full review, safer for AI assistants, and a new README.

- **Fixed** `rice install <folder>` could delete the rice when the folder was the installed rice itself; the old version is now replaced only once the new copy is complete.
- **Fixed** `rice update` after installing from a relative path (the source is stored as an absolute path).
- **Fixed** `rice info` crashed on a rice with `[eww]` but no `requires`.
- **Fixed** `rice dev`: wallpapers fetched by `[[download]]` are shown; eww windows of the rice are opened (not only the daemon).
- **Safer**: `rice dev` and `rice shot` only run in a terminal inside the desktop. Before, they also ran from VS Code or Windows Terminal (WSLg sets `DISPLAY` everywhere) and could capture or change the wrong screen.
- `rice new` sets `author` from your git name, and explains the order apply → dev → shot → check.
- `tools/check.sh` = the CI: adds ShellCheck, Python syntax and a test of the `rice` commands (new, check, info, install, update, remove, desktop-only guard).
- AI notes (`CLAUDE.md`, rice template, `/new-rice`): never run `rice apply/dev/shot` for the user; `command-center` as the widget example.
- Sharing: CONTRIBUTING starts with the simplest path (your own repository + a *Propose a rice* issue); a fork pull request is the option.
- README: new banner, showcase of the rices, *Get started* and *Make your own rice* sections; better `base` preview.

## 1.2.0 — 2026-11-22

Rices become easy to make, share and install.

- **Rice format v2**: a folder with `rice.toml` (description and settings), `preview.jpg`, optional `assets/` and `apply.sh`. Old rices (apply.sh only) still work.
- **New commands**: `rice install <owner/repo | link | folder>` (checked, shows what it installs, asks first), `rice update`, `rice remove`, `rice info`, `rice shot` (preview), `rice check`.
- **Big files** declared as `[[download]]` with a sha256: fetched at apply time, verified, cached — never committed.
- **Window colors** set by the rice (`[window]`).
- **Gallery** of rices in the README, generated from `rices/*/rice.toml`.
- **Live mode** `rice dev <name>`: every saved change (rice.toml, eww widgets, wallpaper, CSS, picom) shows at once, without restarting the desktop.
- **Components** a rice can require: `eww` (widgets, built automatically), `bspwm`, `i3`, `polybar`, `rofi`, `dunst`, `conky`, `feh`.
- **New rice `command-center`**: red tactical dashboard made with eww (top bar, giant clock, telemetry, launch cards, system panel).
- **AI-friendly**: `CLAUDE.md` / `AGENTS.md`, a `CLAUDE.md` in every new rice, Claude Code `/new-rice` command, `rice edit`.
- **Contributing**: guide `docs/RICES.md`, `CONTRIBUTING.md`, pull request and issue templates, CI checks every rice and the gallery.

## 1.1.0 — 2026-11-22

The desktop now opens through **WSLg** by default: smooth, sharp, in a clean window.

- **WSLg transport (default)**: the desktop runs in Xephyr, inside a window shown by WSLg. Much smoother than Remote Desktop, which stays available (`-Transport rdp`, Start menu entry).
- **Own window**: slim dark title bar with icon, minimize / full screen / close; move by the bar, resize by the edges; size and position remembered.
- **Full screen**: bar button, double-click, or `Ctrl`+`Alt`+`F`; mouse at the top shows an *Exit full screen* button.
- **Sharp on scaled screens**: optional WSLg setting offered by the installer (`-Sharp` / `-NoSharp`), detected automatically by the desktop.
- **Clipboard** shared with Windows (text); `Ctrl`+`V` pastes in the terminal.
- **Taskbar icon**: WSL Desktop's icon instead of the penguin.
- **Dock** follows window size changes.
- **Optional Firefox** inside the desktop (`-Firefox`, or `wsld-firefox`), from Mozilla's packages (Ubuntu's snap works badly in WSL).

## 1.0.0

First version.

- **Default look, macOS-like**: dark WhiteSur theme, slim top bar, centered Plank dock with zoom, window buttons on the left, rounded corners and shadows (picom), custom wallpaper.
- **Desktop**: XFCE in WSL (Ubuntu 24.04), opened from Windows through xrdp (port 3390) in a window, without a login screen.
- **One-command install** (`windows/install.ps1`): WSL, Ubuntu, systemd, Linux user, desktop, "WSL Desktop" icon, automatic login. Scaling and window size detected from Windows.
- **Dedicated instance**: installs into its own `WSL-Desktop` distro; personal distros are never reused or modified without explicit consent.
- **Re-runnable / updates**: the installer detects and keeps what exists (distro, previous install, active rice, window size, saved login). `update.ps1` pulls and reinstalls; `-Quick` skips packages for fast testing; installed version is recorded.
- **Native-looking launcher**: window titled "WSL Desktop" with its own icon, keeps WSL running during the session and releases it on close; reopens the desktop automatically after a rice is applied from inside it.
- **Window / full screen**: `Ctrl`+`Alt`+`F` inside the desktop reconnects in the other mode at the right size (session kept); default chosen with `-Fullscreen` / `-Windowed`, plus Start menu entries.
- **Windows browser integration**: links open in the default Windows browser (`wslview`).
- **Rice system**: `rice` command (`list`, `apply`, `reset`, `current`, `new`, `log`), commented template, managed files cleaned up when switching rices; a rice can also pick its own window manager (`set_session`).
- **Example rice `hacker`**: Tokyonight Green/Black, Kali-style bar, neon glow, Kali-style prompt, fastfetch, rotating matrix wallpapers.
- **Reliability**: interrupted package installs repaired automatically, install stops on package errors, CI checks (shell syntax, ShellCheck, config generation, PowerShell 5.1 parsing) on every push, `tools/check.sh` before committing.
- **Fixes built in**: black screen caused by WSLg (session forced to X11), unused GNOME services disabled, `Alt` shortcuts (usable in windowed mode).
