# Contributing to Nakaniwa

Thanks for helping! You never need write access to this repository. Please read the
[code of conduct](CODE_OF_CONDUCT.md) first; it is short.

- [Add your rice to the gallery](#add-your-rice-to-the-gallery)
- [Improve Nakaniwa itself](#improve-nakaniwa-itself)
- [Report a problem or suggest an idea](#report-a-problem-or-suggest-an-idea)

## Add your rice to the gallery

Rices in `rices/` ship with Nakaniwa and appear in the README gallery.

**First, make it and check it** (guide: [docs/RICES.md](docs/RICES.md)):
`rice new my-rice --like base` → `rice apply my-rice` → `rice dev my-rice` (edit live) →
`rice shot my-rice` (preview, inside the desktop) → `rice check my-rice` must say `[ok]`.

Then choose how to send it:

### Option A — share your repository (simplest, always works)

1. Give your rice its own GitHub repository (public or private) — the 3 commands are in
   [docs/RICES.md](docs/RICES.md#sharing-your-rice)
   (`rice export my-rice <clone folder>`, then commit and push).
2. Anyone with access installs it: `rice install <you>/my-rice` (and `rice update my-rice` later).
3. To get it into the official gallery, open a *Propose a rice* [issue](../../issues/new/choose)
   with the link (for a private repository, invite the maintainer).

### Option B — pull request from a fork

With the *Fork* button, top right of the repository page:

1. Fork, then clone your fork:
   ```bash
   git clone https://github.com/<you>/nakaniwa.git
   cd nakaniwa
   git checkout -b rice/my-rice
   ```
2. **Copy your rice** into `rices/my-rice/` and update the gallery:
   ```bash
   cp -r ~/.config/nakaniwa/rices/my-rice rices/
   (cd rices/my-rice && rm -f .source .from AGENTS.md CLAUDE.md RECIPES.md)   # notes for your PC and your AI
   python3 extensions/ricing/ricekit.py check rices/my-rice
   python3 extensions/ricing/ricekit.py gallery          # adds it to the README
   ```
3. **Commit and push**, then open the pull request on GitHub (*Compare & pull request*):
   ```bash
   git add rices/my-rice README.md
   git commit -m "Add rice: my-rice"
   git push -u origin rice/my-rice
   ```

The CI checks your rice automatically (format, preview, sizes, credits, script). The maintainer
then looks at the preview, tries it, and merges. Updates to your rice later: same steps, bump
`version` in `rice.toml`.

**What makes a rice accepted**
- It looks finished: consistent colors, readable text, works at 100 % and 200 % scaling.
- Light: compressed images, big packs in `[[download]]` (see [docs/RICES.md](docs/RICES.md)).
- Everything you did not make is credited, with a license that allows sharing.
- `apply.sh` (if any) only does what the rice needs, from trusted sources, and is readable.
- One rice per pull request.

## Improve Nakaniwa itself

1. Fork, clone, create a branch from `next` (`git checkout -b fix/short-name origin/next`): pull
   requests go to `next`, `main` holds the releases.
2. Change and test on your PC: see [docs/DEVELOPING.md](docs/DEVELOPING.md)
   (`powershell -ExecutionPolicy Bypass -File box\windows\install.ps1 -Dev`, then reopen Nakaniwa).
3. `bash tools/check.sh` must pass.
4. Push and open a pull request explaining **what** and **why**, with a screenshot for anything
   visible.
5. **A design choice** (new engine, new tool, a change of format, something that rules out an
   alternative): read the related record in [docs/decisions/](docs/decisions/README.md) first, and
   add a record (context, decision, alternatives, consequences) to the same pull request.

Keeping Nakaniwa up to date with Arch, Hyprland and WSL (the pinned packages, the weekly `upstream`
issue, moving the pin, releases) is in [docs/MAINTENANCE.md](docs/MAINTENANCE.md).

Conventions: English for code, comments and messages; PowerShell files in UTF-8 with BOM and CRLF
(`tools/check.sh` checks it); keep the installer safe to re-run.

## Report a problem or suggest an idea

Open an [issue](../../issues/new/choose): *Bug report* (with what you did, what happened, and the
output of `rice log` or the installer) or *Idea*. Reports and logs hold your Windows user name and PC
name: read them before posting. For a security problem, see [SECURITY.md](SECURITY.md).
