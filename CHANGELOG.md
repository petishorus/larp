# Changelog

## 3.0.0 — 2026-12-29

**LARP is now called Nakaniwa** (中庭, the garden inside a Japanese house): Windows is the house, your Linux desktop
the garden you arrange. "LARP" is a common word, and nobody could find the project by it. It is the same project and the
same desktop, with a new name and a new logo.

**You have LARP?** Run the new `Nakaniwa-Setup.exe`. After a backup, it turns your LARP into Nakaniwa and keeps your
files, settings, apps and rices; nothing is installed from scratch. If the update fails, your LARP opens as before: run
Nakaniwa Setup again.

- **A new logo**: 中庭, the name in Japanese, on the moon of the Jade & Tide scene.
- **The command is `naka`** (or `nakaniwa`); `larp` still works. In the desktop, `larp-menu`, `larp-run` and the others
  are now `naka-menu`, `naka-run`…; the old names stay as links.
- **Rices made for LARP still apply**, and none is edited: it belongs to its author. Use the new names in the next ones.
- **What keeps its name**: your WSL instance (`LARP-Arch`: WSL cannot rename one), its disk and its backups, where they
  are. New installs are named `Nakaniwa-Arch`. A backup made before this version brings LARP back; it opens as it was,
  and `naka update` turns it into Nakaniwa again.
- **To do by hand**: pin Nakaniwa to the taskbar in place of LARP, and run `rice connect` again if you use Claude
  Desktop (its connector is now `nakaniwa`; the old one works until then).
- **Several instances**: Nakaniwa Setup updates the first one; run `naka update <name>` for the others (`naka list`
  shows them).
- **The project's page** is now `github.com/petishorus/nakaniwa`. Links to the old one still lead there, and each
  release carries the installer under its old name too, `LARP-Setup.exe`.
- `naka report` writes its file again: it stopped on PCs where WSL's registry holds more than its instances.
- **Dock**: in a low window, the apps no longer cover the apps grid's button (Vesper; the first look with many apps
  open). The wheel scrolls them, and the active one stays in sight.
- **Uninstalling from a terminal** (`naka uninstall`) no longer ends on "The system cannot find the path specified"
  when everything went well.

## 2.6.0 — 2026-12-27

- **A new look for LARP itself.** "Jade & Tide" keeps its colors and gets one scene, a moonlit sea between jade
  peaks: the wallpapers, the start screen, LARP Setup and the README are drawn from it. When LARP starts, the
  desktop appears in place of the same picture instead of replacing another one.
- **A new logo**, readable at every size, in the bar, on the Windows icon and in LARP Setup.
- **The LARP menu has its own icons**, one family where the color says what an entry is about. Settings has its
  own too, and a *System* page.
- **LARP Setup**: clearer pages, no more cut labels in French, links in LARP's colors, and a last page that says what
  to do next.
- **Windows' Start menu shows LARP only**, no longer a folder of 33 Linux apps that opened outside it. They are all
  in LARP; `larp-start-menu show`, in LARP's terminal, brings them back.
- **Activities** puts two windows side by side when they fit, and the apps grid has larger icons.
- **Three official rices**, each with its own layout: **Porcelain** (light, floating islands and a
  dock), **Basalt** (near black, square corners, one taskbar) and **Vesper** (dunes at dusk, a
  floating rail and the time in the sky). `rice apply porcelain`, or *Change the look*.
