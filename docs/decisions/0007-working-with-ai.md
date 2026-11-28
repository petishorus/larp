# 0007 — Making rices with any AI

**Status:** accepted (1.2 → 1.4, 2026-11-22 → 25)

## Context

Most rices are made with an AI assistant. Users differ:

- **Claude Code** (Pro) in a terminal or editor connected to the WSL instance: can read files and
  run commands;
- **Claude Desktop** on Windows: cannot open WSL folders;
- **free accounts**: often only a chat (claude.ai), no file access, a smaller model (Sonnet).

Requirement from the author: people on a free account must be able to make a **complete** rice end
to end, as far as someone on Pro with Opus — "even if less convenient".

## Decision

Three ways, from the most to the least practical, all doing the same work:

1. **`rice connect`** — a local MCP server (`linux/rice-mcp.py`, stdlib only, started by Claude
   Desktop through `wsl.exe`) gives any model tools on the user's rices: full guide, list / create
   rices, read / write / delete files (inside the rice only, built-in rices read-only, backups and
   undo), check, logs, installed themes / icons / fonts / tools, apt lookups, downloads, sha256,
   kit update. It never drives the desktop. `rice connect` adds it to Claude Desktop's config —
   including the Microsoft Store version's `AppData\Local\Claude-Data\…` file — keeping other
   settings.
2. **`rice ask` / `rice take`** — for a plain chat: `ask` copies the rules, the full documentation,
   what is installed, recent errors and every text file of the rice; `take` applies the answer
   (each file **complete, in a code block**, between `=== FILE: path ===` / `=== END FILE ===`),
   checks it, flags unknown packages, says when `rice apply` is needed, keeps a backup (`--undo`).
   `rice get` downloads images the chat found; `rice sha` hashes downloads.
3. **Rice folder notes** — every rice has a short `CLAUDE.md` and step-by-step `RECIPES.md`.

Common rules for every assistant: never run `rice apply/dev/shot` (they act on the user's live
desktop), work in small steps, `rice check` after each change, ask what the user sees.

## Evidence (end-to-end tests, Windows 11, Sonnet)

| Test | Found and fixed |
|---|---|
| `rice connect` | the Store version reads `Claude-Data\…\claude_desktop_config.json`; Claude Desktop rewrites the file while running (quit it first) |
| Sonnet edits live | ghost eww windows after renaming windows → `rice dev` reopens exactly `[eww] open` |
| Sonnet fixes from a screenshot | worked (vertical clock, card offset) |
| claude.ai `ask`/`take` | files outside code blocks are rewritten by the chat (indentation lost, backticks added) → code blocks required, damaged files refused; markers copied with escapes → tolerant parser; users copy one code block instead of the message → explained, `--as <path>` |

## Alternatives considered

- *Ask users to paste files by hand*: error-prone, loses formatting.
- *Only support Claude Code*: excludes free accounts and Windows-only users.

## Consequences

- Any model on any account can make a complete rice; the plumbing is in the tool, not in the
  model's memory.
