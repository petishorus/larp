# State — latest session notes

Short notes for the next session (Claude Code or a chat): what was just done, what is half done,
what to check first. Replace them at the end of each session (`/session-end`); the long-term
plan is `ROADMAP.md`.

## 2026-12-27 — the look of LARP itself, everywhere

**Done** (PR to `next`, branch `claude/project-thread-t6jt96`), looked at in a throwaway instance in English and in French:
- One scene, a vector logo, one icon family ([decision 0022](decisions/0022-one-scene-one-icon-family.md)): the desktop,
  the LARP menu, Settings, the start screen, LARP Setup, the banner, the social preview, the brand page.
- Every screenshot and both demos taken again with the new look; `looks.webp` shows the four looks LARP comes with.
- The page of each release opens with the banner and says what to download (`release.yml`).
- Activities puts two windows side by side when they fit; the apps grid is larger. Both also in the three rices for
  Activities (the grid only in the base).
- Windows' Start menu shows LARP only ([decision 0023](decisions/0023-start-menu.md), a commit of its own), tried in
  the throwaway instance: 33 entries, then 0, also after a restart and a package installed again; `show` brings them back.

**Left to the owner:** upload `docs/social-preview.jpg` in the repository's Settings, *Social preview*; say if the
Linux apps stay out of the Start menu (0023).

**Not done:** when Linux stops before the desktop appears, `LarpView.cs` shows a plain Windows message box; the start
screen has a page for it (`SetError`, *Try again* and *Close*) that LARP on WSL does not use yet.

## 2026-12-27 — three official rices: Porcelain, Basalt, Vesper

**Done** (PR to `next`, branch `claude/project-thread-n7ad0o`), looked at and clicked through in a throwaway instance:
three rices derived from Jade & Tide, each with its own layout, wallpaper (drawn from code) and preview; the README
galleries; quick settings' *Night light* tile no longer shows as on in a fresh instance.

**Good to know:** window blur does not show in WSL, so these rices use nearly opaque windows.

The owner keeps the three. Tried in French too (Basalt and Vesper), and again with the ricing fixes below.
## 2026-12-27 — ricing: the bugs of the audit

**Done** (branch `claude/project-thread-oi9plr`), tested in a throwaway instance, with a virtual pointer in the
window: shared rices installed from Make a rice, no rice of the user replaced, what a rice runs is listed, fonts of
`assets/fonts` installed (`rice_fonts` in `look.sh`), `.qml` / `.glsl` readable by the AI, eww builds (its `time`
crate is moved to 0.3.55), the dock's and desktop's menus use `grabFocus`.

**Left:** Escape does not close those two menus reliably (the window under them keeps the keyboard). One wrong package
name still blocks all the packages of a rice; one `[[credits]]` is enough for several images; *Undo* forgets
created files with a space in their name. Never tried: Claude Desktop with a free account, the real ChatGPT and
Gemini, a rice installed by someone else.

## 2026-12-27 — the public page, more professional

**Done** (PR to `next`, branch `claude/project-thread-vrrpj0`):
- README (EN / FR): the headline says "no dual boot" (Windows may ask for a restart during the installation), plainer
  badges and lists, *Learn more* as a table, a line on how young the project is; `CODE_OF_CONDUCT.md`.
- New demos (about 36 s, 2.4 and 2.6 MB), filmed with 2.5.1: a drawn Windows desktop with a real wallpaper and
  taskbar, a shorter form, and the finished autumn look for the last 14 seconds. No crossfade in them: animated WebP
  leaves blocks behind. The autumn look is the base with every color recolored, made for the pictures only.
- `docs/screenshots/looks.jpg` (one desktop, two rices), Make a rice taken again, `docs/social-preview.jpg`.

## 2026-12-26 — 2.5.1: the defects the demos showed

**Done** (PR 3, branch `claude/project-thread-5oc2kg`), measured in a throwaway instance, without the LARP window:
- The wallpaper no longer goes dark when `rice.toml` is saved or the image changes (`larp-session wallpaper`, layer
  rule `larp-wallpaper`); a reloaded waybar keeps its place (layer rule `larp-bar-first`).
- Make a rice: a click anywhere in a text box places the cursor; the state of Claude Desktop has its own line.

**To test clicks without the window:** a small client of `zwlr_virtual_pointer_v1` (the protocol files are in
`~/.cache/larp-stream`), with `box/linux/vkey.c` for the keys.

## 2026-12-26 — README: what LARP is and how it works first, a demo that tells it

**Done** (PR to `next`, branch `claude/project-thread-vrrpj0`):
- README.md / README.fr.md, for someone who knows neither Arch, Hyprland nor ricing: *What is LARP?*, *Why LARP?*,
  *How it works* (a mermaid diagram, four steps, a small glossary) come before *What you get* and *Quick start*.
- `docs/screenshots/demo.webp` and `docs/screenshots/fr/demo.webp` (1280x864, about 33 s, 2 to 3 MB) replace
  `live-rice.webp`: LARP opens from Windows, an idea is typed in Make a rice, the look changes piece by piece.
  The Windows desktop is drawn; the LARP window is recorded; the changes were written in advance and saved one by one
  under `rice dev` (the caption under the demo says so).

