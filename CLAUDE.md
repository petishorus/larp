# LARP — notes for AI assistants (Claude, Copilot, Cursor…)

**LARP — Linux Aesthetic Rice Playground**: a Linux desktop one click away from Windows, made to be
riced. Two engines: **LARP Lite** (available) installs an XFCE desktop in a dedicated WSL instance
(Ubuntu 24.04) and opens it in its own window (WSLg + Xephyr); **LARP Full** (in progress) will be a
VMware VM for GPU-based tools. The look is changed with **rices**. Most contributions are new rices:
read the rice section first.

**Why things are the way they are**: `docs/decisions/` (one record per choice, with alternatives and
evidence), `docs/HISTORY.md`, `ROADMAP.md`. Read the relevant record before changing a design choice;
when you make a new important choice, add a record (next number) and link it in the index. Internal
names (`WSL-Desktop` distro, `wsl-desktop` folders, `wsld-*`) are kept on purpose (record 0010).

## Making a rice (the usual task)

Full reference: `docs/RICES.md`. Template: `rices/_template/`. **LARP Full rices** (Hyprland in the
VM, `engine = "full"`): `docs/RICES-FULL.md`, template `rices/_template-full/`, default look
`linux/full/base/`, engine code `linux/full/` (decision 0013). Examples: `rices/hacker/` (XFCE
panel, theme build, terminal), `rices/command-center/` (eww dashboard + bar, the reference for
"unixporn"-style rices).

A rice is a folder `rices/<id>/` (in this repo) or `~/.config/wsl-desktop/rices/<id>/` (personal):

| File | Role |
|---|---|
| `rice.toml` | required: metadata + declarative settings (`[look]`, `[wallpaper]`, `[window]`, `[terminal]`, `[packages]`, `[[download]]`, `[[credits]]`) |
| `preview.jpg` | required: 16:10/16:9 screenshot ≥ 960 px wide, ≤ 1.5 MB — made by `rice shot <id>` inside the desktop |
| `assets/` | optional: wallpapers, configs (≤ 4 MB per file, ≤ 15 MB per rice) |
| `apply.sh` | optional: bash run after `rice.toml`, for what TOML cannot express |

**Prefer `rice.toml`.** Only write `apply.sh` for things like a custom XFCE panel layout
(`$XF/xfce4-panel.xml`), picom effects, GTK CSS, a prompt (`shell_rc`), building or cloning a theme,
or another window manager (`set_session`). Copy the patterns of `rices/hacker/apply.sh`.

Rules (enforced by `python3 linux/ricekit.py check rices/<id>` and the CI):
- `schema = 2`; `id` = folder name (`[a-z0-9-]`, 2–31 chars); `name`, `version`, `author`,
  `description` (≤ 120 chars), `license` (SPDX) are required.
- Colors are `#rrggbb`; terminal `palette` has exactly 16 colors; `opacity` 0.3–1.
- Packages: Ubuntu 24.04 names only (`[packages] apt`). Check they exist in *noble*.
- Never commit big or third-party binaries: use `[[download]]` with `https` url, `sha256`,
  `dest` under `assets/`, and `license`. Fonts/themes come from packages or their official repo.
- Every image / font / theme not made by the author needs a `[[credits]]` entry (what, author,
  license, source). Do not invent licenses: if unknown, do not use the file.
- `apply.sh` must NOT call `rice_begin` / `rice_end`, must be idempotent (it re-runs on every
  apply), must mark files it creates outside XFCE settings with `managed`, and must not pipe
  downloads into a shell when a checked download is possible.
- Available in `apply.sh`: `apt_install`, `write_xsettings`, `write_xfwm`, `set_wallpaper`,
  `autostart`, `on_first_session`, `shell_rc`, `set_session`, `managed`, `say`, `warn`, and
  `$HERE`, `$RICE_DATA`, `$CFG`, `$XF`, `$BIN`, `$STATE`, `$SCALE` (see `linux/lib.sh`).
- Widgets: prefer the eww kit (`linux/eww-kit/`, copied by `rice kit <id>`, reference `KIT.md`;
  `rice new <id> --widgets` starts from it) and follow `rices/_template/RECIPES.md`.
  `requires = ["eww"]` + `[eww] open = [...]`, config in `assets/eww/` (eww 0.6, X11:
  windows use `:windowtype`, `:stacking`, `:reserve (struts …)`; data via `defpoll` scripts in
  `assets/eww/scripts/`, referenced as `~/.config/eww/scripts/…`). Desktop widgets that must stay
  under the windows: `:windowtype "desktop" :stacking "bg" :wm-ignore false` (wm-ignore true puts
  them ABOVE everything); transparent background: `window { background-color: transparent; }`. Labels styled with CSS
  `letter-spacing` get cut with "…" (GTK measures them without it): give them `:show-truncated false`.
  eww uses GTK3 CSS: one unsupported property (`line-height`, `display`, `gap`, `transform`…) and
  the whole `eww.scss` is ignored (widgets turn unstyled) — check `eww logs`. Other components: see
  `linux/components/README.md`. Wayland-only tools (Hyprland, Quickshell, waybar) do not work here.
- Design: dark/light consistency between GTK theme, terminal palette, `[window]` bar colors and
  wallpaper; readable contrast; works at 100 % and 200 % scaling (`$SCALE`).

