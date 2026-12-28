#!/usr/bin/env python3
"""Nakaniwa — the README's screenshots, all framed the same way: rounded, transparent corners, a hairline
edge, 1920 px wide (docs/screenshots/*.webp, French ones in fr/).

Take the pictures in Nakaniwa with `grim -o NAKA-1 <name>.png` on a 16:10 screen (2560x1600, scale 1.6):
the same terminal and file manager in each, no personal name on them. Then:
  python3 tools/make-shots.py <folder of the PNG> <en|fr>
Names it looks for: activities, apps, quick-settings, naka-menu, make-a-rice; and base, porcelain,
basalt, vesper for looks.webp (one desktop, four looks; also in the social preview)."""
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = ("activities", "apps", "quick-settings", "naka-menu", "make-a-rice")
LOOKS = ("base", "porcelain", "basalt", "vesper")


def framed(img, width, radius):
    """The picture at that width, its corners rounded, with a thin light edge."""
    img = img.convert("RGB").resize((width, round(img.height * width / img.width)), Image.LANCZOS)
    w, h = img.size
    big = Image.new("L", (w * 4, h * 4), 0)
    ImageDraw.Draw(big).rounded_rectangle((0, 0, w * 4 - 1, h * 4 - 1), radius * 4, fill=255)
    mask = big.resize((w, h), Image.LANCZOS)
    ImageDraw.Draw(big).rounded_rectangle((6, 6, w * 4 - 7, h * 4 - 7), radius * 4 - 6, fill=0)
    edge = big.resize((w, h), Image.LANCZOS).point(lambda v: v * 90 // 255)
    img.paste(Image.new("RGB", img.size, (170, 190, 225)), (0, 0), edge)
    img.putalpha(mask)
    return img


def main():
    src, lang = sys.argv[1], sys.argv[2]
    out = os.path.join(ROOT, "docs", "screenshots", *([lang] if lang != "en" else []))
    os.makedirs(out, exist_ok=True)

    def shot(name):
        for path in (os.path.join(src, "%s-%s.png" % (lang, name)), os.path.join(src, name + ".png")):
            if os.path.exists(path):
                return Image.open(path)
        return None

    for name in SHOTS:
        img = shot(name)
        if img:
            framed(img, 1920, 26).save(os.path.join(out, name + ".webp"), quality=86, method=6)
    looks = [shot(n) for n in LOOKS]
    if all(looks):
        w, gap = 1184, 32
        cells = [framed(i, w, 22) for i in looks]
        h = cells[0].height
        sheet = Image.new("RGBA", (2 * w + gap, 2 * h + gap), (0, 0, 0, 0))
        for i, c in enumerate(cells):
            sheet.paste(c, ((i % 2) * (w + gap), (i // 2) * (h + gap)))
        sheet.save(os.path.join(out, "looks.webp"), quality=86, method=6)
    for f in sorted(os.listdir(out)):
        if f.endswith(".webp"):
            print("%-24s %4d KB" % (f, os.path.getsize(os.path.join(out, f)) // 1024))


if __name__ == "__main__":
    main()
