#!/usr/bin/env python3
"""Nakaniwa — the pictures GitHub shows first, in the Jade & Tide identity (docs/BRAND.md):
  docs/banner.webp          2400x720, rounded: the emblem and the name on the panorama. No other
                            words, so the English and the French README share it.
  docs/social-preview.jpg   1280x640: what a shared link shows (repository Settings > Social
                            preview), the promise and the desktop with four looks.
Run make-icon.py, make-wallpaper.py panorama and make-shots.py first.
Usage: python3 tools/make-banner.py [output folder]"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brand import GOLD, GOLD_LIGHT, INK, PEARL, SILVER, SPRAY, font, rounded_mask  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs")


def art(*p):
    return Image.open(os.path.join(ROOT, *p))


def shade(img, reach, alpha):
    """The left side darker, where the words are."""
    w, h = img.size
    ramp = Image.new("L", (w, 1))
    ramp.putdata([int(alpha * max(0.0, 1 - (x / (w * reach)) ** 1.7)) for x in range(w)])
    img.paste(Image.new("RGB", img.size, INK), (0, 0), ramp.resize((w, h)))


def lift(img, box, radius, blur, alpha):
    """A soft shadow under a rounded box."""
    s = Image.new("L", img.size, 0)
    ImageDraw.Draw(s).rounded_rectangle(box, radius, fill=alpha)
    img.paste(Image.new("RGB", img.size, (2, 6, 20)), (0, 0), s.filter(ImageFilter.GaussianBlur(blur)))


def thread(img, x0, x1, y, width=2):
    """The gold thread: a line that fades at both ends."""
    n = x1 - x0
    a = Image.new("L", (n, 1))
    a.putdata([int(235 * min(1, 4 * i / n, 4 * (n - i) / n)) for i in range(n)])
    img.paste(Image.new("RGB", (n, width), GOLD), (x0, y), a.resize((n, width)))


def banner():
    img = art("assets", "naka-panorama.jpg").convert("RGB")
    shade(img, 0.62, 150)
    size, x, y = 260, 170, 190
    lift(img, (x, y + 16, x + size, y + size + 16), 66, 26, 170)
    logo = art("assets", "nakaniwa.png").convert("RGBA").resize((size, size), Image.LANCZOS)
    img.paste(logo, (x, y), logo)
    d = ImageDraw.Draw(img)
    tx = x + size + 74
    d.text((tx - 8, y - 38), "Nakaniwa", font=font("Bold", 210, display=True), fill=PEARL)
    f = font("Medium", 50, display=True)
    d.text((tx, y + 206), "a Linux garden inside Windows", font=f, fill=SPRAY)
    out = os.path.join(OUT, "banner.webp")
    img.putalpha(rounded_mask(img.size, 44))
    img.save(out, quality=90, method=6)
    print("wrote", out)


def social():
    w, h, k = 1280, 640, 2
    pano = art("assets", "naka-panorama.jpg").convert("RGB")
    s = h * k / pano.height
    img = pano.resize((int(pano.width * s), h * k), Image.LANCZOS)
    left = int(img.width * 0.40)
    img = img.crop((left, 0, left + w * k, h * k))
    shade(img, 1.6, 190)
    looks = os.path.join(ROOT, "docs", "screenshots", "looks.webp")
    if os.path.exists(looks):
        shot = Image.open(looks).convert("RGBA")
        sw = 720 * k
        shot = shot.resize((sw, int(shot.height * sw / shot.width)), Image.LANCZOS)
        x, y = 520 * k, (h * k - shot.height) // 2
        dark = Image.new("L", img.size, 0)
        dark.paste(shot.getchannel("A").point(lambda v: v * 200 // 255), (x, y + 20))
        img.paste(Image.new("RGB", img.size, (2, 6, 20)), (0, 0), dark.filter(ImageFilter.GaussianBlur(36)))
        img.paste(shot, (x, y), shot)
    logo = art("assets", "nakaniwa.png").convert("RGBA").resize((92 * k, 92 * k), Image.LANCZOS)
    img.paste(logo, (64 * k, 92 * k), logo)
    d = ImageDraw.Draw(img)
    d.text((60 * k, 196 * k), "Nakaniwa", font=font("Bold", 104 * k, display=True), fill=PEARL)
    f = font("SemiBold", 35 * k, display=True)
    for i, line in enumerate(("A complete Linux desktop,", "in a window on Windows.")):
        d.text((64 * k, (330 + i * 46) * k), line, font=f, fill=SILVER)
    thread(img, 64 * k, 470 * k, 446 * k, 3)
    d.text((64 * k, 466 * k), "Any look, made with your AI", font=font("Medium", 27 * k, display=True), fill=GOLD_LIGHT)
    out = os.path.join(OUT, "social-preview.jpg")
    img.resize((w, h), Image.LANCZOS).save(out, quality=92, optimize=True, subsampling=0)
    print("wrote", out)


if __name__ == "__main__":
    banner()
    social()
