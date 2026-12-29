#!/usr/bin/env python3
"""Nakaniwa — draws docs/showcase.jpg (legacy/lite/README.md): the base look in front, two rices on the sides in
perspective, from their preview.jpg, on a Jade & Tide background (docs/BRAND.md).
Usage: python3 tools/make-showcase.py [output]"""
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brand import *  # noqa: E402,F401,F403

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "showcase.jpg")
W, H = 1600, 760


def coeffs(dst, src):
    """Perspective coefficients mapping output quad dst to source quad src."""
    A, B = [], []
    for (x, y), (u, v) in zip(dst, src):
        A.append([x, y, 1, 0, 0, 0, -u * x, -u * y]); B.append(u)
        A.append([0, 0, 0, x, y, 1, -v * x, -v * y]); B.append(v)
    return np.linalg.solve(np.array(A, float), np.array(B, float)).tolist()


def framed(path, w, radius=18):
    im = Image.open(path).convert("RGB")
    h = int(w * im.height / im.width)
    im = im.resize((w, h), Image.LANCZOS).convert("RGBA")
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.paste(im, (0, 0), rounded_mask((w, h), radius))
    ImageDraw.Draw(out).rounded_rectangle((0, 0, w - 1, h - 1), radius, outline=GOLD + (170,), width=3)
    return out


def tilted(card, side):
    """Card turned away from the viewer: the outer edge gets shorter."""
    w, h = card.size
    s = 0.84
    if side < 0:
        dst = [(0, h * (1 - s) / 2), (w, 0), (w, h), (0, h * (1 + s) / 2)]
    else:
        dst = [(0, 0), (w, h * (1 - s) / 2), (w, h * (1 + s) / 2), (0, h)]
    src = [(0, 0), (w, 0), (w, h), (0, h)]
    return card.transform((w, h), Image.PERSPECTIVE, coeffs(dst, src), Image.BICUBIC)


def shadow(img, card, x, y):
    a = card.split()[3].point(lambda v: v * 0.6)
    sh = Image.new("RGBA", card.size, (0, 0, 0, 255))
    sh.putalpha(a)
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    layer.alpha_composite(sh, (x + 10, y + 26))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(22)))


def pill(d, cx, y, text):
    f = mono(26)
    tw = d.textlength(text, font=f)
    box = (cx - tw / 2 - 24, y, cx + tw / 2 + 24, y + 48)
    d.rounded_rectangle(box, 27, fill=(10, 16, 41, 235), outline=GOLD + (200,), width=2)
    d.text((cx - tw / 2, y + 8), text, font=f, fill=PEARL)


def main():
    sc = Scene(W, H, k=1, ss=2, seed=6)
    sc.gradient([(0.0, INK), (0.4, hx("12215A")), (0.7, hx("0F2E3C")), (1.0, hx("0C2B2A"))], 10)
    sc.radial(800, 820, 900, AZURE, 0.30, power=1.6)
    sc.radial(1450, 300, 600, PINE, 0.5, power=1.6)
    L = sc.new()
    dots(sc, L, 160, (0, 0, W, H), [PEARL, SPRAY, GOLD_LIGHT, MINT], 0.6, 2.0, 40, 180, rng=random.Random(2))
    sc.put(L, glow=3, gs=0.6)
    L = sc.new()
    ribbon(sc, L, [(-100, 720), (400, 650), (800, 700), (1200, 620), (1700, 660)], 70,
           [ROYAL, AZURE, HYDRO, SPRAY], 190, twists=2.0, phase=0.3)
    ribbon(sc, L, [(-100, 680), (420, 720), (820, 640), (1220, 700), (1700, 600)], 60,
           [PINE, LAGOON, JADE, MINT, DENDRO], 190, twists=1.8, phase=1.3, sheen=CELADON)
    sc.put(L, glow=16, gs=0.5)
    L = sc.new()
    line(sc, L, [(-80, 700), (410, 690), (810, 670), (1210, 660), (1680, 630)], GOLD_LIGHT, 1.4, 220)
    sc.put(L, glow=5, gs=0.8)
    img = sc.image(vignette=0.3, grain=0.008).convert("RGBA")

    left = tilted(framed(os.path.join(ROOT, "legacy", "lite", "rices", "command-center", "preview.jpg"), 560), -1)
    right = tilted(framed(os.path.join(ROOT, "legacy", "lite", "rices", "hacker", "preview.jpg"), 560), 1)
    center = framed(os.path.join(ROOT, "legacy", "lite", "rices", "base", "preview.jpg"), 860, 22)
    ly, ry = 140, 140
    for card, x, y in ((left, 40, ly), (right, W - 40 - right.width, ry)):
        shadow(img, card, x, y)
        img.alpha_composite(card, (x, y))
    cx, cy = (W - center.width) // 2, 60
    shadow(img, center, cx, cy)
    img.alpha_composite(center, (cx, cy))
    d = ImageDraw.Draw(img)
    pill(d, 290, 620, "rice apply command-center")
    pill(d, W / 2, 620, "rice reset")
    pill(d, W - 290, 620, "rice apply hacker")
    img.convert("RGB").save(OUT, quality=88, optimize=True, progressive=True)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
