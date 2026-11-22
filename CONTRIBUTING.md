# Contributing to WSL Desktop

Thanks for helping! You never need write access to this repository.

- [Add your rice to the gallery](#add-your-rice-to-the-gallery)
- [Improve WSL Desktop itself](#improve-wsl-desktop-itself)
- [Report a problem or suggest an idea](#report-a-problem-or-suggest-an-idea)

## Add your rice to the gallery

Rices in `rices/` ship with WSL Desktop and appear in the README gallery.

**First, make it and check it** (guide: [docs/RICES.md](docs/RICES.md)):
`rice new my-rice` → `rice apply my-rice` → `rice dev my-rice` (edit live) →
`rice shot my-rice` (preview, inside the desktop) → `rice check my-rice` must say `[ok]`.

Then choose how to send it:

### Option A — share your repository (simplest, always works)

1. Create a GitHub repository (e.g. `my-rice`), put the **content** of
   `~/.config/wsl-desktop/rices/my-rice/` in it (without `.source`), and push it:
   ```bash
   cd ~/.config/wsl-desktop/rices/my-rice
   rm -f .source && git init -b main && git add -A && git commit -m "my-rice 1.0.0"
   git remote add origin https://github.com/<you>/my-rice.git && git push -u origin main
   ```
2. Anyone can now install it: `rice install <you>/my-rice`.
3. To get it into the official gallery, open a *Propose a rice* [issue](../../issues/new/choose)
   with the link (or just send it to the maintainer). The maintainer checks it, tries it and adds it.

### Option B — pull request from a fork

If forking is possible for you (button *Fork*, top right of the repository page):

1. Fork, then clone your fork:
   ```bash
   git clone https://github.com/<you>/wsl-desktop-larp.git
   cd wsl-desktop-larp
   git checkout -b rice/my-rice
   ```
2. **Copy your rice** into `rices/my-rice/` and update the gallery:
   ```bash
   cp -r ~/.config/wsl-desktop/rices/my-rice rices/
   rm -f rices/my-rice/.source rices/my-rice/CLAUDE.md
   python3 linux/ricekit.py check rices/my-rice
   python3 linux/ricekit.py gallery          # adds it to the README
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
- Light: compressed images, big packs in `[[download]]` (see [docs/RICES.md](docs/RICES.md#images-fonts-and-big-files)).
- Everything you did not make is credited, with a license that allows sharing.
- `apply.sh` (if any) only does what the rice needs, from trusted sources, and is readable.
- One rice per pull request.

## Improve WSL Desktop itself

1. Fork (or ask the maintainer for access), clone, create a branch (`git checkout -b fix/short-name`).
2. Change and test on your PC: see [Develop and test](README.md#develop-and-test)
   (`.\windows\install.ps1 -Quick`, then reopen WSL Desktop).
3. `bash tools/check.sh` must pass.
4. Push and open a pull request explaining **what** and **why**, with a screenshot for anything
   visible.

Conventions: English for code, comments and messages; PowerShell files in UTF-8 with BOM and CRLF
(`tools/check.sh` checks it); keep the installer safe to re-run.

## Report a problem or suggest an idea

Open an [issue](../../issues/new/choose): *Bug report* (with what you did, what happened, and the
output of `rice log` or the installer) or *Idea*.
