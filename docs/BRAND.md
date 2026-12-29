# Nakaniwa visual identity — "Jade & Tide"

<p align="center"><img src="brand-board.jpg" alt="The Jade & Tide identity on one page: the key visual, the logo at every size, the wallpapers, the palette, the icons, the fonts and the terminal colors" width="100%"></p>

**The idea:** two worlds meet. On one side the **night tide**: deep blue water under the moon. On the
other the **jade mist**: stone peaks rising from the fog. A **thread of gold** runs along the shore
between them. Calm, elegant, a little magical: a playground for looks, not a hacker terminal.

One picture tells it, and everything comes from that picture: the wallpaper, Nakaniwa's start screen, the
installer, the banner, and the logo.

Why this direction: [decision 0012](decisions/0012-visual-identity.md). Why it was drawn again as one
scene: [decision 0022](decisions/0022-one-scene-one-icon-family.md).

## Palette

| Family | Name | Hex | Use |
|---|---|---|---|
| Tide | Ink | `#0A1029` | deepest background |
| | Night | `#121D47` | surfaces, cards |
| | Royal | `#1F3F94` | deep water, shadows of blue shapes |
| | Azure | `#3479D0` | **primary blue**: selection, links, hover |
| | Hydro | `#4CC6EE` | glowing water, cyan |
| | Spray | `#A9F0F4` | highlights, foam, subtitles |
| | Silver | `#D9DEE9` | moonlight, body text on dark |
| | Periwinkle | `#9B93E8` | tools, rare accent |
| Jade | Grove | `#0C2427` | deepest green |
| | Pine | `#1E5560` | deep teal |
| | Lagoon | `#3E9190` | teal |
| | Jade | `#5DBBA6` | **primary green**: success, the hill |
| | Mint | `#A6DCBC` | light green |
| | Celadon | `#D3EED9` | palest green, sheen |
| | Dendro | `#CDE46A` | living glow, small doses only |
| | Plum | `#7A6CA8` | muted violet, rare |
| Shared | Gold deep | `#9C7638` | shaded gold |
| | Gold | `#D7B46A` | **accent**: the thread, frames, the cursor |
| | Gold light | `#F2DCA0` | gold highlights |
| | Pearl | `#EEF3F8` | titles |
| | Mist | `#8A97B3` | secondary text |

Rules of thumb:

- Backgrounds are dark (Ink to Night on the tide side, Grove to Pine on the jade side). Light colors
  are for light: text, highlights, glows.
- **Gold is a line, not a fill.** Thin outlines, a single thread, the cursor. The one filled gold shape
  on a page is its main button.
- Blue and green are partners: use both, but let one lead in a given place.
- Text: Pearl or Silver on dark, never pure white; Mist for secondary text.

## Logo

The name itself, **中庭** (*nakaniwa*, the garden inside a house), on the moon of the scene: jade peaks in the mist, the
tide, a jade hill edged with gold. 中 (*naka*, "inside") stands alone where 庭 would be too small to read.

| File | Use |
|---|---|
| `assets/logo/nakaniwa.svg` | the emblem, above 64 px |
| `assets/logo/naka-medium.svg` | 48 and 64 px: bigger characters, no far peaks, no reflection |
| `assets/logo/naka-small.svg` | 40 px and less: 中 on the moon, over the hill |
| `assets/logo/naka-mark.svg` | the moon with 中 cut out, on a dark background: bars, buttons |
| `assets/logo/naka-symbolic.svg` | the mark in one color (`currentColor`): print, a light background |
| `assets/nakaniwa.png` | the emblem, 1024 px |
| `assets/nakaniwa-icon.ico`, `assets/nakaniwa-icon.png` | the Windows icon, 16 to 256 px |

The characters are drawn in the shapes of [Zen Kaku Gothic New](https://github.com/googlefonts/zen-kakugothic) Bold (SIL Open Font
License 1.1); 庭 is its outline. No brush lettering: straight, plain strokes that go with Inter.

