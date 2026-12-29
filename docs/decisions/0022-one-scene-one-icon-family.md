# 0022 — One scene and one icon family for "Jade & Tide"

**Status:** accepted (2026-12-27) — keeps the direction and the palette of
[0012](0012-visual-identity.md), replaces its drawings; its logo replaced by [0024](0024-nakaniwa.md)

## Context

The palette of 0012 held up well, the drawings did not. The logo was a picture full of small parts
(ribbons, moon ring, stars, a double frame) that turned to mud below 48 px. The wallpaper showed crossed
ribbons and clouds: pretty on its own, busy behind windows. The LARP menu mixed icons from several sets.
The installer, the start screen, the banner and the desktop looked like cousins, not like one program.
The owner asked for a project as finished and professional as possible in its looks, everywhere, GitHub
included.

## Decision

- **One scene.** A moonlit sea, jade peaks in the mist, two waves of satin, a jade hill edged with a
  gold thread. The wallpaper, the start screen, LARP Setup's header, the banner and the social preview are
  made from it. The start screen shows the wallpaper exactly where the desktop will, so the desktop
  appears in place instead of replacing another picture.
- **The logo as vectors** (`assets/logo/*.svg`): the same three shapes as before, on the scene reduced to
  a tide, a hill and a thread; a simpler drawing at 40 px and less; the shapes alone for bars; a
  one-color version.
- **One icon family for LARP's own entries**, where the tile's color says what the entry is about
  ([BRAND.md](../BRAND.md), *Icons*). Applications keep their own icons, and the dock keeps the owner's choices.
- **Pictures on GitHub made by scripts**: same frame, same size, same windows in each, in English and in
  French. The banner carries only the name, so both READMEs share it.
- Everything is still drawn from code, with nothing taken from elsewhere.

## Consequences

- A new entry in the LARP menu needs an icon of the family: add it to `tools/make-menu-icons.py`.
- When the base look changes, take the screenshots again ([DEVELOPING.md](../DEVELOPING.md), *Pictures*).
- The ribbons, clouds, flowers and corner ornaments of 0012 are gone from `tools/brand.py`.
- Rices are not concerned: they may look like anything.
