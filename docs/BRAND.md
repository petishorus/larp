# LARP visual identity — "Jade & Tide"

<p align="center"><img src="brand-board.jpg" alt="Jade & Tide identity board" width="100%"></p>

**The idea:** two worlds meet. On one side the **night tide**: deep blue water under the moon,
glowing water, silver light, a few periwinkle flowers. On the other the **jade mist**: stone pillars
rising from the fog, jade and mint, small living lights. A **thread of gold** runs between them:
the thin lines of ornament that frame everything. Calm, elegant, a little magical: a playground for
looks, not a hacker terminal.

Why this direction, and what it is inspired by: [decision 0012](decisions/0012-visual-identity.md).

## Palette

| Family | Name | Hex | Use |
|---|---|---|---|
| Tide | Ink | `#0A1029` | deepest background |
| | Night | `#121D47` | surfaces, title bar, menus (`#10183A`) |
| | Royal | `#1F3F94` | deep water, shadows of blue shapes |
| | Azure | `#3479D0` | **primary blue**: selection, links, hover |
| | Hydro | `#4CC6EE` | glowing water, cyan |
| | Spray | `#A9F0F4` | highlights, foam, subtitles |
| | Silver | `#D9DEE9` | moonlight, body text on dark |
| | Periwinkle | `#9B93E8` | flowers, rare accent |
| Jade | Grove | `#0C2427` | deepest green |
| | Pine | `#1E5560` | deep teal |
| | Lagoon | `#3E9190` | teal |
| | Jade | `#5DBBA6` | **primary green**: success, the jade ribbon |
| | Mint | `#A6DCBC` | light green |
| | Celadon | `#D3EED9` | palest green, sheen |
| | Dendro | `#CDE46A` | living glow — small doses only |
| | Plum | `#7A6CA8` | muted violet — rare |
| Shared | Gold deep | `#9C7638` | shaded gold |
| | Gold | `#D7B46A` | **accent**: ornament lines, frames, cursor |
| | Gold light | `#F2DCA0` | gold highlights, stars, the thread |
| | Pearl | `#EEF3F8` | titles, the logo's "L" |
| | Mist | `#8A97B3` | secondary text |

Rules of thumb:

- Backgrounds are dark (Ink → Night on the tide side, Grove → Pine on the jade side). Light colors
  are for light: text, highlights, glows.
- **Gold is a line, not a fill.** Thin outlines, frames, a single thread, the cursor, small stars.
  Large gold areas look cheap.
- Blue and green are partners: use both, but let one lead in a given place.
- Dendro (lime) and Periwinkle are spices: a few leaves, a few flowers.
- Text: Pearl or Silver on dark, never pure white on large areas; Mist for secondary text.

## Default desktop colors (the base look)

| Where | Colors |
|---|---|
| Window title bar (`wsld-frame.py`, overridden by a rice's `[window]`) | bar `#0B1230`, text `#D9DEE9`, accent `#D7B46A` |
| Menus and app menu (`linux/base/gtk.css`) | background `#10183A`, text `#E6EBF5`, hover Azure `#3479D0`, thin gold border |
| Top panel | Ink at 72 % opacity |
| Terminal (`linux/lib.sh`) | background `#0D1330`, text `#D9DEE9`, cursor Gold `#D7B46A` |
| Terminal palette | `#1a2350 #e8788a #5dbba6 #d7b46a #4a8fe7 #9b93e8 #4cc6ee #d9dee9` / bright `#3a4677 #f29ba8 #a6dcbc #f2dca0 #8cc4ff #c2bcf5 #a9f0f4 #eef3f8` |
| Wallpaper | `assets/wallpapers/larp-jade-tide.jpg` |

Rices can of course look completely different; these are only the defaults.

## Logo and app icon

A **pearl "L"** whose foot ends in a **gold terminal cursor**, a **prompt `>`** in Spray, on a
tide → jade field crossed by the two ribbons and the gold thread, with a moon ring, a few stars and
a gold double frame. Read it as `L>` + cursor: a Linux prompt waiting for you.

- `assets/larp.png` (1024 px) for docs; `assets/wsl-desktop.png` (256) and `assets/wsl-desktop.ico`
  (16 → 256) for the shortcuts, window and taskbar (internal file names kept, see
  [0010](decisions/0010-visible-and-internal-names.md)).
- Every icon size is drawn at its own size, with less detail as it shrinks: from 48 px down there is
  no frame or stars, at 16 px only the monogram on its gradient.
- Do not recolor the glyphs, stretch the icon, or put it on a busy background without its rounded
  square.

## Type

- **Inter** (and Inter Display for big titles): UI, titles, docs images.
- **DejaVu Sans Mono**: terminals, code. Any clear monospace works in rices.

## Motifs

All drawn from code in `tools/brand.py` — reusable for new images:

| Motif | Function | Notes |
|---|---|---|
| Silk ribbon with twist and sheen | `ribbon()` | blue (tide) and green (jade), usually crossing, with the gold thread `line()` |
| Gold-edged cloud | `cloud()` | layered lobes, gold outline and seams, inner curls; `flip=True` mirrors |
| Stone pillar in mist | `karst()` | faceted, fading at its foot, gold or mint rim light, gold veins |
| Water orb | `orb()` | fresnel rim, highlight, tilted ring; `bubble()` for small ones |
| Moon | `moon()` | with halo; `ripples()` for rings and arcs around it |
| Leaves, flowers, stars | `leaf()`, `flower()`, `sparkle()`, `dots()` | small, glowing, never many |
| Mist bands, glows | `Scene.band()`, `Scene.radial()` | depth and light |
| Corner ornament | `filigree()` | for boards and banners |

## Files and how to regenerate them

```bash
python3 tools/make-icon.py        # assets/larp.png, assets/wsl-desktop.png, assets/wsl-desktop.ico
python3 tools/make-wallpaper.py   # assets/wallpapers/larp-jade-tide.jpg, larp-tide.jpg, larp-jade.jpg
python3 tools/make-banner.py      # docs/banner.jpg (README)
python3 tools/make-board.py       # docs/brand-board.jpg (this page)
python3 tools/make-showcase.py    # docs/showcase.jpg (old LARP Lite rices, used by tools/check.sh), from the rices' preview.jpg
```

`python3 tools/make-wallpaper.py tide 0.5 /tmp/t.jpg` renders one wallpaper at half size for a
quick look. Needs Python 3 with Pillow, NumPy and SciPy, and the Inter font
(`apt install fonts-inter`).

## Inspiration and rights

The palette and mood were studied from official art of two characters of the game *Genshin Impact*
(HoYoverse): the colors were measured on that art, and some motifs echo common traditions it also
draws on (auspicious clouds, stone peaks, water and moonlight). **No image, character, emblem, logo
or name from the game is used** in LARP: every picture here is original, drawn by the scripts
above, and published under the project's license.