- **Settings and Make a rice open at once** (0.3 s instead of 2 to 4 s).
- **LARP works when your Windows user name has an accent or a special character** (Jérôme, O'Neil):
  the window, LARP Setup and the `larp` command could not start or find their files.
- **LARP Setup**: choosing EN or FR no longer changes the language of a LARP already installed, unless
  you turn *LARP in English* on; it fits small screens; its texts say when an update makes no backup.
- **When LARP cannot start, its window says why**, with *Retry* and *Close*, instead of a Windows message box that
  closed it; WSL's own message is no longer cut at its first letter.
- **File manager**: *Open a terminal here* opens LARP's terminal, and WSL's disks ("1.1 TB Volume",
  which asked for a password) are no longer listed.
- **French**: the clock, the shortcuts, the menus, Make a rice's log and other texts still in English.
- **`larp move` works on a LARP that has been used**: WSL keeps its disk until it stops whole, and the move failed.
  LARP now stops WSL first, after asking when your other distros are running.
- A backup that was stopped before its end no longer stays on the disk (1 to 3 GB): the next one clears it.
- Uninstalling from Windows' Settings leaves its last message on screen, says where each backup is, and removes the
  files LARP Setup had unpacked. A LARP installed on another disk gives WSL its swap file's usual place back.
- `larp`: stopping an instance only closes LARP's own window, never another program called LARP.
- Logs: the window's log no longer grows by 20 MB a day, Hyprland's is no longer in the home folder.
- **Ricing**: a wrong package name no longer blocks the others; credits are checked picture by picture;
  *Undo* keeps files with a space in their name; a `rice.toml` that cannot be read says so; a picture
  with an accent in its name can be the wallpaper; a look applies in about 4 s instead of 8.
- Settings › Appearance shows the name of each rice (`rice list --names`).
- Quick settings: *Night light* no longer shows as on when it was never used.
- **Make a rice installs shared rices.** *New rice › Or install a rice someone shared* never worked: it
  now shows what the rice installs and runs, then installs it when you accept. It takes a GitHub link
  or a folder, `C:\…` included. Private repositories work again with Git for Windows' sign-in.
- **Installing a rice never erases one of yours.** With the same name, the new one is installed as
  `name-2`; an update keeps the copy it replaces among its versions.
- **What a rice runs is said before you accept**: not only `apply.sh`, also Hyprland's Lua, Quickshell
  panels, scripts and settings that start commands, with the lines worth reading (network, administrator
  rights, deleted files, hidden characters…).
- **Fonts added to a rice work**: `assets/fonts` is installed while the rice is on, live too, and the
  AI is told the name to use.
- **Claude Desktop reads Quickshell files** (dock, Activities, quick settings) instead of rewriting them
  blind, and the chat's message says it can ask for them.
- **eww builds again** (Rust 1.80 and newer refused one of its dependencies).
- **Dock and desktop**: their right-click menu closes when you click elsewhere or press Escape, in the
  official rices too.

## 2.5.1 — 2026-12-26

- **Live mode (`rice dev`, Make a rice) no longer flickers.** Saving `rice.toml` leaves the wallpaper
  alone when it did not change, and a new one replaces the old one without the screen going dark in
  between (also when a folder of wallpapers rotates, and from Settings). When the bar reloads, it
  keeps the whole width of the screen instead of starting beside the dock.
- **Make a rice**: a click anywhere in *Your idea* puts the cursor there (only its first line did),
  and "Found · connected in one click" no longer runs over the next card.
- **README** (English and French): what LARP is, why and how it works come first, with a new demo.

## 2.5.0 — 2026-12-26

- **The keyboard follows Windows' layout (AZERTY, QWERTY…).** LARP's virtual keyboard was fixed to
  French AZERTY, so a QWERTY keyboard typed the wrong letters and Settings › Keyboard changed
  nothing. LARP now uses the layout Windows uses, follows it when you switch it in Windows, and
  Settings › Keyboard offers *Automatic* or a fixed layout (French, AFNOR, BÉPO, Belgian, Swiss,
  Canadian, US, US international, UK, German, Spanish, Italian, Portuguese, Brazilian…).
- **LARP is public**: the README and the contributing guide are written for anyone, with a direct
  download of `LARP-Setup.exe`, a security policy ([SECURITY.md](SECURITY.md)) and new screenshots,
  in English and in French. `larp report` and LARP Setup say what a report holds (Windows user name,
  PC name, folder paths) before you post it.
- **French**: the date in quick settings, the LARP menu's search hint and the name of the Settings app.
- **README** (English and French) up to date with 2.4: the guided *Make a rice* app, LARP Setup in
  English or French with an optional backup, `larp move` and `larp report`, what to send when
  something goes wrong, and the known limits as they are today.

## 2.4.2 — 2026-12-18

- **The terminal opens again after a failed Ghostty start.** When Ghostty once quit at once (for
  example while a rice was being applied), LARP switched to foot for good, and foot started with an
  empty command: no terminal opened at all (Super+Enter, Ctrl+Alt+T, the dock, the LARP menu).
  foot now opens a shell, and a mode taken after a failed start is no longer kept forever: Ghostty
  is tried again after 30 minutes or at the next LARP start. `larp check` says when it happens.
- **Title bar buttons act on their own window, by address.** `larp-windows` reads `--cursor`
  anywhere in its arguments, never takes an option for a window, and the hide and close buttons pass
  the window under the pointer by address instead of relying on the focus. A dispatch Hyprland
  refuses is now written to `~/.cache/wsl-desktop/windows.log` (in `larp report`).
- **No more stuck clicks after hiding a window from its title bar.** The title bars (hyprbars from
  the v0.57.0 tag) kept the release of the hide button armed: back on screen, the window's next
  click stayed "held down" (a selection or a drag that would not end). LARP builds them with the
  two input fixes of hyprbars' newer source; `larp update` rebuilds them once.
- The shortcuts list says that Super+Down also hides a window: Windows may keep Super+H for voice
  typing.

## 2.4.1 — 2026-12-16

- **Red "Invalid keyboard layout passed" bar fixed.** Updating LARP with a language chosen in LARP
  Setup (2.4.0) could write hyprctl's "HYPRLAND_INSTANCE_SIGNATURE not set!" as the keyboard
  layout in `settings.lua`, and Hyprland showed a red error bar at the top of the desktop. Settings
  no longer takes an error message for a Hyprland value (the layout falls back to the saved one,
  then "fr"), and `larp update` rewrites Settings' block, which repairs an instance already hit.

## 2.4.0 — 2026-12-11

- **Claude Desktop changes show live.** When Claude writes, deletes or undoes a file of the rice
  that is on your desktop, LARP's live preview starts by itself if it was not running, and Claude's
  tool answer says LIVE (or NOT SHOWN YET, with the button to press). Claude no longer asks you to
  type `rice dev` in a terminal.
- **claude.ai and other chats:** copying a code block alone (its own Copy button) now says so and
  shows how to copy the whole answer, instead of doing nothing.
- **Pictures and fonts, per rice, made clear.** *Choose files…* opens the Windows file picker on
  your Pictures; each folder of the rice has its section (Wallpapers, Fonts, Icons) with *Open this
  folder in Windows*: files dropped there show in the app in a few seconds. SVG files go to icons.
- **"Where does it come from?"** replaces "Who made it?": I made it, a free pictures site (the
  license is found from the link: Unsplash, Pexels, Pixabay), a game/anime/film or fan art (kept
  *Just for you*), I don't remember. Tiles show *Where from?* or *Just for you*.
- **Your wallpaper from Settings no longer hides the rice's silently.** A wallpaper chosen in
  Settings › Appearance wins over every rice's own; Make a rice now says so on the rice's page with
  *Show the rice's*, and *Use as wallpaper* lifts it.
- Stopping a chat session also stops its clipboard watcher on Windows (it used to wait for the next
  copy). The Windows file picker comes to the front.
- The activity panel no longer shows raw script lines when the live preview stops, nor pacman's
  "up to date -- skipping" lines.
- **LARP in French or in English.** Settings, the quick settings, the dock's menus, search,
  Activities, the LARP menu and its shortcuts list, LARP's notifications and the LARP window's
  start screen now speak French when Settings › Region & Language is French (English otherwise).
  The installer has **EN / FR** buttons at the top right: a new LARP gets that language, and an
  update can switch an installed LARP to it (*LARP in French* in Options).
- **Lighter backups, and optional.** The backup made before an update no longer holds the
  downloaded packages and is compressed: about 3 GB instead of 6. The installer's Options have
  *Backup before the update (advised)*, which can be turned off (`larp update -NoBackup`).
- The installer says "LARP" instead of the WSL instance's internal name (`LARP-Full-WSL` on PCs
  that had LARP before the Box, `LARP-Arch` otherwise).

