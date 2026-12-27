# 0012 — Visual identity "Jade & Tide", drawn from code

**Status:** accepted (1.5.0, 2026-11-28) — replaces the first LARP logo of the same release; its drawings were
replaced by [0022](0022-one-scene-one-icon-family.md), the direction and the palette stay

## Context

The rename to LARP ([0001](0001-purpose-and-name.md)) needed a real identity, not just a new name:
a logo and app icon readable from 16 px, a README banner, a default wallpaper and default desktop
colors that look like they belong together. A first quick logo (white "L" and pink cursor on a
navy → violet → crimson gradient) worked but had no world around it.

The owner asked for a worked art direction inspired by two characters of *Genshin Impact*
(HoYoverse), Baizhu and Neuvillette: their colors and mood, not their images.

## Decision

- **Direction "Jade & Tide"**: the night tide (deep blues, glowing water, moonlight, periwinkle)
  meets the jade mist (stone pillars in fog, jade, mint, small living lights), joined by a thread
  of gold. Details and rules: [docs/BRAND.md](../BRAND.md).
- **Colors measured, not guessed**: dominant colors were extracted (k-means) from 13 pieces of
  official art the owner provided, then tuned for contrast on dark backgrounds. Blues came out
  around `#11236B`…`#4491E4`…`#89E5F4`, greens around `#1C4B62`…`#52A6A2`…`#A0D8B6`, plus gold,
  silver and lavender accents — the palette in BRAND.md is that set, named.
- **Everything drawn from code** (`tools/brand.py` + `make-icon.py`, `make-wallpaper.py`,
  `make-banner.py`, `make-board.py`): a small renderer (NumPy/SciPy/Pillow, supersampled shapes, soft
  glows, grain against banding) with reusable motifs — silk ribbons, gold-edged layered clouds,
  stone pillars, water orbs, moon, leaves, flowers, stars, mist.
- **Deliverables**: the logo and app icon (each icon size drawn at its own size), three wallpapers
  (`larp-jade-tide.jpg` — the default, `larp-tide.jpg`, `larp-jade.jpg`, 2560×1600), the README
  banner, an identity board, and the default desktop colors (title bar, menus, panel, terminal
  palette).
- **No game material in the project**: no image, character, emblem, logo or name from the game. The
  game's own symbols (element and constellation emblems, the characters' companions) were
  deliberately not reproduced; only generic motifs with a long public tradition (clouds, peaks,
  water, moon, leaves) are used, in original drawings.

## Alternatives

- **Using or tracing the official art**: impossible — HoYoverse owns it, and LARP is MIT-licensed
  and public.
- **A generic "tech" look** (neon, cyberpunk, terminal green): already the style of many rices
  (`hacker` is one), and it says "hacking", not "making a desktop beautiful".
- **Hand-drawn assets in an image editor**: nicer brush work is possible, but the files could not be
  regenerated at other sizes, reviewed in a diff, or extended by contributors; code keeps it
  reproducible.
- **Keeping the first logo**: readable, but with no world around it and colors (violet, crimson)
  that matched nothing else in the project.

## Consequences

- One coherent look from the Windows shortcut to the desktop: icon, window title bar, menus,
  terminal, wallpaper.
- `docs/banner.png` became `docs/banner.jpg` (131 KB instead of ~1 MB); the 1024 px logo is a
  256-color dithered PNG (~130 KB). The three wallpapers add about 2 MB to the repository.
- The old wallpaper `wsl-dark.jpg` is kept (existing desktops point to it until their next apply,
  and the rice template uses its own copy).
- The renderer needs NumPy and SciPy; they are only used by the brand tools, never at install or
  run time.
- New images (social preview, LARP Full splash screen, slides) should reuse `tools/brand.py`.
