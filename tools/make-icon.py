#!/usr/bin/env python3
"""LARP — draws the logo (Jade & Tide identity, docs/BRAND.md): assets/larp.png (1024, docs) and the
app icon assets/wsl-desktop.png (256) + assets/wsl-desktop.ico (16→256) used by the shortcuts, the
window and the taskbar (internal file names kept, see docs/decisions/0010).

Emblem: a pearl "L" whose foot ends in a gold terminal cursor, a prompt ">" above it, on a tide →
jade field crossed by the two ribbons of the identity, with a moon ring and a gold double frame.
Each icon size is drawn at its own size, with less detail as it gets smaller (16 px stays a clean
monogram). Usage: python3 tools/make-icon.py"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brand import (AZURE, CELADON, DENDRO, GOLD, GOLD_LIGHT, HYDRO, JADE, LAGOON, MINT, PEARL,  # noqa: E402
                   PINE, ROYAL, SILVER, SPRAY, Scene, dots, hx, line, ribbon, ripples, rounded_mask, sparkle)

S = 1024
RADIUS = 230


def field(size):
    """Background of the emblem, detail by size."""
    k = size / S
    sc = Scene(S, S, k=k, ss=4 if size < 128 else 2, seed=5)
    sc.gradient([(0.0, hx("142C72")), (0.42, hx("2560B6")), (0.62, hx("2A7C93")), (1.0, hx("2A8C78"))], 50)
    sc.radial(220, 160, 700, SPRAY, 0.30, power=2.0)
    sc.radial(900, 960, 620, MINT, 0.22, power=2.0)
    if size >= 48:
        sc.radial(512, 1180, 520, PINE, 0.55, mode="over", power=1.6)
        L = sc.new()
        ribbon(sc, L, [(-60, 980), (250, 900), (520, 935), (800, 860), (1090, 880)], 150,
               [ROYAL, AZURE, HYDRO, SPRAY], 235, twists=1.6, phase=0.3)
        sc.put(L, glow=18 if size >= 128 else 0, gs=0.6)
        L = sc.new()
        ribbon(sc, L, [(-60, 880), (260, 960), (540, 880), (820, 940), (1090, 840)], 130,
               [PINE, LAGOON, JADE, MINT, DENDRO], 235, twists=1.4, phase=1.2, sheen=CELADON)
        sc.put(L, glow=18 if size >= 128 else 0, gs=0.6)
    if size >= 128:
        L = sc.new()
        line(sc, L, [(-40, 930), (260, 930), (530, 905), (810, 900), (1080, 862)], GOLD_LIGHT, 5, 235)
        sc.put(L, glow=6, gs=0.9)
        L = sc.new()
        ripples(sc, L, 640, 400, 300, 300, n=2, color=SPRAY, alpha=70, width=5, gap=1.18, arcs=False)
        sc.put(L, glow=8, gs=0.5)
        L = sc.new()
        sparkle(sc, L, 830, 215, 62, GOLD_LIGHT)
        sparkle(sc, L, 205, 330, 26, PEARL)
        sparkle(sc, L, 880, 520, 20, PEARL)
        dots(sc, L, 40, (60, 60, 980, 700), [PEARL, SPRAY, GOLD_LIGHT], 2, 7, 90, 220)
        sc.put(L, glow=10, gs=0.9)
    return sc.image(vignette=0.25 if size >= 128 else 0, grain=0.006 if size >= 128 else 0).convert("RGBA")


def glyphs(size):
    """The monogram, drawn 4x and reduced for clean edges."""
    f = 4
    Z = size * f
    k = Z / S
    img = Image.new("RGBA", (Z, Z), (0, 0, 0, 0))
    r = int(46 * k)
    L_boxes = [(300, 230, 440, 790), (300, 650, 560, 790)]
    cur = (600, 650, 740, 790)
    pts = [(560, 300), (700, 410), (560, 520)]
    w = int(56 * k)
    # shadow
    sh = Image.new("RGBA", (Z, Z), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sh)
    for box in L_boxes + [cur]:
        sd.rounded_rectangle(tuple(int((v + 16) * k) for v in box), r, fill=(4, 12, 36, 120))
    sd.line([(int((x + 16) * k), int((y + 16) * k)) for x, y in pts], fill=(4, 12, 36, 120), width=w, joint="curve")
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(max(1, int(20 * k)))))
    # pearl L with a soft vertical sheen
    m = Image.new("L", (Z, Z), 0)
    md = ImageDraw.Draw(m)
    for box in L_boxes:
        md.rounded_rectangle(tuple(int(v * k) for v in box), r, fill=255)
    grad = Image.linear_gradient("L").resize((Z, Z))
    pearl = Image.composite(Image.new("RGBA", (Z, Z), SILVER + (255,)), Image.new("RGBA", (Z, Z), PEARL + (255,)), grad)
    img.paste(pearl, (0, 0), m)
    # gold cursor
    m = Image.new("L", (Z, Z), 0)
    ImageDraw.Draw(m).rounded_rectangle(tuple(int(v * k) for v in cur), r, fill=255)
    gold = Image.composite(Image.new("RGBA", (Z, Z), GOLD + (255,)), Image.new("RGBA", (Z, Z), GOLD_LIGHT + (255,)), grad)
    img.paste(gold, (0, 0), m)
    # prompt >
    d = ImageDraw.Draw(img)
    d.line([(int(x * k), int(y * k)) for x, y in pts], fill=SPRAY + (255,), width=w, joint="curve")
    for x, y in pts:
        d.ellipse((int(x * k) - w // 2, int(y * k) - w // 2, int(x * k) + w // 2, int(y * k) + w // 2), fill=SPRAY + (255,))
    return img.resize((size, size), Image.LANCZOS)


def frame(size):
    f = 4
    Z = size * f
    k = Z / S
    img = Image.new("RGBA", (Z, Z), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    m = int(30 * k)
    d.rounded_rectangle((m, m, Z - 1 - m, Z - 1 - m), int((RADIUS - 26) * k), outline=GOLD + (210,), width=max(1, int(7 * k)))
    m2 = int(52 * k)
    d.rounded_rectangle((m2, m2, Z - 1 - m2, Z - 1 - m2), int((RADIUS - 46) * k), outline=GOLD_LIGHT + (110,), width=max(1, int(3 * k)))
    # small diamonds at the middle of each side
    for cx, cy in ((Z / 2, m), (Z / 2, Z - 1 - m), (m, Z / 2), (Z - 1 - m, Z / 2)):
        s = 16 * k
        d.polygon([(cx, cy - s), (cx + s, cy), (cx, cy + s), (cx - s, cy)], fill=GOLD_LIGHT + (255,))
    return img.resize((size, size), Image.LANCZOS)


def logo(size=S):
    img = field(size)
    if size >= 128:
        img.alpha_composite(frame(size))
    elif size >= 32:
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((0, 0, size - 1, size - 1), int(RADIUS * size / S), outline=GOLD + (200,), width=1)
    img.alpha_composite(glyphs(size))
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    mask = rounded_mask((size * 4, size * 4), int(RADIUS * 4 * size / S)).resize((size, size), Image.LANCZOS)
    out.paste(img, (0, 0), mask)
    return out


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    os.chdir(root)
    # 256-color palette with dithering: ~130 KB instead of ~1.2 MB, no visible difference
    logo().quantize(colors=256, method=Image.FASTOCTREE, dither=Image.FLOYDSTEINBERG).save("assets/larp.png", optimize=True)
    logo(256).save("assets/wsl-desktop.png", optimize=True)
    sizes = (16, 24, 32, 48, 64, 128, 256)
    ico = [logo(s) for s in sizes]
    ico[-1].save("assets/wsl-desktop.ico", sizes=[(s, s) for s in sizes], append_images=ico[:-1])
    print("wrote assets/larp.png, assets/wsl-desktop.png, assets/wsl-desktop.ico")
