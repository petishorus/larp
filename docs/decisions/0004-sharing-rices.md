# 0004 — Each rice lives in its own GitHub repository

**Status:** accepted (1.3.0, 2026-11-22)

## Context

Classmates make their own rices, often with Claude Desktop, which cannot open WSL folders
(`\\wsl…`). Rices may use images under copyright (personal use) and must stay private then. The
author reviews official rices.

## Decision

- **Recommended: one rice = one GitHub repository** of its owner, public or private.
  `rice export <name> <folder>` prepares it (README, `.gitignore`); others install it with
  `rice install owner/repo`. Private repositories work: an anonymous clone first, then the Windows
  Git Credential Manager (`git-credential-manager.exe` of Git for Windows).
- **Edit from Windows**: `rice apply/dev <name> --from <Windows folder>` copies the folder in and
  follows every change within a second; `rice shot` copies the preview back.
- **Official rices**: a "Propose a rice" issue linking the repository (simplest), or a fork + pull
  request. The CI checks every rice and the gallery.

## Alternatives considered

- *All rices in the main repository*: heavy, mixes licenses, and private rices impossible.
- *Editing inside WSL only*: impossible for Claude Desktop and other Windows tools.

## Consequences

- A rice can be versioned, shared and kept private like any project. Copyrighted art stays in
  private repositories with `license = "proprietary, personal use"`.
