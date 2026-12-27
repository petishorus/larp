# State — latest session notes

Short notes for the next session (Claude Code or a chat): what was just done, what is half done,
what to check first. Replace them at the end of each session (`/session-end`); the long-term
plan is `ROADMAP.md`, the story so far `docs/HISTORY.md`, older notes `git log -p docs/STATE.md`.

## 2026-12-27 — a full check of LARP, on a real installation

**Done** (PR to `next`, branch `claude/project-thread-0b26uq`; it contains the redesign of branch
`claude/project-thread-t6jt96`). Everything was run with the real `LARP-Setup.exe` and `LARP.exe` on
Windows 11, in a Windows profile of its own with an accent in its name (method: `docs/DEVELOPING.md`,
*Test a whole installation*). The defects found and fixed are in `CHANGELOG.md`, *Unreleased*.

- **Tested, works:** a new install, an update with and without a backup, English / French, the start
  screen and its error; the desktop by real clicks and keys (dock, menus, Activities, Alt+Tab, search,
  Settings, file manager, terminal, notifications); Make a rice by hand; the three official rices;
  `larp list / check / report / backup / restore / restore -As / ext / window`; the window reconnects.
- **Fails:** `larp move`, twice: `ERROR_SHARING_VIOLATION`, the instance stays where it was. Only its message
  was corrected; that `wsl --shutdown` is the way out is likely, not tested.
- **Only read:** the CI workflows, the message sent when Windows or WSL is too old.
- **Not tested:** `larp remove`, `larp uninstall`, *Stop* in LARP Setup during an update; Windows 10; a PC without WSL; a real AI account (claude.ai, ChatGPT, Gemini, Claude
  Desktop on a Free plan); sleep and resume; touchpad gestures; an Intel GPU.

**Left to the owner:** upload `docs/social-preview.jpg` in the repository's Settings, *Social preview*
(GitHub has no command for it); merge Dependabot's PR 1 (GitHub Actions, its checks pass).

**Good to know:** window blur does not show in WSL, so the official rices use nearly opaque windows. The
minimize button of a tester (2.4.1) doing nothing is still not explained: their `larp report` first.