## 2.3.0 — 2026-12-11

- **Make a rice guides you step by step**, in English or French (it follows LARP or Windows, with
  an EN/FR switch). A rice's page shows one **next step**: *What do you use?* (Claude Desktop,
  claude.ai, ChatGPT, Gemini, Le Chat, an agent, another chat; free accounts work, the easiest is
  marked), then that AI's steps. With a chat in the browser, the **YOUR TURN** box of `rice chat`
  now shows in the app itself, with buttons instead of keys (copy again, screenshot for the AI,
  apply, undo, something is wrong, new chat, I'm done): no terminal any more. Claude Desktop gets
  a 4-step guide (connect, reopen, Ctrl+V, watch) and an agent its buttons (VS Code, terminal,
  folder). Before you start, it says your desktop shows the rice during the session; at the end
  *Done, keep this look* or *Done, back to <the look from before>*.
- **Your pictures and fonts, in the app.** *From my pictures* shows the newest pictures of your
  Windows Pictures, Downloads and Desktop to pick from; *Paste a copied picture* takes a copied file
  or image; a link works too. Each picture can become the wallpaper, be sent to the AI (a note in
  the clipboard), be removed, and get its credits in two clicks (Me, Unsplash, Pexels, CC0,
  CC BY 4.0, I don't know). A picture copied during a chat is offered at once.
- **Share it** in three steps (preview, check, export).
- `rice new --like base` and the template now credit the wallpaper by its path, so its credit
  is found again.
- **The installer shows every step as it goes.** Under the step that runs, `LARP-Setup.exe` now
  lists its detailed steps one by one (Arch download, pacman keys, packages with their `n/m`
  counter, the aquamarine build, extensions, the look…), each with its time, in French or English.
  The percentage follows these steps instead of the clock alone, and never goes back. The log
  beside them is clean (no more color codes from the scripts inside Arch) and **Copy the log**
  puts all of it on the clipboard, to paste to whoever helps you or to your AI. When something
  fails, the window says during which step, and `install.log` ends with every step and its time
  (`<- stopped here` on the one that failed).

## 2.2.0 — 2026-12-09

- **A real installer: `LARP-Setup.exe`.** One file in each release, LARP inside: double-click it,
  no zip to extract, no console. Its window, in the "Jade & Tide" look and in French when Windows
  is in French, goes Welcome › Options › Installation › Done: it checks your PC (Windows, WSL,
  virtualization, space, an open LARP window), lets you choose the disk (cards with free space,
  SSD or HDD), your Linux name and whether to add Ricing, then shows each step, a percentage and
  the log live beside them. It ends with *Open LARP*, *Restart now* when Windows must
  restart, or what went wrong in plain words with *Make a report* and *Open the log*
  (`%LOCALAPPDATA%\LARP\install.log`, now also in `larp report`). The same file updates an
  installed LARP, a backup first. Not signed yet: Windows warns the first time (*More info › Run
  anyway*). `Install LARP.cmd` (clone or source zip) opens the same window; with options it runs in
  the console as before. Decision 0020.
- **Make a rice is now a real app**, pinned to the dock on the left with its own icon (a rice bowl
  and a brush, in Jade & Tide). It lists your rices with their previews and makes a new one in four
  steps: a name, where it starts from (a copy of Jade & Tide, the blank template or any rice),
  your idea, your AI. Then, on one of your rices: put it on your desktop, **live preview** (each
  saved change shows at once), work on it with claude.ai (a free account works), ChatGPT, Gemini,
  Le Chat, Claude Desktop (connected from the app), an agent or by hand, **undo the AI's last
  change**, **versions** (one saved before each AI session, restore any of them), name and
  description, a preview screenshot, check, export to Documents, duplicate, delete. **Back to Jade
  & Tide** is always one click away, an activity panel shows what each button did, and
  *How it works* explains the ways. Shared rices install from the same window. `rice make --menu`
  keeps the old dialogs.

## 2.1.7 — 2026-12-09

- **`rice chat` is simpler to follow** (Make a rice › a chat in the browser, the way for free
  accounts): one **YOUR TURN** box at a time says the single thing to do (paste and send, copy the
  AI's answer, or look at LARP), in French when Windows or LARP is in French (`--fr` / `--en`), and
  the AI is asked to answer in French too. No more editing the last line of a message: the AI asks
  what you want, key **i** asks here what to do with your image and who made it, key **n** asks what
  to do next.
- **Fixed** text pasted or typed in the `rice chat` window firing one key per letter (screenshot,
  undo, apply, new chat, quit…): keys now work only pressed alone, and the window says to paste
  nothing there. **Fixed** LARP's own screenshot sometimes seen as an image to add (it became a
  wallpaper with key i).

## 2.1.6 — 2026-12-08

- **Fixed** LARP loading forever when Hyprland cannot start: the window now shows Linux's last
  lines and closes, instead of waiting. The usual cause is a WSL older than 3.0.5, whose kernel
  has no GPU render node (`/dev/dri/renderD128`): Hyprland stops with `CBackend::create()
  failed!`. The installer now needs WSL 3.0.5 or later (it offers `wsl --update`), the session
  says so in plain words, and `larp check` checks the render node.

## 2.1.5 — 2026-12-08

- **Ghostty on the GPU on older PCs too**: on some GPUs (old AMD APUs on the legacy driver branch)
  the Windows driver lacks one Direct3D 12 feature, so LARP gets OpenGL 4.2 and Ghostty was drawn
  by the CPU. The missing piece is an OpenGL extension Ghostty never uses: `larp-terminal` now
  sees it and starts Ghostty on the GPU with OpenGL 4.3 forced, checking that it really draws
  (else the CPU, else foot, as before). PCs set to the CPU by 2.0.1 try again by themselves.
  Programs started in a CPU-drawn terminal get the GPU again. New: `larp-terminal --test` tries
  each way in its own window and writes the report; `larp-terminal --use MODE` forces one.
- **Fixed** the installer trying to update (and back up) an instance left by an install that
  failed half-way: registered in WSL but without its disk. It is now unregistered and made again
  (nothing was in it).
- **SSD or HDD**: the disk question shows each disk's type, and warns before using a hard disk,
  where LARP is much slower. `larp move` also moves WSL's swap file when the installer had put it
  next to the instance.
- **`larp report`**: writes `LARP-report.txt` on the Desktop with what is needed to see why LARP
  does not start (Windows, GPU, virtualization, WSL, the window's log, Hyprland's and LARP's logs,
  the health check), each part with a time limit. It only reads.

## 2.1.3 — 2026-12-08

- **Clearer** when the PC's virtualization is off (WSL's `HCS_E_HYPERV_NOT_INSTALLED`): the
  installer warns before downloading anything, and if WSL refuses, it lists the steps (Virtual
  Machine Platform, Task Manager's *Virtualization*, SVM / VT-x in the BIOS) instead of a wrong
  "WSL 2.4 or later is needed".

## 2.1.2 — 2026-12-08

- **Fixed** a misleading "WSL 2.4 or later is needed" when WSL had just turned on a Windows
  feature it needs and Windows must restart: the installer now says to restart Windows and run
  Install LARP again.

## 2.1.1 — 2026-12-08

- **Fixed** the installer stopping at once with `larp list failed` on a PC without any WSL
  distro yet: `wsl -l -v` exits with an error there, and that error was taken as `larp`'s.

## 2.1.0 — 2026-12-08

- **LARP on another disk**: with more than one disk, the installer asks which one (or
  `-Location D:\LARP`) and checks its free space. The instance, its backups and WSL's swap file
  (`.wslconfig`) then go there, so a PC with about 1 GB free on C: can install LARP.
  `larp move -To D:\LARP` moves an installed instance and its backups without reinstalling
  (`wsl --manage --move`); `larp list` shows where each instance is.

## 2.0.1 — 2026-12-08

- **Fixed** the terminal opening then closing at once on some PCs: Ghostty draws with OpenGL 4.3,
  and the OpenGL LARP gets from the PC's GPU through WSL depends on the GPU and its Windows
  driver. The terminal now starts through `larp-terminal` (shortcuts, dock, LARP menu): Ghostty on
  the GPU, else Ghostty drawn by the CPU, else foot, chosen once per PC with a notice saying why.
  Its messages go to `~/.cache/wsl-desktop/terminal.log`; `larp-terminal --report` writes a
  readable report (also in the Windows user folder), and `larp check` shows the OpenGL version.
- **README**, English and French now the same page: install in three steps near the top, *What
  you get* without repeats, the shortcuts to leave LARP (Ctrl+Alt+Tab) and see notifications
  (Super+M), the two GPUs, the real disk space (16 GB), an FAQ, honest wording on free AI plans
  and untested GPUs.
- **Maintenance** ([0019](docs/decisions/0019-maintenance.md), [MAINTENANCE.md](docs/MAINTENANCE.md)):
  the Arch pin in one file (`distros/arch/pins.env`); `larp update` brings an instance forward to
  a newer pin after its backup, never back; a weekly `upstream` workflow builds LARP's Arch side
  on the pin and on today's Arch and keeps an `upstream` issue up to date; Dependabot for the
  GitHub Actions; a *Broken after an update* issue form. The watch prepares the pin move on the
  branch `upstream/pin`; a new `VERSION` on `main` is tagged and released by CI.

## 2.0.0 — 2026-12-06

**One LARP: Arch Linux and Hyprland on your GPU, in a Windows window, installed in one click.**
LARP Lite (XFCE) and LARP Full on a virtual machine are set aside in `legacy/`
([decision 0017](docs/decisions/0017-box-and-extensions.md)).

- **LARP on WSL, on the GPU** ([0014](docs/decisions/0014-hyprland-gpu-in-wsl.md),
  [0015](docs/decisions/0015-larp-on-wsl.md)): Hyprland 0.57 headless on the GPU through WSL, shown
  by `LARP.exe` (resize, F11 full screen, clipboard with Windows, sound, reconnection), with the
  LARP icon on the Desktop and in the Start menu. Both GPUs of a laptop used as on a native system.
- **The Box** ([0017](docs/decisions/0017-box-and-extensions.md)): **`Install LARP.cmd`**, a
  one-click installer; LARP's own WSL instances (`LARP-Arch`), packages pinned to one day of the
  Arch Linux Archive; the `larp` command on Windows (`list`, `check`, `backup`, `update`,
  `restore`, `ext`, `uninstall`) with a backup before every update; your other distros never
  touched. **Extensions** (`extension.toml`, `larp ext`), Ricing the first one.
- **"Jade & Tide", a finished desktop with Ubuntu's ergonomics**
  ([0018](docs/decisions/0018-ubuntu-ergonomics.md)): a dock that is also the taskbar, Activities
  with search, an apps grid, quick settings, a date menu with notifications, GNOME's Alt+Tab,
  window snapping, a Settings app, Ubuntu's shortcuts; Ghostty with starship and fastfetch; everyday
  apps dressed (Firefox, GTK, Qt, Text Editor, Papers, Resources…).
- **Rices with any AI** ([0007](docs/decisions/0007-working-with-ai.md)): **Make a rice** in the
  LARP menu (no command); `rice chat` for any chat in a browser (claude.ai Free, ChatGPT, Gemini,
  Le Chat…: copy the answer, LARP does the rest, screenshots and images in two keys); `rice connect`
  for Claude Desktop and `--print` for other MCP apps; `rice ai`; guides
  [AI-RICING.md](docs/AI-RICING.md) and [AI-RICING.fr.md](docs/AI-RICING.fr.md).
- **Docs**: a new README for friends (screenshots, quick start, French version), what LARP is for
  ([VISION.md](docs/VISION.md), [WHY.md](docs/WHY.md)), the rice format ([RICES.md](docs/RICES.md)),
  the ricing tools ([TOOLS.md](docs/TOOLS.md)).

Upgrading from 1.x: LARP 2 is a new install (`Install LARP.cmd`); LARP Lite's `WSL-Desktop`
instance is left as it was.


## 1.5.0 — 2026-11-28

**WSL Desktop becomes LARP — Linux Aesthetic Rice Playground**, with two engines: **LARP Lite** (this
desktop, in WSL) and **LARP Full** (a virtual machine for GPU-based tools, in progress). Why: see
[docs/decisions/0001](docs/decisions/0001-purpose-and-name.md).

- **The reasons behind the project, written down**: [docs/decisions/](docs/decisions/README.md) — one
  record per important choice (engine, transport, rice format, sharing, clipboard, widgets, AI
  workflows, Hyprland in WSL, LARP Full, names, Ubuntu 26.04) with context, alternatives and
  evidence; [docs/HISTORY.md](docs/HISTORY.md), the story in order; [ROADMAP.md](ROADMAP.md).
- **Hyprland in WSL investigated**: four probes (`tools/hyprland/`) show why Hyprland and other
  GPU-based tools cannot run properly in WSL (no GPU buffer sharing, placeholder render device,
  Wayland features missing in WSLg; containers inherit the same limits) —
  [0008](docs/decisions/0008-hyprland-on-wsl.md).
- **New name everywhere people see it**: README, banner (`tools/make-banner.py`), docs, window title
  and taskbar name **LARP Lite**, shortcuts **LARP Lite** (the old "WSL Desktop" ones are removed),
  installer and `rice` messages. The Claude Desktop connector is now **larp**: run `rice connect`
  again (it replaces the old `wsl-desktop` entry). Internal names are kept so nothing breaks
  (`WSL-Desktop` distro, `wsl-desktop` folders, `rice`) — [0010](docs/decisions/0010-visible-and-internal-names.md).
- **Visual identity "Jade & Tide"** ([docs/BRAND.md](docs/BRAND.md),
  [0012](docs/decisions/0012-visual-identity.md)): night tide and jade mist joined by a thread of
  gold. New logo and app icon (pearl "L", gold cursor, prompt `>`, the two ribbons; each size drawn
  for itself, clean down to 16 px) for the shortcuts, window and taskbar; three wallpapers drawn from
  code — **Jade & Tide** (the new default), **Tide**, **Jade** (2560×1600); README banner; an identity
  board. The default desktop takes the palette: title bar, menus (thin gold border), panel, terminal
  colors. Everything is regenerated by `tools/make-icon.py`, `make-wallpaper.py`, `make-banner.py`,
  `make-board.py` on top of `tools/brand.py`. The shortcuts' icon file is named after its content, so
  Windows shows a new icon right away instead of a cached old one.
- **Repository renamed `petishorus/larp`** (GitHub redirects old links and clones; `update.ps1` also
  points existing clones at the new name).
- CONTRIBUTING: a design change comes with a decision record.

## 1.4.0 — 2026-11-25

Rich rices made easy — for everyone, with any AI (free accounts included).

- **eww kit** (`linux/eww-kit/`): ready-made, tested widgets to assemble instead of writing — bar pieces (workspaces, clock, system line, power menu), cards, rings, gauges, big clock, weather, calendar, processes, network, dock and launch cards — all themed by a few `$kit-…` colors. `rice kit <name>` copies / updates it in a rice; reference `KIT.md`.
- **`rice new <name> --widgets`**: a rice that already has a top bar, a dock and desktop cards built from the kit. **`rice new <name> --like <rice>`**: start from a copy of an existing rice (credits kept).
- **`rice connect`: Claude Desktop works on your rices directly.** A local MCP server (`linux/rice-mcp.py`, run through `wsl.exe`, stdlib only) gives any model the tools an assistant with a terminal has: guide (full documentation), list / create rices, list / read / write / delete files (inside the rice only, built-in rices read-only, backups and undo), check, logs, installed themes / icons / fonts / tools, apt lookups, downloads, sha256, kit update. `rice connect` adds it to Claude Desktop's config (Store version too), keeping other servers. It never drives the desktop.
- **`rice ask` / `rice take`: a plain AI chat (claude.ai, any model, free accounts included) can do everything an assistant with file access does.** `ask` copies to the clipboard the answer format, the full documentation (guide, recipes, kit, components, helpers, a complete example rice), what is installed (themes, icons, cursors, fonts, tools), recent `rice apply` and eww errors, every text file of the rice and the check result; `--update` resyncs the same chat, `--file` sends files it asks for. `take` writes and deletes the files of the answer (inside the rice only, never the kit), checks them, flags apt packages that do not exist, says when `rice apply` is needed, and keeps a backup (`--undo`).
- **`rice get <name> <url> <assets/…/>`** downloads an image, font or config into a rice (type and size checked, credits template printed); **`rice sha <url>`** gives the sha256 for `[[download]]`.
- **`rice check` lints eww**: CSS properties GTK3 rejects (which disable the whole `eww.scss`), `#rrggbbaa`, negative margins, labels cut by letter-spacing, window names clashing with CSS classes, unbalanced parentheses, windows of `[eww] open` that do not exist, missing scripts, includes and imports.
- Rice template: a short step-by-step `CLAUDE.md` and **`RECIPES.md`** (palette, wallpapers, a new card, a vertical bar, themes and fonts, prompt, what-I-see → fix table), so smaller models follow exact steps.
- **`rice dev`** shows exactly the windows of `[eww] open` after every save — new, renamed or removed windows included, no restart, no leftover window — and follows changes of that list in `rice.toml`.
- Kit details from the first real tests: the `--widgets` starter hides the XFCE panel and the Plank dock and keeps windows clear of the bar and dock; `kit-clock :vertical true` for side bars; opaque power menu.
- `rice take` and `check` while you work: a missing preview is a note, not a failure (still required to share). `rice take --as <path>` writes a single copied code block; chat answers are read however the app copied them, and damaged ones are refused.
- `rices/command-center`: fixed the issues the new lint found (cut labels, window/class clashes).
- Docs: README "With an AI" (three ways), docs/RICES.md, CLAUDE.md, CONTRIBUTING, `/new-rice`, rice template; `rice` help lists every option.
- Default picom: no shadow or rounded corner on dock / desktop windows (eww bars and cards draw their own).
- `tools/probe-hyprland.sh`: experimental test of Hyprland nested in WSLg, for a throwaway Ubuntu 26.04 instance.

Tested end to end on Windows 11 with Claude Desktop (Sonnet, via `rice connect`) and claude.ai (Sonnet, via `rice ask` / `rice take`).

## 1.3.3 — 2026-11-22

- **Fixed** the Windows screenshot tool (and other apps using the clipboard) could fail while WSL Desktop was open: the clipboard watcher read the Windows clipboard several times a second. It now watches the clipboard's change counter, which needs no access, and reads the text once after each change.

## 1.3.2 — 2026-11-22

- **Fixed** pasting from Windows into the desktop: WSLg sometimes announces the Windows text but hands over an empty one. The clipboard sync now reads the Windows clipboard directly (a small PowerShell watcher); WSLg stays the fallback. Copying from the desktop to Windows is unchanged.

## 1.3.1 — 2026-11-22

- **Fixed** copy and paste with Windows could stop working: the clipboard sync sometimes started before the desktop accepted connections and quit at once, and quit on any hiccup. It now waits for the desktop, survives hiccups, runs once per desktop, and is (re)started with every session.
- `rice dev` reloads eww when it starts (it could show the config of the last apply).
- AI notes: eww labels with letter-spacing need `:show-truncated false`; `eww.scss` is GTK3 CSS (one unsupported property disables the whole file).

## 1.3.0 — 2026-11-22

Your rice in its own GitHub repository, public or private.

- **Private repositories**: `rice install` / `rice update` try without a password, then use the GitHub sign-in of Git for Windows (Git Credential Manager) — friends invited to a private repository install it like a public one. Clearer error with what to do when it fails.
- **`rice export <name> <folder>`**: copies your rice into a folder of its own (typically a clone of its GitHub repository) with a README (preview + install command, filled from the repository) and a `.gitignore`.
- `rice apply/dev --from` remember the folder: `rice shot` copies `preview.jpg` back to it.
- Docs: *Your rice = your GitHub repository* in docs/RICES.md (the recommended way to work and share), README, CONTRIBUTING, rice template `CLAUDE.md`.

## 1.2.2 — 2026-11-22

- **Edit a rice from a Windows folder** (Claude Desktop and other Windows tools cannot open WSL folders): `rice apply <name> --from <folder>` copies it in and applies it; `rice dev <name> --from <folder>` copies every change within a second and shows it live. Windows paths (`C:\…`) accepted. Documented in docs/RICES.md, the README and the rice template's CLAUDE.md.

## 1.2.1 — 2026-11-22

Fixes from a full review, safer for AI assistants, and a new README.

- **Fixed** `rice install <folder>` could delete the rice when the folder was the installed rice itself; the old version is now replaced only once the new copy is complete.
- **Fixed** `rice update` after installing from a relative path (the source is stored as an absolute path).
- **Fixed** `rice info` crashed on a rice with `[eww]` but no `requires`.
- **Fixed** `rice dev`: wallpapers fetched by `[[download]]` are shown; eww windows of the rice are opened (not only the daemon).
- **Safer**: `rice dev` and `rice shot` only run in a terminal inside the desktop. Before, they also ran from VS Code or Windows Terminal (WSLg sets `DISPLAY` everywhere) and could capture or change the wrong screen.
- `rice new` sets `author` from your git name, and explains the order apply → dev → shot → check.
- `tools/check.sh` = the CI: adds ShellCheck, Python syntax and a test of the `rice` commands (new, check, info, install, update, remove, desktop-only guard).
- AI notes (`CLAUDE.md`, rice template, `/new-rice`): never run `rice apply/dev/shot` for the user; `command-center` as the widget example.
- Sharing: CONTRIBUTING starts with the simplest path (your own repository + a *Propose a rice* issue); a fork pull request is the option.
- README: new banner, showcase of the rices, *Get started* and *Make your own rice* sections; better `base` preview.

## 1.2.0 — 2026-11-22

Rices become easy to make, share and install.

- **Rice format v2**: a folder with `rice.toml` (description and settings), `preview.jpg`, optional `assets/` and `apply.sh`. Old rices (apply.sh only) still work.
- **New commands**: `rice install <owner/repo | link | folder>` (checked, shows what it installs, asks first), `rice update`, `rice remove`, `rice info`, `rice shot` (preview), `rice check`.
- **Big files** declared as `[[download]]` with a sha256: fetched at apply time, verified, cached — never committed.
- **Window colors** set by the rice (`[window]`).
- **Gallery** of rices in the README, generated from `rices/*/rice.toml`.
- **Live mode** `rice dev <name>`: every saved change (rice.toml, eww widgets, wallpaper, CSS, picom) shows at once, without restarting the desktop.
- **Components** a rice can require: `eww` (widgets, built automatically), `bspwm`, `i3`, `polybar`, `rofi`, `dunst`, `conky`, `feh`.
- **New rice `command-center`**: red tactical dashboard made with eww (top bar, giant clock, telemetry, launch cards, system panel).
- **AI-friendly**: `CLAUDE.md` / `AGENTS.md`, a `CLAUDE.md` in every new rice, Claude Code `/new-rice` command, `rice edit`.
- **Contributing**: guide `docs/RICES.md`, `CONTRIBUTING.md`, pull request and issue templates, CI checks every rice and the gallery.

## 1.1.0 — 2026-11-22

The desktop now opens through **WSLg** by default: smooth, sharp, in a clean window.

- **WSLg transport (default)**: the desktop runs in Xephyr, inside a window shown by WSLg. Much smoother than Remote Desktop, which stays available (`-Transport rdp`, Start menu entry).
- **Own window**: slim dark title bar with icon, minimize / full screen / close; move by the bar, resize by the edges; size and position remembered.
- **Full screen**: bar button, double-click, or `Ctrl`+`Alt`+`F`; mouse at the top shows an *Exit full screen* button.
- **Sharp on scaled screens**: optional WSLg setting offered by the installer (`-Sharp` / `-NoSharp`), detected automatically by the desktop.
- **Clipboard** shared with Windows (text); `Ctrl`+`V` pastes in the terminal.
- **Taskbar icon**: WSL Desktop's icon instead of the penguin.
- **Dock** follows window size changes.
- **Optional Firefox** inside the desktop (`-Firefox`, or `wsld-firefox`), from Mozilla's packages (Ubuntu's snap works badly in WSL).

## 1.0.0

First version.

- **Default look, macOS-like**: dark WhiteSur theme, slim top bar, centered Plank dock with zoom, window buttons on the left, rounded corners and shadows (picom), custom wallpaper.
- **Desktop**: XFCE in WSL (Ubuntu 24.04), opened from Windows through xrdp (port 3390) in a window, without a login screen.
- **One-command install** (`windows/install.ps1`): WSL, Ubuntu, systemd, Linux user, desktop, "WSL Desktop" icon, automatic login. Scaling and window size detected from Windows.
- **Dedicated instance**: installs into its own `WSL-Desktop` distro; personal distros are never reused or modified without explicit consent.
- **Re-runnable / updates**: the installer detects and keeps what exists (distro, previous install, active rice, window size, saved login). `update.ps1` pulls and reinstalls; `-Quick` skips packages for fast testing; installed version is recorded.
- **Native-looking launcher**: window titled "WSL Desktop" with its own icon, keeps WSL running during the session and releases it on close; reopens the desktop automatically after a rice is applied from inside it.
- **Window / full screen**: `Ctrl`+`Alt`+`F` inside the desktop reconnects in the other mode at the right size (session kept); default chosen with `-Fullscreen` / `-Windowed`, plus Start menu entries.
- **Windows browser integration**: links open in the default Windows browser (`wslview`).
- **Rice system**: `rice` command (`list`, `apply`, `reset`, `current`, `new`, `log`), commented template, managed files cleaned up when switching rices; a rice can also pick its own window manager (`set_session`).
- **Example rice `hacker`**: Tokyonight Green/Black, Kali-style bar, neon glow, Kali-style prompt, fastfetch, rotating matrix wallpapers.
- **Reliability**: interrupted package installs repaired automatically, install stops on package errors, CI checks (shell syntax, ShellCheck, config generation, PowerShell 5.1 parsing) on every push, `tools/check.sh` before committing.
- **Fixes built in**: black screen caused by WSLg (session forced to X11), unused GNOME services disabled, `Alt` shortcuts (usable in windowed mode).
