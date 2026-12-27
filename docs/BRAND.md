# LARP visual identity — "Jade & Tide"

<p align="center"><img src="brand-board.jpg" alt="The Jade & Tide identity on one page: the key visual, the logo at every size, the wallpapers, the palette, the icons, the fonts and the terminal colors" width="100%"></p>

**The idea:** two worlds meet. On one side the **night tide**: deep blue water under the moon. On the
other the **jade mist**: stone peaks rising from the fog. A **thread of gold** runs along the shore
between them. Calm, elegant, a little magical: a playground for looks, not a hacker terminal.

One picture tells it, and everything comes from that picture: the wallpaper, LARP's start screen, the
installer, the banner, and in the logo the same tide, hill and gold thread.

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
| | Pearl | `#EEF3F8` | titles, the logo's "L" |
| | Mist | `#8A97B3` | secondary text |

Rules of thumb:

- Backgrounds are dark (Ink to Night on the tide side, Grove to Pine on the jade side). Light colors
  are for light: text, highlights, glows.
- **Gold is a line, not a fill.** Thin outlines, a single thread, the cursor. The one filled gold shape
  on a page is its main button.
- Blue and green are partners: use both, but let one lead in a given place.
- Text: Pearl or Silver on dark, never pure white; Mist for secondary text.

## Logo

A **pearl "L"**, a **prompt `>`** in Spray and a **gold cursor**, on the tide, above a jade hill edged
with gold. Read it as `L>` and a cursor: a Linux prompt waiting for you.

| File | Use |
|---|---|
| `assets/logo/larp.svg` | the emblem, from 48 px up |
| `assets/logo/larp-small.svg` | the same at 40 px and less: bigger shapes, no hill |
| `assets/logo/larp-mark.svg` | the shapes alone, on a dark background: bars, buttons |
| `assets/logo/larp-symbolic.svg` | one color (`currentColor`): print, a light background |
| `assets/larp.png` | the emblem, 1024 px |
| `assets/wsl-desktop.ico`, `assets/wsl-desktop.png` | the Windows icon, 16 to 256 px (internal names kept, [0010](decisions/0010-visible-and-internal-names.md)) |

Leave a quarter of its width free around it. Do not recolor the shapes, stretch it, or put the shapes
alone on a busy picture: that is what the emblem's tile is for.

## Icons

LARP's own entries (the LARP menu, Settings, Make a rice, the installer) share one family: a 24 px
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

`assets/wallpapers/larp-jade-tide.jpg` is the default; `larp-tide.jpg` is the same night all water, and
`larp-jade.jpg` all forest. `assets/larp-panorama.jpg` is the scene in 10:3, with open sea on the left for a
title. Peaks stay on the right and the left third stays quiet: windows and icons sit there.

## Type

- **Inter Display** for big titles, **Inter** for everything else: interface, documents, pictures.
- **JetBrains Mono** in terminals and for code.
- LARP Setup and the start screen use Windows' own **Segoe UI**: they run before anything is installed.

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
| `docs/banner.webp` | the top of both READMEs: the emblem and the name, no other words, so it needs no translation |
| `docs/screenshots/*.webp`, `fr/` | the desktop, same size and frame; the French ones are taken in French |
| `docs/screenshots/demo.webp`, `fr/` | the demo: the LARP window is recorded, the Windows desktop around it is drawn |
| `docs/social-preview.jpg` | what a shared link shows; uploaded by hand in the repository's Settings, *Social preview* |
| `docs/brand-board.jpg` | the picture at the top of this page |

A screenshot shows the user `larp` on the machine `larp`: no name, no path, no message of a real person.

## Draw everything again

In LARP or any Linux with Python 3, Pillow, NumPy, SciPy, `rsvg-convert` (librsvg), Inter and JetBrains
Mono, in this order:

```bash
python3 tools/make-icon.py                 # assets/logo/, assets/larp.png, the Windows icon
python3 tools/make-menu-icons.py           # box/desktop/icons/, assets/setup/
python3 tools/make-wallpaper.py            # assets/wallpapers/
python3 tools/make-wallpaper.py panorama   # assets/larp-panorama.jpg
python3 tools/make-shots.py <folder> en    # docs/screenshots/, from pictures taken with grim
python3 tools/make-banner.py               # docs/banner.webp, docs/social-preview.jpg
python3 tools/make-board.py                # docs/brand-board.jpg
```

`python3 tools/make-wallpaper.py tide 0.5 /tmp/t.jpg` renders one wallpaper at half size for a quick
look. The palette and the fonts are in `tools/brand.py`. The wallpapers of the other official rices come
from `tools/make-rice-wallpapers.py`.

## Rights

Every picture here is original, drawn by these scripts, and published under the project's license
(MIT). The palette was first studied on official art of the game *Genshin Impact* (HoYoverse);
**no image, character, emblem, logo or name from the game is used** in LARP.
