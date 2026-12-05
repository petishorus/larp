# LARP — notes for AI assistants (Claude Code, Claude chats, Copilot, Cursor…)

**LARP — Linux Aesthetic Rice Playground**: a Linux desktop one click away from Windows, made to be
riced. **LARP Lite** (released): an XFCE desktop in a dedicated WSL instance (Ubuntu 24.04) in its
own window. **LARP Full** (in progress): Arch + Hyprland 0.57 (Lua config) in a VMware VM, shown in
its own window (`LARP Full.exe`). The look is changed with **rices**.

Start every session here, then read only what the task needs:

| Task | Read |
|---|---|
| Where the project stands, what is left | `ROADMAP.md` (and `docs/STATE.md` for the latest session notes) |
| Code map, dev loop, testing on the VM, pitfalls | `docs/DEVELOPING.md` |
| A rice for LARP Lite | `docs/RICES.md`, template `rices/_template/`, examples `rices/hacker/`, `rices/command-center/` |
| A rice for LARP Full / the base look "Jade & Tide" | `docs/RICES-FULL.md`, `linux/full/base/`, template `rices/_template-full/` |
| Which ricing tools exist for LARP on WSL (installed, available, not on WSL) | `docs/TOOLS.md` |
| Why a design choice | `docs/decisions/` (index in its README), `docs/HISTORY.md` |

## Rules that always apply

- Answer the owner in **French**; code, comments, docs and commit messages in **English**.
- Work on branch `next`. Before every commit: `bash tools/check.sh` (the CI runs the same).
  Publishing = merge `next` into `main` with `--no-ff`, push both — only when the owner asks.
- Windows `.ps1` files: UTF-8 **with BOM** and **CRLF**, PowerShell 5.1, messages in English.
- Never touch the owner's other WSL distros (his personal one is `Ubuntu`); never change the
  GitHub repository's visibility.
- Rices: `python3 linux/ricekit.py check <dir>` must pass; credit every file the author did not
  make, never guess a license; no HoYoverse images, characters or emblems.
- New important design choice → a record in `docs/decisions/` (next number, linked in the index).
- Keep these docs true: when you change how something works, update `docs/DEVELOPING.md`; at the
  end of a session, update `ROADMAP.md` and `docs/STATE.md` (skill `/session-end`).
- Internal names (`WSL-Desktop` distro, `wsl-desktop` folders, `wsld-*`) are kept on purpose
  (record 0010).

## Working with the owner (keep him efficient)

He is new to Claude Code. Remind him, briefly and only when it applies:
- a large or vague task → suggest plan mode (Shift+Tab) before coding;
- a task finished → suggest `/session-end`, then a new session (or `/clear`) for the next one;
- a long session or a change of subject → suggest `/compact` or a new session;
- a trivial task → a lighter model (`/model`) saves his plan;
- a design question → a discussion in the LARP Project of Claude Desktop, then its summary here.
`/guide` shows him the whole routine (in French).

## Driving the desktops

- **LARP Full** (from the owner's Windows PC): `bash tools/vm <command>` drives the VM over SSH —
  `doctor`, `update`, `restart`, `shot`, `state`, `logs`, `run`, `open`, `sh '<cmd>'`. Screenshots
  land in `tools/full-proto/.probe/`; look at them yourself. Details: `docs/DEVELOPING.md`.
- **LARP Lite**: `rice apply/dev/shot/reset` act on the live desktop and refuse to run outside it;
  ask the owner to run them in a terminal inside the LARP Lite window.
- Ask the owner only for what needs a human: judging the look, a mouse gesture, a choice.
