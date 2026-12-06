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

## Update — any AI, four ways (2026-12-06)

Goal from the owner: friends must make rices whatever AI they have — Claude Pro or Max, Claude
Free, another free model — and it must be practical. What changed (LARP on WSL, decision 0015):

- **`rice ai [<id>]`** prints the four ways with the exact commands, and the state of the setup
  (Claude Desktop connected to this instance or not, Claude Code installed or not).
- **A. Claude Desktop** (`rice connect`), as before. Whether a free plan may run local MCP servers
  changes with Anthropic's plans: the guide says to try A, then fall back to D.
- **B. Agents in the rice folder**: the notes are now **`AGENTS.md`** (the convention most agents
  read: Copilot, Cursor, Codex…); `CLAUDE.md` only imports it (`@AGENTS.md`), so there is one text.
  `rice edit` / `rice ai <id>` add `AGENTS.md` to rices made before it.
- **C. Any MCP app** (LM Studio, Jan, Cursor, VS Code…): `rice connect --print` prints the server
  entry (`mcpServers`, and VS Code's `servers`) instead of writing one more app's config file.
  Local models: the guide says plainly that small ones handle the tools badly.
- **D. Any chat** — the way most friends will use (free web chats), so it got the most work:
  **`rice chat <id> "<idea>"`** copies a compact first message (a short guide and the rice's main
  files, ~20–35 KB instead of ~80 KB), starts `rice dev`, and watches the Windows clipboard (one
  PowerShell process): each answer the user copies is written and checked at once; what the AI
  asked for (`=== NEED: path | guide | screenshot ===`) or a report of the problems goes back to
  the clipboard, to paste. Keys: s (screenshot of LARP as an image in the clipboard), r, u, a, f, n
  (a message for a new chat when a free chat's memory or limit runs out), q. Answers can change part
  of a file (`=== EDIT: path ===` with SEARCH / REPLACE pairs; matched exactly, then ignoring spaces),
  so they stay short and are not cut by free chats' output limits; an answer cut off is detected
  and nothing broken is written. `rice get` also copies an image of the PC. `rice ask` / `rice take`
  stay for doing it by hand (and `rice ask` names its file, to attach).
- **Parity for chats** (claude.ai Free with Sonnet is the main target): `=== NEED: logs | pacman
  <words> | sha <url> ===` and `=== GET: <https url> -> assets/… ===` give a chat what the MCP tools
  give Claude Desktop (logs, package search, sha256, downloads). The rules forbid artifacts (the
  copy button under a message does not carry them); `rice chat` warns when code is copied without
  the === lines, and suggests a new chat after about 12 answers (free use is counted on what the
  model re-reads). Tested with Sonnet playing the chat: it followed EDIT (8 pairs in one block),
  FILE and NEED at once.
- One guide, [docs/AI-RICING.md](../AI-RICING.md), with a French copy for the owner's friends.
- **Free Claude accounts try Claude Desktop first** (way A): Anthropic lists local tools for the
  free plan; not yet confirmed on a real free account, so claude.ai with `rice chat` stays the
  fallback. The MCP server gained a `screenshot` tool (the model looks at the desktop itself) and
  `download` takes a Windows path. Images: `rice get` / `download` / key **i** of `rice chat`
  (an image copied in the Explorer or a browser) shrink images over 4 MB with ffmpeg (≤ 2560 px,
  JPEG) and tell their size in pixels. A new chat (key **n**, or `rice chat <id>` with no idea)
  carries a short history of what was done, so a chat that ran out of its allowance resumes
  cheaply. Juggling several accounts to stretch free limits is not documented nor helped (it goes
  against the provider's terms): short chats and cheap resumes are the answer instead.

*Not chosen*: a browser extension that pastes into the chat itself (one per browser, and it
would read the user's chats); unified diffs from the chat (models get line numbers and context
wrong far more often than SEARCH / REPLACE); a config writer per MCP app (their files move between versions; a printed entry
works everywhere); an Ollama bridge in LARP (Ollama needs an MCP client anyway, and small models
make poor rices).
