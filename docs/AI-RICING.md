# Make a rice with your AI

You do not need to know Hyprland, Lua or CSS to make a rice: an AI writes the files, Nakaniwa shows
every change at once, and you say what you like. This page works whatever AI you have: Claude Pro
or Max, a free Claude account, ChatGPT, Gemini, Le Chat, an agent in VS Code, a local model.
In French: [AI-RICING.fr.md](AI-RICING.fr.md). The rice format itself: [RICES.md](RICES.md).

In a terminal of the Nakaniwa instance, `rice ai <id>` prints the short version of this page, with the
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
| A free Claude account | **A** if Claude Desktop shows `nakaniwa`, else **D** with claude.ai | the same as Pro, within the free allowance |
| ChatGPT, Gemini, Le Chat, DeepSeek… in a browser | **D** with `rice chat` | writes files you only have to copy: `rice chat` does the rest |

**Free Claude account: try A first.** Claude Desktop runs local tools like `nakaniwa` on its own,
and Anthropic's pages list local tools for the free plan too (not yet tried by one of us on a free
account: tell us). Then nothing is copied by hand, Claude looks at the desktop itself, and your
own images are one sentence away. If `nakaniwa` does not show in Claude Desktop's connectors, use
**D** with claude.ai: the same result, with one copy per answer.

All the ways do the same work and follow the same rules; only the copying differs.

## Before you start (every way)

**Without typing a command:** in Nakaniwa, click **Make a rice** in the dock on the left (the rice bowl
with a brush; also in the apps grid and the Nakaniwa menu). The app lists your rices with their
previews, in English or French (the EN/FR switch at the bottom left). **New rice**: a name, where
it starts from (a copy of Jade & Tide is the easiest), your idea, **what you use** (Claude Desktop,
claude.ai, ChatGPT, Gemini, Le Chat, an agent, another chat; free accounts work), then **Create and
start**. From then on, the rice's page shows **one next step** in a gold card:
- with a chat in the browser, the chat's page opens on Windows and the app shows the **YOUR TURN**
  box itself (no terminal): paste the first message, copy each whole answer, Nakaniwa writes the files.
  Buttons do the rest: *Copy the message again*, *Screenshot for the AI*, *Apply to my desktop*,
  *Undo the last answer*, *Something is wrong*, *New chat* (when a free chat gets long), *I'm done*;
- with Claude Desktop: *Connect* (once), quit and reopen it, a new chat, Ctrl+V (the first message
  is in the clipboard), then watch your desktop change;
- with an agent: buttons for VS Code, a terminal or the folder, and its first sentence in the
  clipboard.

**Your pictures and fonts** are on the same page: *Choose files…*, *My recent pictures* (the newest
pictures of your Windows Pictures, Downloads and Desktop: click, Add), *Paste a copied picture*
(Ctrl+C on a file in the Explorer, or *Copy image* in a browser), a link, or *Open this folder in
Windows*. Click one to make it the **wallpaper**, **tell the AI** about it (a note in the clipboard),
remove it, or say **where it comes from** (you made it, a free pictures site, a game or a film, you
don't remember): its `[[credits]]` are written for you. A picture copied while a chat runs is offered
at once (*Add to the rice*).

Also there: **Put it on my desktop**, **Live preview**, **Undo the AI's last change**, **versions**
(one is saved before each AI session; restore any of them), **Share it** (preview, check, export to
Documents), name and description, duplicate, delete. **Back to Jade & Tide** is always one click
away. The steps below are the same thing by hand.

1. Open Nakaniwa (the Nakaniwa icon on your Desktop), then a terminal in it: **Super+Enter**.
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

For Claude Pro or Max, and the first thing to try with a free Claude account. Install Claude
Desktop from <https://claude.ai/download>, sign in, and open it once.

1. In a terminal of Nakaniwa: `rice connect`. It adds the **nakaniwa** tools to Claude Desktop's settings
   (your other settings are kept, a `.bak` copy is made).
2. Quit Claude Desktop **completely** (right-click its icon near the clock › Quit), open it again.
3. In a new chat, **+ › Connectors**: `nakaniwa` is listed and on.
4. Say: *"Use nakaniwa: make me a rice called my-rice, dark, with soft green accents and a bar at the
   bottom."* Claude reads the guide, edits the files, checks them, looks at the desktop (its
   `screenshot` tool, when Nakaniwa is open) and asks what you think.
5. Your own images: give their Windows path, *"use C:\Users\me\Pictures\sky.jpg as the
   wallpaper"* (Shift+right-click on the file › Copy as path). Big images are made smaller.

On a free account the allowance runs out sooner: keep a chat to one part of the rice (the colors,
then the bar…), and start a new chat for the next part with *"Use nakaniwa: go on with my-rice, read
its files first"*: the rice is the memory, nothing is lost.

`nakaniwa` missing? Settings › Desktop app › Extensions › Local MCP servers shows its state and errors.
Run `rice connect` again after quitting Claude Desktop (it rewrites its file while it runs).
`rice ai` tells you whether Claude Desktop is connected to this Nakaniwa.

