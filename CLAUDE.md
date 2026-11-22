# WSL Desktop — notes for AI assistants (Claude, Copilot, Cursor…)

WSL Desktop installs an XFCE desktop in a dedicated WSL instance (Ubuntu 24.04) and opens it from
Windows in its own window (WSLg + Xephyr). Its look is changed with **rices**. Most contributions
are new rices: read the rice section first.

## Making a rice (the usual task)

Full reference: `docs/RICES.md`. Template: `rices/_template/`. Complete example: `rices/hacker/`.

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
- Design: dark/light consistency between GTK theme, terminal palette, `[window]` bar colors and
  wallpaper; readable contrast; works at 100 % and 200 % scaling (`$SCALE`).

Workflow:
```bash
rice new <id>                      # personal rice from the template
rice apply <id>                    # try it (inside the desktop: it closes and reopens)
rice log                           # what the last apply did / errors
rice shot <id>                     # preview, with the rice applied
rice check <id>                    # must print [ok]
# to propose it officially (in a clone of this repo):
cp -r ~/.config/wsl-desktop/rices/<id> rices/ && rm -f rices/<id>/.source rices/<id>/CLAUDE.md
python3 linux/ricekit.py check rices/<id> && python3 linux/ricekit.py gallery
```
You cannot see the desktop: ask the user to run `rice apply` and send a screenshot, then iterate.

## Changing WSL Desktop itself

- `windows/` PowerShell 5.1 (install, update, launcher). Files must be UTF-8 **with BOM** and
  **CRLF**; messages in English.
- `linux/install.sh` base system, `linux/lib.sh` helpers + default look, `linux/rice` command,
  `linux/ricekit.py` rice tooling (stdlib only), `linux/wsld-frame.py` window, `linux/xephyr-session.sh`.
- The installer must stay safe to re-run, and never modify the user's other WSL distros without
  asking.
- Before committing: `bash tools/check.sh` (syntax, encodings, rices, README gallery).
- Test: `.\windows\install.ps1 -Quick` from Windows, then reopen WSL Desktop.