How people work with an AI on a rice (the commands do the plumbing, keep them in mind when helping):
- **Claude Desktop + `rice connect`** (best): the `larp` MCP server (`linux/rice-mcp.py`) gives
  any model tools on the user's rices — guide, files, check, logs, installed themes, apt, downloads.
- **Plain chat** (claude.ai, free accounts): `rice ask <id>` copies rules + docs + files to paste,
  `rice take <id>` applies the answer (each file as a FULL copy in a code block between
  `=== FILE: path ===` / `=== END FILE ===`), `--undo` reverts it.
- **Claude Code / an editor in the rice folder**: it reads the rice's `CLAUDE.md` and `RECIPES.md`.

Workflow:
```bash
rice new <id> [--widgets]          # personal rice from the template (--widgets: eww kit layout)
rice apply <id>                    # try it (inside the desktop: it closes and reopens)
rice dev <id>                      # then live mode: every saved file is shown at once
rice log                           # what the last apply did / errors
rice shot <id>                     # preview, with the rice applied
rice check <id>                    # must print [ok]
# to propose it officially (in a clone of this repo):
cp -r ~/.config/wsl-desktop/rices/<id> rices/ && rm -f rices/<id>/{.source,.from,CLAUDE.md,RECIPES.md}
python3 linux/ricekit.py check rices/<id> && python3 linux/ricekit.py gallery
```
**You cannot see the desktop, and you must not drive it.** `rice apply/dev/shot/reset` act on the
user's live desktop and refuse to run outside it (WSLg sets `DISPLAY=:0` in every terminal, the
desktop is another display): ask the user to run them in a terminal inside the LARP Lite window.
You may run `rice check`, `rice info`, `rice log`, `eww logs`, `bash tools/check.sh`. Ask the user
to keep `rice dev <id>` running and describe or screenshot what they see, then iterate in small steps.

## Working on LARP Full (Claude Code on the owner's Windows PC)

The repository on Windows is shared with the LARP Full VM (Arch, Hyprland 0.57 with a **Lua**
config) as `/mnt/hgfs/larp`. Drive the VM over SSH, then look at the result yourself:

```powershell
$vm = "ssh -F $env:LOCALAPPDATA\LARP\ssh_config larp-full"   # key and host made by connect-claude.ps1
ssh -F "$env:LOCALAPPDATA\LARP\ssh_config" larp-full bash /mnt/hgfs/larp/tools/full-proto/vm.sh state
```

`tools/full-proto/vm.sh`: `update` (apply the repo to the VM: setup-arch.sh), `reload`,
`restart` (Hyprland, like Super+M), `shot [name]` (screenshot → `tools/full-proto/.probe/<name>.png`,
read it with your image viewer tool), `run <cmd>` (in the desktop's environment: hyprctl…),
`open <app>`, `state`, `logs`. The loop: edit → `update` (or copy one file) → `reload`/`restart`
→ `open` what you test → `shot` → look → fix. Ask the owner only for what needs a human: judging
the look, a mouse gesture, a choice. The LARP Full window must be open on Windows.

Things learned the hard way (details in `docs/decisions/0013-rices-on-larp-full.md` and the code):
- Hyprland 0.57 is configured in **Lua**: dispatch with `hyprctl dispatch 'hl.dsp.…'`; old-style
  dispatchers (`dispatch workspace 2`, waybar's hyprland/workspaces clicks) are ignored. API
  stubs: `tools/full-proto/.probe/stubs/hl.meta.lua`. An unknown config key or keysym raises an
  on-screen error, even inside pcall when called from a timer (`hl.is_key_down` knows no mouse).
- Title bars: the hyprbars plugin, built by `larp-plugins` (hyprpm fails); `hl.plugin.load` from
  `hyprctl eval` does nothing, `hyprctl plugin load` works. Its clicks never reach binds.
- The end of a window drag is only visible to `larp-edges` (reads the mouse from /dev/input). In
  the VM the pointer stops ~20–30 px before the screen edges.
- Writing files: private-use characters (Nerd Font icons U+E000–F8FF) can get lost in some
  editors' pipelines; write them as escapes (`\ue0b6`) and check with `grep -c`.
- `managed` and other lib.sh helpers must keep their variables `local`.
- Windows `.ps1`: UTF-8 with BOM and CRLF. `bash tools/check.sh` before every commit.

Branches: work on `next`; to publish, merge into `main` with `--no-ff` and push both.
State and what is left: "LARP Full" in `ROADMAP.md`.

## Changing LARP itself

- `windows/` PowerShell 5.1 (install, update, launcher). Files must be UTF-8 **with BOM** and
  **CRLF**; messages in English.
- `linux/install.sh` base system, `linux/lib.sh` helpers + default look, `linux/rice` command,
  `linux/ricekit.py` rice tooling (stdlib only), `linux/wsld-frame.py` window, `linux/xephyr-session.sh`.
- The installer must stay safe to re-run, and never modify the user's other WSL distros without
  asking.
- Before committing: `bash tools/check.sh` (syntax, ShellCheck, Python, encodings, rices, README
  gallery, `rice` command smoke test) — the CI runs the same script.
- The dedicated distro is `WSL-Desktop` on fresh installs; older installs may reuse another one
  (`~/.config/wsl-desktop` exists there). Never touch the user's other distros.
- Test: `.\windows\install.ps1 -Quick` from Windows, then reopen LARP Lite.
