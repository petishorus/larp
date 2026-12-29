# Nakaniwa — notes for AI assistants (Claude Code, Claude chats, Copilot, Cursor…)

**Nakaniwa — a Linux garden inside Windows**: a Linux desktop one click away from Windows, made to be
riced. **Nakaniwa** is Arch + Hyprland 0.57 (Lua config) in a WSL instance, on the GPU, shown by
`Nakaniwa.exe` (decision 0015). It is a **Box** (a stable base on WSL that owns its instances: new
installs are named `Nakaniwa-Arch`, the owner's PC still runs `LARP-Full-WSL`, adopted as it is) with
**extensions**, Ricing first (decision 0017). It is installed and updated by `Nakaniwa-Setup.exe`
(decision 0020), speaks English and French (decision 0021), and its look is changed with
**rices**, mostly through the **Make a rice** app. Released versions: `VERSION` and
`CHANGELOG.md`. LARP Lite (XFCE) and LARP Full on a VMware VM are **set aside** in `legacy/`: do
not change them unless the owner asks.

Start every session here, then read only what the task needs:

| Task | Read |
|---|---|
| Where the project stands, what is left | `ROADMAP.md` (and `docs/STATE.md` for the latest session notes) |
| Code map, dev loop, testing on WSL, pitfalls | `docs/DEVELOPING.md` |
| A rice / the base look "Jade & Tide" | `docs/RICES.md`, `box/desktop/base/`, template `rices/_template-full/` |
| The Box, its migration steps | `docs/decisions/0017-box-and-extensions.md` |
| The installer (`Nakaniwa-Setup.exe`, `install.ps1`) and the `naka` command | `docs/DEVELOPING.md` (Nakaniwa on WSL), `docs/decisions/0020-graphical-installer.md` |
| English / French strings (`Theme.t`, `t`, Nakaniwa Setup's `T.S`) | `docs/decisions/0021-french-and-english.md`, `docs/DEVELOPING.md` |
| Make a rice, the AI ways (`rice chat`, MCP, agents) | `docs/AI-RICING.md`, `docs/DEVELOPING.md` (`extensions/ricing/app/`) |
| Which ricing tools exist for Nakaniwa on WSL (installed, available, not on WSL) | `docs/TOOLS.md` |
| Keeping Nakaniwa working over time: the pin, the `upstream` watch, moving the pin, releases | `docs/MAINTENANCE.md` |
| Why a design choice | `docs/decisions/` (index in its README), `docs/HISTORY.md` |

## Rules that always apply

- Answer the owner in **French**; code, comments, docs and commit messages in **English**.
- Work on branch `next`. Before every commit: `bash tools/check.sh` (the CI runs the same).
  Publishing = merge `next` into `main` with `--no-ff`, push both — only when the owner asks.
- **No AI signature on GitHub** (the owner's choice): commits are authored and committed as
  `petishorus <268651385+petishorus@users.noreply.github.com>` (a cloud session sets `git config
  user.name` / `user.email` first), without `Co-Authored-By`, session link or "Generated with";
  the same for pull request and release texts, without a visible "Requested by" line. Name branches
  after the work (`fix-dock-icons`), never `claude/…`: the name stays in the merge commit.
  `tools/check.sh` refuses signed commits. This wins over a tool's default attribution.
- Windows `.ps1` files: UTF-8 **with BOM** and **CRLF**, PowerShell 5.1, messages in English.
- Never touch the owner's other WSL distros (his personal one is `Ubuntu`); never change the
  GitHub repository's visibility.
- Rices: `python3 extensions/ricing/ricekit.py check <dir>` must pass; credit every file the author did not
  make, never guess a license; no HoYoverse images, characters or emblems.
- New important design choice → a record in `docs/decisions/` (next number, linked in the index).
- Keep these docs true: when you change how something works, update `docs/DEVELOPING.md`; at the
  end of a session, update `ROADMAP.md` and `docs/STATE.md` (skill `/session-end`).
- The project was called LARP until 2.6.0 (record 0024). Its old names stay in `legacy/`, the
  records before 0024, `docs/HISTORY.md`, `docs/wsl-gpu/` and the changelog; in the code,
  `box/linux/from-larp.sh` and `box/windows/from-larp.ps1` do the conversion, and a few commented
  lines keep older rices, links and backups working;
  instances made before 3.0.0 keep their WSL name (`LARP-Full-WSL`, `LARP-Arch`).

## Working with the owner (keep him efficient)

Most work now happens in the threads of his Claude project: cloud sessions with this repository,
a branch and a PR to `next` per task, merges and releases only with his written OK; tests that
need his PC go through a Remote Control session there. In Claude Code on his PC, he is still new
to it. Remind him, briefly and only when it applies:
- a large or vague task → suggest plan mode (Shift+Tab) before coding;
- a task finished → suggest `/session-end`, then a new session (or `/clear`) for the next one;
- a long session or a change of subject → suggest `/compact` or a new session;
- a trivial task → a lighter model (`/model`) saves his plan;
- a design question → a discussion in the Nakaniwa Project of Claude Desktop, then its summary here.
`/guide` shows him the whole routine (in French).

## Driving the desktop

- **Nakaniwa** (the owner's instance is `LARP-Full-WSL`; `naka list` shows the Box's instances):
  apply the repository with `wsl -d LARP-Full-WSL -- bash /mnt/c/.../distros/arch/setup-wsl.sh`
  (or `naka update`, which backs up first); look at the desktop with `grim -o NAKA-1` inside the
  instance (details and pitfalls: `docs/DEVELOPING.md`). Never overwrite his installed Nakaniwa with
  unpublished code without his explicit OK: test in a copy (`naka restore -As <name>`) or with
  `NAKA_ROOT` pointing at a scratch folder.
- Ask the owner only for what needs a human: judging the look, a mouse gesture, a choice.
- `legacy/vm/vm` still drives the old VM and `legacy/lite/` holds LARP Lite: set aside, not tested.
