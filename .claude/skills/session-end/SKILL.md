---
name: session-end
description: End a Nakaniwa work session cleanly so the next session (Claude Code or a chat) can pick up at once - update docs/STATE.md and ROADMAP.md, check, commit. Use when the owner says the session is over, or before /clear after a finished task.
---

# End of session

1. Look at what changed in this session: `git status`, `git log --oneline origin/next..HEAD`, `git diff --stat`.
2. Rewrite `docs/STATE.md` (keep it under ~40 lines, replace the previous notes):
   - date and one-line title of the session;
   - **Done**: what works now, verified or not (say which);
   - **Half done / to check first**: exact files, commands and what the owner must test;
   - **Next**: the next ROADMAP item.
3. Tick or add items in `ROADMAP.md` (only real progress; no history there).
4. If something about how the code works changed, update `docs/DEVELOPING.md` (code map,
   loop, pitfalls) — short and true.
5. `bash tools/check.sh`, then commit on `next` with a clear English message.
6. Ask the owner whether to publish (merge into `main` and push) — do not push without a yes.
7. Tell the owner in French, in 3–5 lines: what is done, what to test, what comes next.