Leave a quarter of its width free around it. Do not recolor it, stretch it, or put the mark
alone on a busy picture: that is what the emblem's tile is for.

## Icons

Nakaniwa's own entries (the Nakaniwa menu, Settings, Make a rice, the installer) share one family: a 24 px
grid, a round 1.7 px line, a tile. The tile's color says what the entry is about:

| Tile | About |
|---|---|
| blue, the tide | programs |
| jade | windows and the desktop |
| periwinkle | tools: screenshot, clipboard, colors, shortcuts |
| navy with a gold line | the look: rices, themes |
| mist | the system: settings, restart |
| rose | power |

Applications keep their own icons.

## Wallpapers

`assets/wallpapers/naka-jade-tide.jpg` is the default; `naka-tide.jpg` is the same night all water, and
`naka-jade.jpg` all forest. `assets/naka-panorama.jpg` is the scene in 10:3, with open sea on the left for a
title. Peaks stay on the right and the left third stays quiet: windows and icons sit there.

## Type

- **Inter Display** for big titles, **Inter** for everything else: interface, documents, pictures.
- **JetBrains Mono** in terminals and for code.
- Nakaniwa Setup and the start screen use Windows' own **Segoe UI**: they run before anything is installed.

## The base look's colors

| Where | Colors |
|---|---|
| Window title bar | bar `#0B1230`, text `#D9DEE9`, accent `#D7B46A` |
| Terminal | background `#0D1330`, text `#D9DEE9`, cursor `#D7B46A` |
| Terminal palette | `#1a2350 #e8788a #5dbba6 #d7b46a #4a8fe7 #9b93e8 #4cc6ee #d9dee9`, bright `#3a4677 #f29ba8 #a6dcbc #f2dca0 #8cc4ff #c2bcf5 #a9f0f4 #eef3f8` |

They live in `box/desktop/base/rice.toml`. Rices can look completely different; Porcelain, Basalt and
Vesper do.

## Pictures on GitHub

| File | What it is |
|---|---|
| `docs/banner.webp` | the top of both READMEs: the emblem, the name and its line in English (the French README shows the same picture) |
| `docs/screenshots/*.webp`, `fr/` | the desktop, same size and frame; the French ones are taken in French |
| `docs/screenshots/demo.webp`, `fr/` | the demo: the Nakaniwa window is recorded, the Windows desktop around it is drawn |
| `docs/social-preview.jpg` | what a shared link shows; uploaded by hand in the repository's Settings, *Social preview* |
| `docs/brand-board.jpg` | the picture at the top of this page |

A screenshot shows the user `nakaniwa` on the machine `nakaniwa`: no name, no path, no message of a real person.

## Draw everything again

In Nakaniwa or any Linux with Python 3, Pillow, NumPy, SciPy, `rsvg-convert` (librsvg), Inter and JetBrains
Mono, in this order:

```bash
python3 tools/make-icon.py                 # assets/logo/, assets/nakaniwa.png, the Windows icon
python3 tools/make-menu-icons.py           # box/desktop/icons/, assets/setup/
python3 tools/make-wallpaper.py            # assets/wallpapers/
python3 tools/make-wallpaper.py panorama   # assets/naka-panorama.jpg
python3 tools/make-shots.py <folder> en    # docs/screenshots/, from pictures taken with grim
python3 tools/make-banner.py               # docs/banner.webp, docs/social-preview.jpg
python3 tools/make-board.py                # docs/brand-board.jpg
```

`python3 tools/make-wallpaper.py tide 0.5 /tmp/t.jpg` renders one wallpaper at half size for a quick
look. The palette and the fonts are in `tools/brand.py`. The wallpapers of the other official rices come
from `tools/make-rice-wallpapers.py`.

## Rights

Every picture here is original, drawn by these scripts, and published under the project's license
(MIT); the outline of 庭 in the logo comes from an open font (*Logo*, above). The palette was first studied on official art of the game *Genshin Impact* (HoYoverse);
**no image, character, emblem, logo or name from the game is used** in Nakaniwa.