**To record again:** a throwaway `LARP-Demo` instance (user `larp`; write `larp` to `/proc/sys/kernel/hostname`, a WSL
instance takes the PC's name) and a private build of `LarpView.cs` with its window off the screen, taken picture by
picture with `PrintWindow` and put together with Pillow. Do not change the language with `larp-settings` there: it also
writes the Windows side's `%LOCALAPPDATA%\LARP\language`; use `/etc/locale.conf`. Start `rice apply` with
`LARP_OUTSIDE=1` from `wsl.exe`, or the dock loses its icons. Hide Quickshell's pop-up with `QS_NO_RELOAD_POPUP=1`.

**Seen while recording:** fixed in 2.5.1 (above).

## 2026-12-26 — ready for a public repository, keyboard layouts

**Done** (PR to `next`, branch `claude/project-thread-tvs0hv`; it contains PR 43):
- Audit before opening the repository: no secret in the files, the history or the sampled CI logs;
  every picture looked at.
- README (EN / FR) for anyone: direct download of `LARP-Setup.exe`, no invitation, rights on
  third-party pieces, `SECURITY.md`; French screenshots in `docs/screenshots/fr/`.
- Screenshots taken in a throwaway `LARP-Install-Test` (user and host `larp`) made with `larp
  install`: a fresh install works, health all ok.
- PR 43 tested there with real Windows key events (scan codes sent to the LARP window): French (AltGr,
  dead keys), US and German layouts switched on the Windows side, Settings' fixed layout, then
  *Automatic* again. Pitfall: `UnloadKeyboardLayout` also takes away a layout the owner has: check
  `HKCU\Keyboard Layout\Preload` first.
- French: the date of quick settings, the LARP menu's search hint, the name of Settings.

**Repository:** the public one starts from a rewritten history (same commits, new hashes): a clone made
before must be cloned again. Installed LARPs do not use git (`larp update` applies the installed copy,
`LARP-Setup.exe` brings a new one): not affected.

**Published:** 2.5.0, after the owner's keyboard test. **Next:** the public repository.

## 2026-12-20 — docs brought up to date with 2.4.2

**Done** (PR → `next`, branch `claude/docs-refresh`, docs only): `README.md` and `README.fr.md`
(still mirrors) describe 2.2–2.4.2: the guided Make a rice app (Connect / Start buttons, pictures,
versions), LARP Setup's EN/FR and optional backup, `-Language` / `-NoBackup`, `larp move` and
`larp report` in *Manage LARP*, two new FAQ entries (French; what to send when something is
wrong), known limits (a few PCs tested; keyboard read as AZERTY until PR 43). `CLAUDE.md`: the Box
is done, instance names (`LARP-Arch`, `LARP-Full-WSL` on the owner's PC), installer / languages /
Make a rice rows, how the owner works now (project threads, Remote Control). `ROADMAP.md`
reorganised: Now = testers' reports and the AI ways' leftovers, Next = Box guarantees,
maintenance, LARP on WSL leftovers; finished items in *Done lately*. `docs/HISTORY.md` continued
from the VM to 2.4 (steps 8–12). Small fixes in `docs/DEVELOPING.md`, `docs/MAINTENANCE.md`
(releases carry `LARP-Setup.exe`), `box/README.md`.

## 2026-12-18 — a tester's bug report (2.4.1)

**Done** (PR 51 → `next`, branch `claude/fix-tester-bugs`):
- `larp-terminal`: in foot mode with no argument, `foot_args` printed one empty argument, so
  `exec foot ''` quit at once and no terminal opened anywhere. Fixed; a mode taken after a failed
  Ghostty start (software, foot) is marked in `~/.cache/wsl-desktop/terminal-fallback` and Ghostty
  is tried again after 30 min or in a new Hyprland session. `larp check` mentions it.
- `larp-windows`: `--cursor` anywhere, no option ever taken for a window address, hide and close by
  the address of the window under the pointer, refused dispatches in
  `~/.cache/wsl-desktop/windows.log`. The tester's minimize button doing nothing is **not
  explained**: the code already read `--cursor` last. Ask for a real click on the owner's PC, then
  the tester's `larp report` after `larp update` if it still fails.
- hyprbars (v0.57.0 tag): `larp-plugins` applies two input fixes of hyprland-plugins' `main`
  (stuck clicks after a window hid itself from its own button); `PATCH=1` rebuilds once.
- LARP menu shortcuts: Super+Down also hides (Windows keeps Win+H for voice typing).
- PR 43 (keyboard follows Windows' layout) brought up to date with `next` (merge, Settings strings
  in French), ready for the owner's hand test.

**Since the last notes** (9-16 Dec): releases 2.2.0 (LARP Setup window, Make a rice app), 2.3.0
(guided Make a rice, installer steps), 2.4.0 (French/English, optional backups, Claude Desktop
live), 2.4.1 (red keyboard layout bar after an update). See `CHANGELOG.md`.

**Published:** PR 51 merged, released as 2.4.2 (owner's choice, 2026-12-18, without a hand test). **Next:** the owner's hand test of PR 43 (keyboard), the tester's `larp update` and, if the minimize button still fails, their `larp report`.

## 2026-12-09 (night, later) — graphical installer (2.2.0, not published)

**Done** (PR → `next`): decision 0020. `LARP-Setup.exe` (box/windows/Setup.cs, built by
build-setup.ps1 with the .NET Framework's csc; CI builds it with LARP inside and `release.yml`
attaches it to each release) is a "Jade & Tide" window over `install.ps1`: `-Probe` first (checks,
disks, install or update), then install.ps1 hidden with `-Yes`, reading `@@` lines (steps, restart,
fail reason). `Install LARP.cmd` opens the same window (console with options or if the build
fails). Only looked at under mono + Xvfb: not yet run on Windows.

**Next:** download the `LARP-Setup` artifact of the PR's CI run and test on the owner's PC (an
update), then on a Windows 10 friend's PC (a new install); then publish 2.2.0.

## 2026-12-09 (night) — rice chat for newcomers (2.1.7)

**Done** (PR 42 → `next` → `main`, release 2.1.7): a friend got lost in Make a rice › claude.ai
because they pasted the AI's answer in the `rice chat` window (each letter fired a key). `rice chat`
now shows one YOUR TURN box per step, speaks French when Windows' language or formats are French
(`--fr` / `--en`), ignores text typed or pasted in its window, asks its questions (key i, key n) in
the terminal instead of a last line to edit, and skips its own screenshot. Tested in a temporary
HOME with stubs and in the real `LARP-Full-WSL` with the Windows clipboard (simulated answers).

**Next:** a friend's real run with claude.ai (free) after `larp update`.

## 2026-12-06 (night, later) — maintenance over time

**Done** (branch `claude/maintenance`, PR to `next`): record 0019 (accepted) and
`docs/MAINTENANCE.md`. The archive day is in `distros/arch/pins.env` (2026/12/03, Hyprland 0.57.2),
read by `bootstrap-root.sh`; `setup-wsl.sh` moves an older instance forward to it (keyring first,
old mirror put back on failure; `LARP_ARCHIVE=keep` skips). `tools/arch-build.sh pinned|latest`
builds the Arch side in an Arch container (packages of the base, Hyprland version, aquamarine patch,
larp-stream + shim, hyprbars, `luac -p`); `.github/workflows/upstream.yml` runs it on PRs touching
the Arch side and on Mondays, `tools/upstream-report.py` keeps the `upstream` issue. Dependabot for
GitHub Actions; issue form *Broken after an update*; `bug.yml` asks for `larp check` and the
archive date. The watch prepares the pin move on branch `upstream/pin` (state **updates**);
`.github/workflows/release.yml` tags and releases a new `VERSION` on `main`. First CI run: pinned
and today's Arch both build (Hyprland 0.57.2, aquamarine 0.16.0, Quickshell 0.3.2, hyprbars from
tag v0.57.0). Nothing changes for instances already on 2026/12/03.

**Next:** published on `main` (the weekly run starts there); first pin
move when the issue says **updates**.

## 2026-12-06 (night) — README: why LARP

**Done** (PR to `next`): a "Why LARP?" section in `README.md` and `README.fr.md` (the trade-off
LARP removes, a table against dual boot / VM / WSL alone / containers, measured arguments) and a
"WSL or containers?" section in `docs/WHY.md`, with sources checked on 2026-12-06. Next: the
owner's review, then publish.

## 2026-12-06 (late evening) — one name, LARP 2.0.0

**Done** (branch `claude/project-thread-3unagi`, PR to `next`): the product is only "LARP" now.
"LARP Full" / "LARP Lite" removed from the live code, desktop strings (welcome notification, LARP
menu, window titles), rice template and docs; they stay in `legacy/`, `docs/decisions/`,
`docs/HISTORY.md`, the 1.x CHANGELOG, the research notes and the messages that refuse old Lite
rices. `docs/RICES-FULL.md` renamed `docs/RICES.md` (links and `ricekit.py` updated). Screenshots
retaken without user or host names (quick-settings header blurred); banner taglines and brand
board refreshed (`tools/make-banner.py`, `tools/make-board.py`). `VERSION` 2.0.0, CHANGELOG
entry; the README points to the latest release.

**Next:** after the merge and publish, create the release `v2.0.0` on `main` (notes from the
CHANGELOG), then `larp update` on the owner's PC to get the renamed strings.

## 2026-12-06 (evening) — README

**Done** (branch `claude/project-thread-3unagi`, PR to `next`): `README.md` rewritten around the
friends who install from the private repository (ZIP or clone of `main`; release v1.5.0 predates
the Box), screenshots taken with `grim -o LARP-1` in `LARP-Full-WSL` (desktop, Activities, apps,
quick settings, LARP menu, Make a rice; 1600 px JPEG in `docs/screenshots/`), shortcuts table,
the four AI ways, `larp` commands, honest known limits; `README.fr.md` = install, first steps, a
rice, management. `docs/showcase.jpg` (LARP Lite rices) no longer used by the README. The
screenshots show the owner's user and host name: retake them before the
repository goes public if that matters. `tools/check.sh` in `LARP-Full-WSL` fails only on the rice
smoke test (live desktop open, known); the gallery check passes.

## 2026-12-06 (night, later) — rices with any AI

**Done** (branch `claude/project-thread-owi7jb`, PR to `next`; owner's first priority, so friends
can make rices with Claude Pro, Claude Free or another free model): `rice ai [<id>]` (the four ways
with commands, and whether Claude Desktop is connected to this instance and Claude Code installed),
`rice connect --print` (the MCP entry for LM Studio, Jan, Cursor, VS Code…), the template's notes
are `AGENTS.md` (`CLAUDE.md` imports it; `rice edit` / `rice ai <id>` add it to older rices),
`rice ask` names its file to attach. Guide `docs/AI-RICING.md` + `AI-RICING.fr.md` (keep them in
step); RICES, RECIPES, base description without "LARP Full"; decision 0007 updated.

**Tested:** `tools/check.sh` in `LARP-Full-WSL` (all passed); in a temporary HOME: `rice ai`, `new`,
`connect --print`, `ask` without clipboard, `take`; on a throwaway `LARP-Install-Test` (`larp
install`, health all ok, then `larp remove`): `rice new --like base`, `rice ai`, `connect --print`,
the MCP server started from Windows with the printed entry (`list_rices`, `write_file`, `check`),
`ask` / `take`, `rice apply` then `rice reset`.

**Then, the web chats** (owner: most friends will use free web chats; make it practical and
complete): **`rice chat <id> "<idea>"`** (`extensions/ricing/chat.sh`) — a compact first message
(~20–35 KB: short guide + the rice's main files) in the clipboard, `rice dev` in the background,
a PowerShell clipboard watcher: every answer copied is written and checked; what the AI asked for
(`=== NEED: path | guide | screenshot ===`) or a report of problems goes back to the clipboard.
Keys s (screenshot of LARP as an image), r, u, a, f, n (new chat), q. Answers may use `=== EDIT ===`
SEARCH / REPLACE (spaces ignored when not exact); an answer cut off is refused. `rice get` copies a
file of the PC. Tested on a throwaway `LARP-Install-Test` with its window open: answer applied
live (Hyprland rounding 14 → 18 through rice dev), the screenshot in the Windows clipboard
(2434×1452), rice dev stopped with rice chat; the watcher with a NEED and a bad EDIT; check.sh.
The owner's clipboard was saved and put back around the tests.

**Then, claude.ai Free (Sonnet) first** (owner: friends will mostly use Claude Desktop / Code and
claude.ai Free): parity in the chat — `=== NEED: logs | pacman <words> | sha <url> ===`,
`=== GET: <https url> -> assets/… ===` (downloads like `rice get`); rules: no artifacts, the tool
runs check itself; `rice chat` warns when code is copied without === lines (artifact) and suggests
a new chat after ~12 answers / 150 KB (free usage is counted on what Claude re-reads);
`rice connect --print` adds the `claude mcp add` line for Claude Code on Windows. Format test with
Sonnet playing the claude.ai chat (no tools, the compact first message of a `--like base` rice,
an autumn idea): turn 1 = one EDIT block with 8 SEARCH / REPLACE pairs on rice.toml + 2 NEED, all
applied; turn 2 = 2 whole files, applied; it refused to guess a wallpaper link (good). Not tested:
the real claude.ai web app (artifacts, copy button, its free allowance) — protocol for a friend in
the thread.

**Then, images, Claude Desktop Free, resume** (owner: friends juggle free limits; easy images):
way A is now the first thing to try on a free Claude account (Anthropic lists local tools for the
free plan; unconfirmed on a real free account). MCP: a `screenshot` tool (grim, JPEG half size;
error when the desktop is closed), `download` takes a Windows path. `get()` shrinks images over
4 MB with ffmpeg (≤ 2560 px, JPEG; 30 MB max before), tells width × height (also in the bundle
listing). `rice chat`: the watcher sends T / F / I lines (text, files copied in the Explorer, an
image saved as PNG; Win32 clipboard sequence number), key **i** adds the copied image(s) and
puts a note for the chat in the clipboard, key **o** opens the rice folder; a history per rice
(`~/.cache/wsl-desktop/chat-<id>.history.txt`, first line of each answer + files) goes into
key **n** and into `rice chat <id>` without an idea (`RICE_HISTORY` → "WHAT WE DID SO FAR").
Account juggling: not documented (provider's terms). Tested in `LARP-Full-WSL` with a temporary
rice and the owner's clipboard saved / put back: watcher T/F/I lines, a scripted `rice chat` run
(answer with a bad EDIT + a FILE, an Explorer-copied image + i, n with history), a 17 MB PNG made
smaller (2560×1920), a Windows path; the MCP screenshot only in its "desktop closed" path (the
owner's LARP window was closed).

**Then (PR 29 merged), "Make a rice"** (owner's go): `rice make` (`extensions/ricing/make.sh`),
in the LARP menu (20th tile, only with Ricing), the apps grid (`larp-make-rice.desktop`) and
*Change the look*: rofi dialogs → rice (go on / new copy of base / template) → AI (browser chat
opens claude.ai / ChatGPT / Gemini / Le Chat on Windows + a `rice chat` terminal; Claude Desktop:
sentence in the Windows clipboard + `rice dev`, or `rice connect` first; agent: `rice edit` + `rice
dev`; help: `rice ai` + the docs folder). Tested with stub rofi / ghostty / explorer (also in
check.sh); not yet clicked by hand in the LARP window. `rice connect` done on the owner's Claude
Desktop (entry `larp` → LARP-Full-WSL; old VM entry `larp-full` removed; configs saved next to
them and in `%LOCALAPPDATA%\LARP\`); his instance updated with `larp update` (health ok).

**Not tested:** `rice connect` into a real Claude Desktop (the owner's entry `larp` still points
to LARP Lite's `WSL-Desktop`: his go first), whether a free Claude plan runs local MCP servers, a
real chat / agent / LM Studio session, `rice dev` with an AI. Owner's priorities after this: README,
then the Box's guarantees; Ubuntu set aside.

## 2026-12-06 (late night) — Box step 8: Ricing without LARP Lite code

**Done** (branch `claude/project-thread-aucu9m`, PR to `next`): `extensions/ricing/rice` is one
script (`rice-full.sh` merged in and deleted; `~/.config/wsl-desktop/engine` is not read any more,
setup-wsl.sh still writes it). `engine = "full"` stays required: a rice without it is a LARP Lite
one, refused by `rice check` / `apply` / `install` / `new --like`, left out of `rice list`, the
MCP server and the README gallery. Gone: `rice kit`, `rice new --widgets`, the XFCE apply,
`ricekit.py write`, `apt` (an error now), the X11 screenshot, Lite ask rules, the VMware shared
folder paths and `rice connect` over SSH (it now registers the WSL route, `wsl.exe -d <instance>`).
The MCP server is `larp` (no `apt`, `kit_update`). `tools/check.sh` checks only the rices git
tracks (the owner's untracked `rices/mushoku` is a Lite rice) and tests that a Lite rice is
refused. Docs: DEVELOPING, RICES (WSL instead of the VM), the rice template's CLAUDE.md.

**Tested:** `tools/check.sh` inside `LARP-Full-WSL` (with an empty `XDG_RUNTIME_DIR` so the rice
dev test does not find the live desktop): all passed. `larp update LARP-Full-WSL` (backup first):
health all ok, Ricing ok; then `rice list`, `rice info base`, `rice apply mushoku` refused,
`rice current` in the instance.

**Not tested:** `rice connect` on the owner's Claude Desktop (it would replace his current `larp`
entry, which points to LARP Lite's `WSL-Desktop`), `rice dev` / `rice shot` with the window open.
`rice check base` without `--draft` still says the base has no preview (as before).

**Next:** 0017 step 9 is "later" (Ubuntu 26.04); a public download when the owner makes the
repository public.

## 2026-12-06 (night) — Box step 7: the one-click installer

**Done** (branch `claude/project-thread-ppihln`, PR to `next`): `Install LARP.cmd` at the top →
`box/windows/install.ps1`: Windows and WSL checks (offers `wsl --install --no-distribution` or
`wsl --update`), a copy in `%LOCALAPPDATA%\LARP\app` (the window and `larp` run from it; `-Dev`
keeps the checkout), then `larp update` + `larp window` for an instance the Box has, else `larp
install` (new name `LARP-Arch`), `larp path`, and `HKCU\…\Uninstall\LARP` → `larp uninstall`. The
instance creation moved from `install-wsl.ps1` (now `install.ps1 -Dev`) into `larp install
[-User] [-ArchiveDate] [-Extensions]`. One window per instance (`box.json` `window`, `port`;
`build-viewer.ps1 -Name -Port`): the first "LARP" on 50600, others "LARP <name>" on 50610…;
`Stop-Instance` closes only that instance's window, `larp remove` takes its window away. The base
`hyprland.lua` turns off Hyprland's "updated" window and donation nag (it showed on a fresh
instance). README rewritten around Box + extensions.

**Tested** on the owner's PC: a full install into the throwaway `LARP-Install-Test` (3.5 min:
health all ok, its own window "LARP Install-Test" on port 50610 showed the desktop, shortcut and
uninstall entry made), then `larp remove`; `larp.cmd` put back on the checkout, `app` and the
uninstall entry removed. `LARP-Full-WSL` and its `LARP.exe` not touched.

**Not tested:** `larp uninstall` (it would remove the owner's instance), the WSL install / update
offers (WSL is there), a re-run on an installed instance (= `larp update` + `larp window`, both
tested before). No download: the repository is private.

**Next:** 0017 step 8 (Lite-only code out of the rice tools); a public download when the owner
makes the repository public.

## 2026-12-06 (evening) — Box step 6: the extension contract v0

**Done** (branch `claude/project-thread-4jbctv`, PR to `next`): `extensions/ricing/extension.toml`
and `check.sh`; `box/linux/larp-ext.py` (`larp-ext list / install / remove / check / sync`),
installed by setup-wsl.sh, which now runs `larp-ext sync` (the installed set kept across updates;
a fresh instance gets the `default` ones; `LARP_EXTENSIONS` still overrides). `larp ext …` on
Windows; `larp check` runs each extension's check. `tools/check.sh` tests the contract for every
folder of `extensions/`. Tested: the contract test inside `LARP-Full-WSL` (not the whole
check.sh: it hangs there on `rice dev`), and on the owner's instance `larp ext list / install
ricing / check` and `larp check` (all ok; state file written). Only `larp-ext` and Ricing's new
files were copied into the instance, not a full `larp update`.

**Not tested:** `larp ext remove ricing` on the owner's instance (tested in a temporary HOME
only); a `larp update` with this branch (it re-runs setup-wsl.sh: next update does it).

**Next:** 0017 step 7 (one-click installer, README around Box + extensions).

## 2026-12-06 (evening) — Box step 5: the Box manager `larp`

**Done** (PR 25, merged into `next`): `box/windows/larp.ps1`, the `larp`
command (`larp path` writes `%LOCALAPPDATA%\LARP\bin\larp.cmd` and puts it on the user's PATH;
install-wsl.ps1 runs it): `list`, `check [-Start]`, `backup`, `update` (backup, setup-wsl.sh,
health check with Hyprland started), `restore [-From] [-As]`, `install`, `remove`. State in
`%LOCALAPPDATA%\LARP\box.json`; `LARP-Full-WSL` adopted. New `box/linux/health.sh`. Tested on the
owner's PC: backup 75 s / 5.3 GB, restore as `LARP-Restore-Test` 35 s (healthy, Hyprland started,
the right user back), removed after; a real `larp update` of `LARP-Full-WSL` 99 s, its backup kept.
Backups are tars: `--format vhd` fails while the WSL VM runs (DEVELOPING.md).

**Not tested:** an in-place `larp restore` of `LARP-Full-WSL` (unregisters it: only with the
owner's go), a failing update (the message and exit code only), `larp install` of a new name,
`larp path` (changes the owner's PATH: his choice).

**Next:** 0017 step 6 (extension contract v0).

## 2026-12-06 (afternoon) — Box step 4: the default look without the rice engine

**Done** (branch `claude/box-step4`, PR to `next`; owner's choice of the next step, his hand tests
of the base all good): the look engine is the Box's. `extensions/ricing/lib.sh` → 
`box/desktop/look/look.sh` (Ricing's `lib.sh` now sources it and adds `KIT`), `env` / `full-write`
of ricekit → `box/desktop/look/lookkit.py` (ricekit imports them), `components/` →
`box/desktop/look/components/`. New `larp-look base | current`. `setup-wsl.sh` installs
`larp-look`, then the extensions of `LARP_EXTENSIONS` (`ricing` by default: `extensions/ricing/
install.sh` links `rice`; left out: `remove.sh`, back to the base if a rice was in place), then
the current rice if Ricing is there, else `larp-look base`. Without Ricing: Settings › Appearance
shows "Jade & Tide" alone and hides "Make your own look"; the LARP menu's "Change the look" says
rices come with Ricing. `tools/check.sh`: the base applied from a copy of LARP without
`extensions/` (packages and Hyprland stubbed), and nothing in `box/` reaches into `extensions/`.

**To check first** (in `LARP-Full-WSL`, after pulling): `setup-wsl.sh` as usual (same desktop,
`rice list` works), then `LARP_EXTENSIONS="" setup-wsl.sh`: same desktop, no `rice`; then the
default run again to get Ricing back.

**Next:** 0017 step 5 (Box manager v0).

## 2026-12-06 (midday) — final audit of the base, Region & Language; base frozen

**Audit** (owner's ask: is the base final?): layout and apps as Ubuntu 26.04 / GNOME 51 (Thunar,
Ghostty, mpv instead of Files, Ptyxis, Showtime: chosen, record 0018); repository clean; idle
desktop at the noise level, 1.4 GB used; `--probe-sync 300` 0; glmark2 off screen Radeon 890M vs
RTX 5060 (`prime-run`): terrain 580 → 806, refract 955 → 1469. `LARP.exe --bench-full`, PC on mains:
Ghostty 27 ms, foot 13 ms, pointer 11.7 ms, glmark2 108 images/s, Ghostty printing 66, workspace
slide 52: back at the reference but for the slide (record 0018). **Windows' power mode:** the
Settings page says "Balanced" but the effective overlay (`PowerGetEffectiveOverlayScheme`) is
"Best performance" (`ded574b5…`), set by G-Helper: today's numbers are in that state.

**Done** (PR 22 to `next`): Settings › **Region & Language** (English (US) by default, owner's
choice; English (UK), Français, Deutsch, Español, Italiano, Português (Brasil) for the apps; LARP's
own panels stay English). `setup-wsl.sh` generates those locales and turns the image's
`LANG=C.UTF-8` into `en_US.UTF-8`; the bar's clock follows the language (`{:L…}`). Tested: French
→ the bar says "dim. 06 déc.", apps started after it get `fr_FR.UTF-8`; back to English.
Also in `next` since the last notes (PR 21): `larp-session start|restart` from outside the desktop
goes through Hyprland (the dock's icons), `box/linux/vkey.c` to test shortcuts through the window's
key path, Alt+Tab after `setup-wsl.sh`.

**Known, not fixed:** `--bench-full`'s CPU line for "Ghostty printing" lists "presentation" over
and over, and its step 3 says "terminal not found" (the bench's own parsing, not the desktop);
Firefox stays English with another language unless `firefox-i18n-<lang>` is installed.

**To check first** (owner, by hand): the hand tests below (Alt+Tab, clock menu, search, snapping,
Ghostty's "+"), then Settings › Region & Language and Keyboard.

**Next:** the roadmap (0017 step 4: base look applied without the rice engine).

## 2026-12-05 / 06 (late night) — window snapping on WSL, Ghostty's "+", known icons, GNOME 51 and its three gaps

**Done** (branch `claude/project-thread-tl0adi`, PR to `next`), applied in `LARP-Full-WSL`
(larp-stream rebuilt and restarted, `rice reset`, Hyprland reloaded):
- **Dropping a window on a screen edge did nothing on WSL** (`edges.log`: "no readable mouse":
  no mouse under `/dev/input`). larp-stream now writes the left button into a FIFO that
  larp-edges reads; while the window is held on an edge, a jade frame shows where it will go
  (`SnapPreview.qml`, `qs ipc call snap place|hide`). Tested by simulation (FIFO + `hyprctl
  dispatch`): left and right halves, preview captured with grim.
- **Ghostty**: its own bar of tabs with the "+" button under LARP's title bar
  (`window-decoration = client`, `gtk-titlebar-style = tabs`, `tabs.css`).
- **Icons**: Papirus' whole Ghostty ghost, VS Code's blue logo, Thunar's drawer (record 0018);
  the apps' SVG icons drawn to PNG by librsvg (Qt drew Loupe's on a black square).
- **Settings › Appearance**: no more wsl-dark.jpg (Lite's) nor `~/Pictures/larp.jpg` (a copy).
- **GNOME 51** is the latest (2026-09-16, 51.2 in Arch); `LARP-Ubuntu-Ref` stays on 50.1
  (Ubuntu 26.04). Its Reduce Motion is in LARP Settings › Desktop & Dock › Animations.
- Measures (record 0018, "Against GNOME 51"): nothing costs at idle; Ghostty with its tab bar
  the same as without; `--probe-sync 300` 0. `--bench-full` (3 runs, owner's go): the same with
  and without these changes, but everything ~2× slower than the reference (frames at ~64/s, as on
  battery, PC on mains): **first thing to look into next** (record 0018, "Against GNOME 51").
  **Looked into (2026-12-06):** no LARP regression; the Radeon 890M alone renders ~105/s now
  (G-Helper: Balanced 90 W, not throttled). Keeping the RTX awake does not help. Done instead,
  "both GPUs" as on a native laptop: the desktop on the Radeon, `prime-run` and "Launch using
  Discrete Graphics Card" (dock, apps grid; automatic for `PrefersNonDefaultGPU` apps) put a 3D
  program on the RTX 5060: glmark2 69 -> 105 images/s, the desktop as reactive
  (`docs/wsl-gpu/native-audit.md`). Hand test left: a game or glmark2 from the menu.

Then the owner's second round: the Activities pill centered over the dock (it was 4 px left);
Ghostty's bar one surface (`window-theme = ghostty`) with no hover trail (no transitions);
tab titles = the folder, or the running command; a blank line between prompts.

Third round (2026-12-06, owner's go): **the three GNOME gaps closed** (record 0018): Alt+Tab
with the windows' pictures (`Switcher.qml`, Alt's release watched by Hyprland), the date menu
under the clock and on Super+M (notifications, Clear, Do Not Disturb, calendar: `DateMenu.qml`),
the search of Activities (apps, sums, Settings pages, home files: `SearchResults.qml`). **VS Code
out of the base** (Text Editor opens code); Disk Usage Analyzer, Fonts and Logs in. **No blank
line between prompts** any more (too much space, owner), as Ubuntu's terminal. All tested by
simulation (global shortcuts, wtype, grim), not yet by hand.

**To check first** (owner, with the mouse and keyboard): Alt+Tab held then released, and a
quick Alt+Tab (the key codes of the real keyboard were not testable here); a click on the clock,
Clear and the crosses; typing in Activities; drag a window to the left / right / top edge (the
frame, then the half); the "+" of Ghostty and its tab titles; the bench again on the laptop's own
charger: done on 2026-12-06, still ~2× slower than the reference (record 0018): try Windows'
"Best performance" power mode next. LARP.exe rebuilt (Alt+Tab to LARP, Ctrl+Alt+Tab to Windows).

## 2026-12-05 (night) — the base like Ubuntu 26.04, owner's test feedback (PR 19)

**Done** (PR 19, merged into `next` and published to `main`, commit 61bb5cf): record 0018 completed. A lighter
package list (kitty, wofi, hyprpaper, zathura, btop… retired), click to focus, Alt+Tab, Super+D /
Super+M, Print into `~/Pictures/Screenshots`, home folders; Papers, Resources, Text Editor;
**LARP Settings** (`larp-settings`, Quickshell). Then the owner's 11 points, checked against a
reference Ubuntu 26.04 instance `LARP-Ubuntu-Ref` (kept; GNOME Shell run headless for
screenshots): bar and dock flush with the edges in Ubuntu's proportions (28 px / 52 px), no
"fr" indicator, desktop right-click menu, apps' own icons, a clean apps grid, Code - OSS
without the AI panel, the night light as an overlay veil, a power menu that closes the window
(`notify quit`, LARP.exe rebuilt), restarts the desktop or shuts LARP down. Measured: CPU at the
noise level, qs +40 MB.

**Watch out:** `LARP-Ubuntu-Ref` must keep `systemd=false`: its udev took `/dev/dri` from
LARP and Hyprland stopped starting (repair in `docs/DEVELOPING.md`).

Then the gaps: Clocks, Characters and Disks in the base (~103 MB on disk); "New tab" for Ghostty
in the dock's right-click menu (`wtype` Ctrl+Shift+T); the power menu's three choices and the
new tab tried with the mouse in the LARP window. Network incident: the reference instance's
systemd also took the shared network (repair in `docs/DEVELOPING.md`).

**To check first** (owner): the look of the thinner bar and dock, the new apps.

**Next:** the roadmap (0017 step 4).

## 2026-12-05 (end of day) — Ubuntu's ergonomics, WHY and VISION; everything published

**Published:** `next` merged into `main` at the end of the day (Box steps 1–2, TOOLS.md,
VISION.md, WHY.md, the Ubuntu-style desktop). No thread left open; nothing half done in the
repository.

**Done** (PR #16): `docs/VISION.md`, what LARP is for, who it serves, what it is not, how it
compares to the other tools; a presentation of the project.

**Done** (PR #15 and branch `claude/project-thread-puofo6`, merged into `next`): `docs/WHY.md` (GNOME vs
Hyprland, Arch vs Ubuntu 26.04), linked from the README. Jade & Tide with Ubuntu's layout
(record 0018): a Quickshell dock on the left that is also the taskbar (owner's choice), Activities
(Super) and the apps grid (Super+A) in Quickshell, a sober waybar, the control center as quick
settings (Super+S), Ubuntu's shortcuts in the protected base, `larp-run overview | apps |
settings`. Measured before / after with `LARP.exe --bench-full` and 30 s idle: no cost (numbers in
0018). Applied in `LARP-Full-WSL` by hand (files copied, Hyprland reloaded, waybar and qs
restarted); a run of `setup-wsl.sh` does the same.

**To check first** (owner): re-run `tools\wsl-gpu\install-wsl.ps1` (applies everything above and
rebuilds `LARP.exe`), open LARP, then by hand: Super alone opens Activities (and not after
Super+1), dock clicks (start, front, hide, middle click, right-click menu, pin), drag a window
onto a desktop in Activities, Super+Page Up/Down, Alt+F4, the control center, the night light
(likely without effect on WSL, see below). The look of all of it.

**Next, in order:** the owner's hand test; 0017 step 3 (moves to `box/`, `distros/arch/`,
`extensions/ricing/`); a one-click installer; backups before each update with a way back;
the workspace slide (still ~78 images/s at best); why Hyprland hands out the Activities window
pictures 1–3 s late on WSL.

## 2026-12-05 (evening) — the Box, steps 1 and 2: Lite and the VM set aside in `legacy/`

**Done** (branch `claude/box-step1-2`, PR to `next`): decision 0017 accepted. `next` synced with
`main` (PR 10). LARP Lite moved to `legacy/lite/` (`windows/`, Lite files of `linux/`, its rices,
`docs/RICES.md`, its README), the VM to `legacy/vm/` (`tools/full-proto/`, `tools/vm` →
`legacy/vm/vm`). `LarpFull.cs` moved to `tools/wsl-gpu/viewer/` (LARP.exe compiles it in). New
README about LARP on WSL; `check.sh` and CI: `legacy/` syntax only, the `rice` smoke test runs on
engine `full`; the gallery says "none yet" when `rices/` has no official rice.

**To check first** (owner, on the PC, after pulling `next`): re-run
`tools\wsl-gpu\install-wsl.ps1` (rebuilds `LARP.exe` from the moved `LarpFull.cs` and re-applies
the repository), open LARP, `rice reset`. If something is wrong, it is a path this step missed.

**Next:** 0017 step 3 (moves to `box/`, `distros/arch/`, `extensions/ricing/`).

## 2026-12-05 (afternoon) — the ricing toolbox: `docs/TOOLS.md`

**Done** (PR #12, merged into `next`): `docs/TOOLS.md` lists ~100 ricing tools for LARP on WSL by
category (compositor, bars and widgets, launchers, notifications, wallpapers, terminals, GTK / Qt /
icons / cursors, fonts, palettes, capture), each with its role, its state (installed / component /
available in the official repositories / AUR only / not on WSL) and why it matters, plus a "Why
LARP" introduction for new users. Every line checked with `pacman -Q` / `pacman -Si` in
`LARP-Full-WSL` (archive 2026/12/03, Jade & Tide applied). Linked from `CLAUDE.md`.

**To check first** (owner, by eye): the night light. `hyprsunset -t 2500` runs, but a grim
capture is identical with and without it: the color change happens at the monitor's output, which
the LARP window never sees. If confirmed, the control center's night light button does nothing on
WSL: remove it or replace it (e.g. a warm tint drawn by a Hyprland shader, `decoration:screen_shader`).

**Next:** keep `docs/TOOLS.md` true when a component, the setup or the base rice adds a tool.

## 2026-12-05 (late afternoon) — Jade & Tide as the main work desktop

**Done** (branch `claude/project-thread-y8xibb`, PR to `next`), applied in `LARP-Full-WSL`:
- everyday apps in the base rice's `[packages]`, dressed by `apply.sh`: Loupe, Zathura, mpv
  (+ mpv-mpris), File Roller in Thunar, btop, pavucontrol, gnome-calculator, VS Code (Code - OSS,
  native Wayland via `~/.config/code-flags.conf`), Neovim, lazygit, eza / bat / fzf / zoxide;
  `xdg-mime` defaults; rofi calc + emoji; Ghostty tabs styled (`gtk-custom-css`), no reload toast.
- new waybar: sound, notification bell (`larp-notify`, mako do-not-disturb mode), mpris, compact
  cpu / memory, control center button. Desktop dots and hidden windows are now signal-only
  (`"signal": 8`, no `interval`): idle instance ~10 % → ~1 % of a core (a focused Ghostty still
  costs 3–6 % for its blinking cursor and glow).
- Quickshell control center (`assets/quickshell/`, `larp-control`), loaded only while open.
- `ricekit.py` accepts `.yml` / `.yaml` in rice assets (lazygit).

**To check first** (owner): the look of the bar and the control center by hand (click, wheel on
the volume, do not disturb, night light), VS Code's first start (~15 s cold under WSL).
Quickshell 0.3.2 warns it was built against Qt 6.12.0 (system 6.12.1): watch for crashes.

## 2026-12-05 (afternoon) — the terminal: foot dressed like Ghostty, Ghostty faster on WSL

**Done** (branch `claude/project-thread-42401m`, PR to `next`):
- foot looks like the rice's Ghostty: `linux/full/foot.ini` (installed by both setup scripts),
  `foot_conf` in `ricekit.py` (`[terminal]` → `larp-rice.ini`), the base rice's
  `assets/foot/foot.ini` (line height, padding, beam cursor, selection). Screenshots side by side:
  identical but for ligatures and the glow. The banner waits for foot's final size. Ghostty stays
  the default terminal.
- Ghostty on WSL: `GSK_RENDERER=cairo` (`hyprland.lua`, only when Mesa runs on d3d12): key →
  screen ~40 → ~32 ms (5 bench runs, ±5 ms). The base rice on WSL keeps the glow without the
  animation loop and drops the cursor trail: Ghostty idle 113 % → 2 % of a core. Why and what is
  left: `docs/wsl-gpu/native-audit.md` item 2, record 0016.
- Applied in `LARP-Full-WSL` (rice applied, Hyprland reloaded, Ghostty restarted).

**To check first** (owner): the look of foot vs Ghostty, and choose the terminal; whether losing
the cursor trail on WSL is fine. Then the 6 hand tests of the morning (below).

## 2026-12-05 — LARP on WSL: native-feel audit, first pass

**Done** (branch `claude/project-thread-3xfwvm`, PR #8 to `next`): a grid of criteria against a
native Arch, measured, in `docs/wsl-gpu/native-audit.md`. Fixed: XWayland (WSLg's
`/tmp/.X11-unix` freed in this instance only), key repeat at Hyprland's rate, Caps/Num Lock follow
Windows, scale = Windows scaling and refresh rate per screen, clipboard (text) both ways,
automatic reconnection when WSL restarts (~9 s), workspace slide 71 → 78 images/s (senders read
the CPU copy of the frame), the shim and patched aquamarine no longer leak into the programs
Hyprland starts. 5 min under load: no crash. Sound already works through WSLg's PulseAudio.
`LARP.exe` was rebuilt on the owner's PC; larp-stream rebuilt in the instance.

**To check first** (owner, by hand, PC plugged in): the 6 hand tests at the end of
`docs/wsl-gpu/native-audit.md` (AltGr / dead keys / repeat, lock keys, Super and wheel, resize /
F11, clipboard, sleep). Decide: Ghostty (43–58 ms key → screen) or foot (~12 ms) as the rice's
terminal.

**Next:** workspace slide (~78 images/s: Hyprland renders ~100 distinct images/s; look at its animation
tick and the headless frame pacing), Ghostty's latency (GL clients through `wl_shm`), on battery
~60 images/s, touchpad gestures, volume control, an installer in `windows/`.

Note: `tools/check.sh` must run inside WSL; locally it fails on the untracked rice
`rices/mushoku` (no preview, a 6 MB video, README gallery) — not a repository failure.
