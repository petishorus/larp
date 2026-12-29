# 0024 — LARP becomes Nakaniwa

**Status:** accepted (2026-12-28) — supersedes the name in [0001](0001-purpose-and-name.md) and
[0010](0010-visible-and-internal-names.md)

## Context

"LARP" is a common word and a current meme: the project cannot be found by its name, and the name says nothing of
it. The owner wanted something memorable, a little Japanese. Since 2026-12-26 the repository is public, so the change
only gets harder with time.

## Decision

- **The name is Nakaniwa** (中庭, the garden inside a house): Windows is the house, the Linux desktop the garden you
  arrange. Line under it: *A Linux garden inside Windows*. The acronym is gone.
- **Everything is renamed, internal names too** (the owner's choice, against 0010's rule): two names, or three with
  `wsl-desktop`, would confuse whoever reads the code.

| Was | Is |
|---|---|
| `larp` (Windows command), `larp.ps1` | `naka`, `nakaniwa`; `naka.ps1` |
| `LARP-Setup.exe`, `LARP.exe`, `LarpView.cs` | `Nakaniwa-Setup.exe`, `Nakaniwa.exe`, `NakaniwaView.cs` |
| `%LOCALAPPDATA%\LARP`, `Programs\LARP` | `%LOCALAPPDATA%\Nakaniwa`, `Programs\Nakaniwa` |
| `larp-menu`, `larp-run`, `larp-stream`… | `naka-menu`, `naka-run`, `naka-stream`… |
| `wsl-desktop` folders, `WSLD_*`, `LARP_*` | `nakaniwa` folders, `NAKA_*` |
| output `LARP-1`, instance `LARP-Arch` | `NAKA-1`, `Nakaniwa-Arch` (new installs) |

- **An installed LARP is converted by the update**, after its backup: `box/linux/from-larp.sh` in the instance,
  `box/windows/from-larp.ps1` on Windows. LARP's own programs go only once the new window is built, so a failed update
  leaves them there.
- **Old names stay as links** for the rices already shared and the lines people wrote: the commands, the folders,
  `WSLD_ROOT`, `rofi/larp-menu.rasi`, `_G.larp_switcher`. A rice is never edited: it belongs to its author.
- **What cannot move stays**: the WSL name of an existing instance (WSL has no rename), its disk and its backups.
- **History keeps its words**: `legacy/`, records before this one, the changelog, old releases.
- **A new logo**, chosen by the owner among four series: 中庭 in plain gothic characters on the moon of the Jade & Tide
  scene, 中 alone at 40 px and less ([BRAND.md](../BRAND.md), *Logo*). It replaces the `L>` of 0022.
- `rice`, the rice format and "Jade & Tide" do not change.

## Alternatives

- *Rename only what people see*, as in 0010: less risk, but the owner prefers one name everywhere.
- *Komado, Tsuboniwa*: close to Komodo; harder to say and spell. *Hakoniwa*: taken by a Linux sandbox.

## Consequences

- `naka` is also a security tool for AI agents on PyPI (macOS and Linux). Ours is a Windows command, so they rarely meet;
  `nakaniwa` always works.
- Releases also carry the installer as `LARP-Setup.exe`, for the links already shared.
- GitHub redirects the old address as long as no new `petishorus/larp` exists.
- A backup from before 3.0.0 comes back as LARP: it opens as it was, and `naka update` converts it again.
- Looked up on 2026-12-29: no active "Nakaniwa" trademark (INPI, EUIPO's TMview, WIPO, USPTO), the word being common in
  Japanese; "NAKA" is an active one for software, France and the EU included. So the product is always written *Nakaniwa*,
  and `naka` is only its command. Free that day: `nakaniwa` on the AUR, nakaniwa.dev; .com, .org and .app belong to
  others. Not a legal opinion.
