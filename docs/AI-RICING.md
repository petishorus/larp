# Make a rice with your AI

You do not need to know Hyprland, Lua or CSS to make a rice: an AI writes the files, LARP shows
every change at once, and you say what you like. This page works whatever AI you have: Claude Pro
or Max, a free Claude account, ChatGPT, Gemini, Le Chat, an agent in VS Code, a local model.
In French: [AI-RICING.fr.md](AI-RICING.fr.md). The rice format itself: [RICES-FULL.md](RICES-FULL.md).

In a terminal of the LARP instance, `rice ai <id>` prints the short version of this page, with the
state of your setup (is Claude Desktop connected? is Claude Code installed?).

- [Which way is yours?](#which-way-is-yours)
- [Before you start (every way)](#before-you-start-every-way)
- [A. Claude Desktop](#a-claude-desktop)
- [B. An AI agent in a terminal or an editor](#b-an-ai-agent-in-a-terminal-or-an-editor)
- [C. Another MCP app, a local model](#c-another-mcp-app-a-local-model)
- [D. Any chat in a browser](#d-any-chat-in-a-browser)
- [Talking to the AI](#talking-to-the-ai)
- [When something goes wrong](#when-something-goes-wrong)
- [Finish and share](#finish-and-share)

## Which way is yours?

| What you have | Way | What the AI can do |
|---|---|---|
| Claude Pro or Max, Claude Desktop on Windows | **A** (best) | reads, writes and checks your rice itself |
| Claude Pro or Max, you like a terminal | **B** with Claude Code | the same, plus any command you allow |
| VS Code with GitHub Copilot, Cursor, Codex… | **B** | the same, in your editor |
| LM Studio, Jan or another app that speaks MCP, a local model | **C** | the same as A, with the model you chose |
| A free Claude account, ChatGPT, Gemini, Le Chat, DeepSeek… in a browser | **D** | writes files you copy with two commands |

Free Claude account: try **A** first (some plans can run local tools in Claude Desktop, some
cannot). If `larp` does not show in Claude Desktop's connectors, use **D** with claude.ai: same
result, two commands more per step.

All the ways do the same work and follow the same rules; only the copying differs.

## Before you start (every way)

1. Open LARP (the LARP icon on your Desktop), then a terminal in it: **Super+Enter**.
2. Make your rice (an id: lowercase letters, digits and `-`):

   ```bash
   rice new my-rice --like base   # a copy of the default look, Jade & Tide: change it step by step
   # or: rice new my-rice         # the template: waybar, a blue night look, more to rebuild
   rice apply my-rice             # installs what it needs and shows it
   rice dev my-rice               # leave it running: every saved file shows at once
   ```

3. Keep that terminal open while you work. Open a second one (Super+Enter) for the other commands.

Three rules for every AI: it works **only in your rice folder**, it runs `rice check` after each
change, and it **never** runs `rice apply`, `rice dev`, `rice shot` or `rice reset` (they act on your
live desktop: you run them). `rice reset` always brings Jade & Tide back.

## A. Claude Desktop

For Claude Pro or Max (and a free account if its plan allows local tools). Install Claude Desktop
from <https://claude.ai/download> and open it once.

1. In a terminal of LARP: `rice connect`. It adds the **larp** tools to Claude Desktop's settings
   (your other settings are kept, a `.bak` copy is made).
2. Quit Claude Desktop **completely** (right-click its icon near the clock › Quit), open it again.
3. In a new chat, **+ › Connectors**: `larp` is listed and on.
4. Say: *"Use larp: make me a rice called my-rice, dark, with soft green accents and a bar at the
   bottom."* Claude reads the guide, edits the files, checks them and asks what you see.

`larp` missing? Settings › Desktop app › Extensions › Local MCP servers shows its state and errors.
Run `rice connect` again after quitting Claude Desktop (it rewrites its file while it runs).
`rice ai` tells you whether Claude Desktop is connected to this LARP.

## B. An AI agent in a terminal or an editor

The agent opens your rice folder, reads its notes (`AGENTS.md`, `CLAUDE.md` for Claude Code, and
`RECIPES.md`: exact steps for the usual requests) and runs `rice check` itself.

**Claude Code** (Claude Pro, Max or Team; not the free plan), inside LARP:

```bash
curl -fsSL https://claude.ai/install.sh | bash     # once (official installer)
cd ~/.config/wsl-desktop/rices/my-rice && claude
```

**VS Code** (with GitHub Copilot, Cline, Continue…) or **Cursor** on Windows: `rice edit my-rice`
opens the folder in VS Code through WSL (install VS Code's *WSL* extension when it asks). Other
agents (Codex, Gemini CLI, Antigravity…): start them in the folder printed by `rice edit my-rice`.

Whatever the agent, start with: *"Read AGENTS.md and RECIPES.md, then make my rice …"*. Let it run
`rice check`, `rice info`, `rice log`, `hyprctl configerrors`; refuse `rice apply/dev/shot/reset`.
Free plans of these tools change often and have monthly limits: check them on their own pages.

## C. Another MCP app, a local model

LARP's tools speak MCP, the standard way to give tools to an AI. Any app that runs local MCP
servers can use them: LM Studio, Jan, Cursor, Windsurf, Cline, VS Code…

1. In a terminal of LARP: `rice connect --print`. It prints the entry to paste in the app's MCP
   settings (`mcpServers` for most apps, `servers` for VS Code), with the right instance and user.
2. Paste it (keep the servers already there), restart the app or its tools.
3. Say: *"Use the larp tools: start with guide, then make me a rice called my-rice, …"*.

**Local models** (Ollama, LM Studio): small ones (7–14 billion parameters) often break files or
forget the rules with tools. Use the biggest model your PC runs well, one that is good at tool use,
and keep steps small. If it struggles, way **D** with a big free chat model gives better rices.
Ollama itself does not speak MCP: use it through an app that does (LM Studio, Jan, Cline…), or use
its chat with way D.

## D. Any chat in a browser

Works with every chat, free or paid: claude.ai, ChatGPT, Gemini, Le Chat, DeepSeek, Copilot… The
chat cannot touch your computer: two commands carry the files.

1. `rice ask my-rice` — copies one message with everything the AI needs (rules, documentation, what
   is installed, recent errors, every file of your rice). Paste it in a **new chat**, replace its last
   line (*"(write it here)"*) by your idea, send.
2. The AI answers with whole files in code blocks. Copy the **whole** answer: the copy button
   **under** the message, not the one on a code block.
3. `rice take my-rice` — writes the files, checks them, says if `rice apply my-rice` is needed. With
   `rice dev` running, the change is already on screen.
4. Tell the chat what you see (or paste a screenshot: Win+Shift+S, then Ctrl+V), and go on.

Good to know:
- **The message is long** (about 40,000 characters). If the chat refuses it, attach the file
  `rice ask` names instead (the paper clip or +), with your idea as the message.
- **Changed files yourself?** `rice ask my-rice --update` and paste it in the same chat.
- **The AI asks for a file** that was not sent (a big one): `rice ask my-rice --file <path>`.
- **You copied only one code block:** `rice take my-rice --as <path of that file>`.
- **Undo the last answer:** `rice take my-rice --undo`.
- **Images:** the AI can find wallpapers and give direct links: `rice get my-rice <url>
  assets/wallpapers/`. Every image needs a `[[credits]]` entry (author, license).
- **Free accounts** have a daily limit and a shorter memory: when the chat gets slow or forgets
  the rules, start a new chat with `rice ask my-rice` (it carries the current files). Chats with
  projects (Claude Projects, ChatGPT Projects, Gemini Gems) can keep the `rice ask` file as a
  project file.

## Talking to the AI

- **Describe a feeling and colors**, not code: *"cosy autumn evening, orange and brown, rounded
  windows, a thin bar at the top with the time in the middle"*. A picture helps a lot: paste a
  screenshot of a rice you like (from r/unixporn…) and say what to keep.
- **One or two changes at a time**, then look. Big rewrites break more.
- **Say what you see**, precisely: *"the bar is too high, the clock overlaps the icons"*.
- Ask for **one thing the base cannot do** at a time: an animation, a widget, a dashboard.
- Paste any line starting with `x` from `rice check` or `rice take`: the AI fixes it.

## When something goes wrong

| What you see | What to do |
|---|---|
| Red text at the top of the screen | a Hyprland settings error: `hyprctl configerrors`, give the AI its output |
| `rice take` refuses a file ("damaged") | the chat broke the format: ask it to resend that file whole, in a code block |
| The bar or a widget does not show | `rice log`, then the logs in `~/.cache/wsl-desktop/full/`: give them to the AI |
| Lost in changes | `rice take my-rice --undo` (chat), or ask the agent to undo; `rice reset` for Jade & Tide |
| The AI invents packages | `pacman -Si <name>`: only official Arch packages work (no AUR) |

## Finish and share

1. Arrange the desktop the way it should be shown, then `rice shot my-rice` (its preview).
2. `rice check my-rice` must print `[ok]`.
3. `rice export my-rice <folder>` copies it to a folder of its own (ideally a clone of a GitHub
   repository of yours); commit and push.
4. Your friends install it with `rice install <your-github-name>/<repository>`.

Every file you did not make yourself needs a `[[credits]]` entry: never guess a license.