## B. An AI agent in a terminal or an editor

The agent opens your rice folder, reads its notes (`AGENTS.md`, `CLAUDE.md` for Claude Code, and
`RECIPES.md`: exact steps for the usual requests) and runs `rice check` itself.

**Claude Code** (Claude Pro, Max or Team; not the free plan), inside Nakaniwa:

```bash
curl -fsSL https://claude.ai/install.sh | bash     # once (official installer)
cd ~/.config/nakaniwa/rices/my-rice && claude
```

**Claude Code on Windows** (outside Nakaniwa): give it Nakaniwa's tools once, with the line
`rice connect --print` shows (`claude mcp add --scope user nakaniwa -- wsl.exe …`), then in any folder:
*"Use the nakaniwa tools: make me a rice …"*. It works like way A.

**VS Code** (with GitHub Copilot, Cline, Continue…) or **Cursor** on Windows: `rice edit my-rice`
opens the folder in VS Code through WSL (install VS Code's *WSL* extension when it asks). Other
agents (Codex, Gemini CLI, Antigravity…): start them in the folder printed by `rice edit my-rice`.

Whatever the agent, start with: *"Read AGENTS.md and RECIPES.md, then make my rice …"*. Let it run
`rice check`, `rice info`, `rice log`, `hyprctl configerrors`; refuse `rice apply/dev/shot/reset`.
Free plans of these tools change often and have monthly limits: check them on their own pages.

## C. Another MCP app, a local model

Nakaniwa's tools speak MCP, the standard way to give tools to an AI. Any app that runs local MCP
servers can use them: LM Studio, Jan, Cursor, Windsurf, Cline, VS Code…

1. In a terminal of Nakaniwa: `rice connect --print`. It prints the entry to paste in the app's MCP
   settings (`mcpServers` for most apps, `servers` for VS Code), with the right instance and user.
2. Paste it (keep the servers already there), restart the app or its tools.
3. Say: *"Use the nakaniwa tools: start with guide, then make me a rice called my-rice, …"*.

**Local models** (Ollama, LM Studio): small ones (7–14 billion parameters) often break files or
forget the rules with tools. Use the biggest model your PC runs well, one that is good at tool use,
and keep steps small. If it struggles, way **D** with a big free chat model gives better rices.
Ollama itself does not speak MCP: use it through an app that does (LM Studio, Jan, Cline…), or use
its chat with way D.

## D. Any chat in a browser

Works with every chat, free or paid: claude.ai, ChatGPT, Gemini, Le Chat, DeepSeek, Copilot… The
chat cannot touch your computer, so **`rice chat`** does the carrying for you. In a terminal of
Nakaniwa:

```bash
rice chat my-rice "cosy autumn evening, orange and brown, a thin bar at the top"
```

Or, without typing anything: **Make a rice** (the dock) › your rice › *What do you use?* ›
*claude.ai* › your idea › **Start**. The chat's page opens on Windows, and the app shows the same
YOUR TURN box and buttons for the keys below (no terminal).

The `rice chat` window always shows **one thing to do**, in a **YOUR TURN** box. It speaks French
when Windows (its language or its formats) or Nakaniwa is in French (`--fr` / `--en` to choose); the AI is then asked to talk to you
in French too. The whole loop:

1. `rice chat` copies the **first message** (rules, a short guide, what is installed, your rice's
   main files, your idea) and starts `rice dev`. **Open a new chat, Ctrl+V, Enter.** The message is
   long: the chat shows it as an attachment, that is normal.
2. When the AI has finished writing, **click Copy under its answer**. That is all: `rice chat` sees
   it, writes the files, checks them, and the change is on screen. **Do not paste anything in the
   `rice chat` window**: it reads the clipboard by itself (text typed or pasted there is ignored).
3. Then its YOUR TURN box says what comes next, one of:
   - **look at Nakaniwa** and tell the AI, in the chat, what you see or want next;
   - **paste (Ctrl+V) and send**: what the AI asked for (files, the full documentation, a
     screenshot of Nakaniwa) or a **report** when something went wrong (a check error, a change it
     could not apply, an answer cut off). It is already in the clipboard.
   You never type a command between two answers.
4. Keys in the `rice chat` window, **pressed alone** (h shows them):

   | Key | What it does |
   |---|---|
   | **s** | a screenshot of Nakaniwa in the clipboard, after 3 seconds (open a menu meanwhile): paste it in the chat |
   | **i** | adds the image you copied to the rice (`assets/wallpapers/`), asks you here what to do with it and who made it, and copies a note for the chat |
   | **n** | a message for a **new** chat, with the current files and a list of what was done (asks you what to do next): when the chat gets slow, forgets the rules or hits its limit |
   | **u** | undo the last answer |
   | **r** | a report of the current errors and logs, to paste |
   | **a** | `rice apply` (when the AI changed packages or `apply.sh`; `rice chat` tells you) |
   | **f** | the current files for the same chat (after you changed files by hand) |
   | **o** | opens the rice folder in the Windows Explorer |
   | **q** | quit |

Why it suits free accounts:
- **Short messages**: the first one is about 20–35 KB (rather than 80 KB with every file); the AI
  asks for the files it needs (`=== NEED: path ===`) and `rice chat` copies them.
- **Short answers**: for a change in a big file, the AI sends only the lines to change
  (`=== EDIT: path ===` with SEARCH / REPLACE), so its answer is not cut off by the chat's limit. If it
  is cut anyway, `rice chat` notices, writes nothing broken and copies a report asking for the rest.
- **Screenshots** in two keys: s, then Ctrl+V in the chat. Most free chats read images.
- **Your own images:** copy the image (Ctrl+C on the file in the Windows Explorer, or
  right-click › *Copy image* in a browser), press **i** in `rice chat` and answer its two questions
  (what to do with it, Enter alone: the wallpaper and matching colors; who made it). The image goes
  into the rice (made smaller when it is too big) and the note for the chat is copied: paste, send.
  Or press **o** and drop images in `assets/wallpapers`, then **f**. Images the AI found on the
  web come by themselves (`=== GET: … ===`). Each image needs a `[[credits]]` entry (author,
  license): the AI asks you when you do not know.
- **Coming back later:** `rice chat my-rice` (without an idea) starts the new chat from the
  current files and a short list of what was done before. Key **n** does the same during a session.
- `rice chat my-rice "…" --full` sends everything at once: for chats with a big memory (Claude,
  Gemini) when you prefer fewer round trips.

What the AI can do in a chat, like the paid ways: write and change any file, ask for any file,
the full documentation, the logs and check results (`=== NEED: logs ===`), a screenshot, search
Arch packages (`=== NEED: pacman <words> ===`), the sha256 of a download, and download images or
fonts itself (`=== GET: <https link> -> assets/wallpapers/ ===`, checked like `rice get`). What
stays yours: one copy per answer, one paste when `rice chat` says so.

**With claude.ai on a free account** (Sonnet), the most common case:
- Free use is counted on what Claude reads: every message re-reads the whole chat. Keep chats short:
  `rice chat` tells you when to press **n** (about every 12 answers), and the new chat starts from
  the current files and what was done. When the allowance runs out, it comes back after a few
  hours: your rice waits; later, `rice chat my-rice` goes on where you stopped.
- Try way **A** too: with Claude Desktop, nothing to copy at all (see above).
- Claude may put code in an **artifact** (a panel beside the chat): the rules ask it not to. If it
  does, `rice chat` warns you; say *"no artifacts, put the files in the message"*.
- Copy with the copy button **under** Claude's message (it copies the whole answer, code included).
- Pasting the first message makes it a "pasted text" attachment: that is fine.
- Screenshots: press **s**, then Ctrl+V in the chat: Claude reads images.

By hand, without the watcher (another terminal, a Windows clipboard tool that gets in the way):
`rice ask my-rice` copies the first message (or names its file, to attach); after copying each
answer, `rice take my-rice` writes it; `rice ask my-rice --file <path>` sends a file the AI asked
for; `rice take my-rice --undo` undoes. Chats with projects (Claude Projects, ChatGPT Projects,
Gemini Gems) can keep the first message as a project file.

## Talking to the AI

- **Describe a feeling and colors**, not code: *"cosy autumn evening, orange and brown, rounded
  windows, a thin bar at the top with the time in the middle"*. A picture helps a lot: paste a
  screenshot of a rice you like (from r/unixporn…) and say what to keep.
- **One or two changes at a time**, then look. Big rewrites break more.
- **Say what you see**, precisely: *"the bar is too high, the clock overlaps the icons"*.
- Ask for **one thing the base cannot do** at a time: an animation, a widget, a dashboard.
- Paste any line starting with `x` from `rice check` or `rice take` (`rice chat` copies them for you): the AI fixes it.

## When something goes wrong

| What you see | What to do |
|---|---|
| Red text at the top of the screen | a Hyprland settings error: `hyprctl configerrors`, give the AI its output |
| `rice take` / `rice chat` refuses a file ("damaged", "cut off", "SEARCH not found") | paste the report it copied: the AI resends that file or that change |
| The bar or a widget does not show | `rice log`, then the logs in `~/.cache/nakaniwa/full/`: give them to the AI |
| Lost in changes | **u** in `rice chat` (or `rice take my-rice --undo`), or ask the agent to undo; `rice reset` for Jade & Tide |
| The AI invents packages | `pacman -Si <name>`: only official Arch packages work (no AUR) |

## Finish and share

1. Arrange the desktop the way it should be shown, then `rice shot my-rice` (its preview).
2. `rice check my-rice` must print `[ok]`.
3. `rice export my-rice <folder>` copies it to a folder of its own (ideally a clone of a GitHub
   repository of yours); commit and push.
4. Your friends install it with `rice install <your-github-name>/<repository>`.

Every file you did not make yourself needs a `[[credits]]` entry: never guess a license.
