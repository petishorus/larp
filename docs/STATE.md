# State — latest session notes

Short notes for the next session (Claude Code or a chat): what was just done, what is half done,
what to check first. Replace them at the end of each session (`/session-end`); the long-term
plan is `ROADMAP.md`, the story so far `docs/HISTORY.md`, older notes `git log -p docs/STATE.md`.

## 2026-12-28 — LARP becomes Nakaniwa (branch `rename-nakaniwa`)

**Done** ([decision 0024](decisions/0024-nakaniwa.md)): every name, visible and internal; the conversion of an installed
LARP (`box/linux/from-larp.sh` in the instance, `box/windows/from-larp.ps1` on Windows); docs.
The new logo (中庭 on the moon) is in the icons, the menus, the banner and the brand page. The notes of 3.0.0 are written
in `CHANGELOG.md`, and its merges were rehearsed without a conflict.

**Tested on Windows 11** (29 December, in profiles of their own; the owner's LARP untouched), with a LARP 2.6.0 named
`LARP-Arch` and a new `Nakaniwa-Arch`:
- the update (3 min 12), `naka restore` back to LARP (688 files identical), the update again;
- an update made to fail: LARP opens as before, nothing is lost, and running Nakaniwa Setup again finishes it;
- a new install (3 min 37), in French; the look, the rices, `naka check`, `naka report`, `naka uninstall`.

The defects found are fixed (`CHANGELOG.md`). The screenshots, both demos, the rices' previews and
`docs/social-preview.jpg` were taken again; the demo's scripts are now in `tools/demo/`.

**Not tested:** an instance named `LARP-Full-WSL` (the owner's own will be the first), a LARP on another disk, Windows 10,
a PC without WSL. Seen once: Settings › System still empty 4 s after the very first start. In Vesper, after the rail
scrolls, an app's name shows only when the pointer moves.

**Left, each with the owner's OK:**
- merge PR 12 into `next`, rename the GitHub repository `petishorus/nakaniwa` (the links in the docs already use it; never
  create a new `petishorus/larp`: GitHub's redirect would stop), then publish 3.0.0;
- update the owner's own LARP; upload `docs/social-preview.jpg` by hand in the repository's Settings.

## 2026-12-27 — the public repository: history without AI signatures, protections

**Done:** the history of `main`, `next` and the 27 tags was rewritten (same files, dates and messages, only the authors
and `Co-Authored-By` lines changed), so **every commit id changed: a clone made before 16:20 that day must be made
again, never merged or pushed**. The releases kept their files. Full backup on the owner's PC, next to this folder:
`larp-backup-2026-12-27`. Rulesets now protect `main`, `next` (no deletion, no rewrite) and the `v*` tags (never moved);
secret scanning, push protection, Dependabot alerts and security updates are on. New rule: `CLAUDE.md`, *No AI signature*.

## 2026-12-27 — 2.6.0: the look of LARP itself, everywhere

**Done** (PR 8, released as 2.6.0 with the three official rices, the ricing fixes and the full check below), looked at in a throwaway instance in English and in French:
- One scene, a vector logo, one icon family ([decision 0022](decisions/0022-one-scene-one-icon-family.md)): the desktop,
  the LARP menu, Settings, the start screen, LARP Setup, the banner, the social preview, the brand page.
- Every screenshot and both demos taken again with the new look; `looks.webp` shows the four looks LARP comes with.
- The page of each release opens with the banner and says what to download (`release.yml`).
- Windows' Start menu shows LARP only ([decision 0023](decisions/0023-start-menu.md), a commit of its own), tried in
  the throwaway instance: 33 entries, then 0, also after a restart and a package installed again; `show` brings them back.

**Left to the owner:** say if the Linux apps stay out of the Start menu (0023).

## 2026-12-27 — a full check of LARP, on a real installation

**Done** (PR to `next`, branch `claude/project-thread-0b26uq`; it contains the redesign of branch
`claude/project-thread-t6jt96`). Everything was run with the real `LARP-Setup.exe` and `LARP.exe` on
Windows 11, in a Windows profile of its own with an accent in its name (method: `docs/DEVELOPING.md`,
*Test a whole installation*). The defects found and fixed are in `CHANGELOG.md`, 2.6.0.

- **Tested, works:** a new install, an update with and without a backup, *Stop* in the middle of one, English / French,
  the start screen and its error page (*Retry*, *Close*); the desktop by real clicks and keys (dock, menus, Activities,
  Alt+Tab, search, Settings, file manager, terminal, notifications); Make a rice by hand; the three official rices;
  every `larp` command, `remove` and `uninstall` included; the window reconnects by itself.
- **Tested in part:** `larp move` moves the instance and its backups when WSL does not hold the disk, and refuses
  clearly when other distros run. The `wsl --shutdown` it does otherwise was not run: it would have stopped the owner's.
- **Only read:** the CI workflows, the message sent when Windows or WSL is too old.
- **Not tested:** Windows 10; a PC without WSL; a second real disk; a real AI account (claude.ai, ChatGPT, Gemini,
  Claude Desktop on a Free plan); sleep and resume; touchpad gestures; an Intel GPU.

**Left to the owner:** upload `docs/social-preview.jpg` in the repository's Settings, *Social preview*
(GitHub has no command for it); merge Dependabot's PR 1 (GitHub Actions, its checks pass).

**Good to know:** window blur does not show in WSL, so the official rices use nearly opaque windows. The
minimize button of a tester (2.4.1) doing nothing is still not explained: their `larp report` first.
