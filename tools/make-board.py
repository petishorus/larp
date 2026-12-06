#!/usr/bin/env python3
"""LARP — draws docs/brand-board.jpg: one page that shows the whole "Jade & Tide" identity (logo,
wallpapers, banner, palette, motifs, type, terminal colors). Run make-icon.py, make-wallpaper.py
and make-banner.py first. Usage: python3 tools/make-board.py [output]"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brand import *  # noqa: E402,F401,F403

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "brand-board.jpg")
W, H = 2400, 3400
M = 80
TERM = ["#1a2350", "#e8788a", "#5dbba6", "#d7b46a", "#4a8fe7", "#9b93e8", "#4cc6ee", "#d9dee9",
        "#3a4677", "#f29ba8", "#a6dcbc", "#f2dca0", "#8cc4ff", "#c2bcf5", "#a9f0f4", "#eef3f8"]


def A(*p):
    return os.path.join(ROOT, *p)


def card(img, box, radius=26, fill=(13, 19, 46, 255), outline=GOLD + (90,)):
    x0, y0, x1, y1 = box
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((x0 + 8, y0 + 18, x1 + 8, y1 + 18), radius, fill=(0, 0, 0, 150))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(22)))
    ImageDraw.Draw(img).rounded_rectangle(box, radius, fill=fill, outline=outline, width=2)


def picture(img, path, box, radius=22):
    x0, y0, x1, y1 = box
    card(img, box, radius)
    im = Image.open(path).convert("RGBA").resize((x1 - x0, y1 - y0), Image.LANCZOS)
    img.paste(im, (x0, y0), rounded_mask(im.size, radius))
    ImageDraw.Draw(img).rounded_rectangle(box, radius, outline=GOLD + (120,), width=2)


def label(d, x, y, text, color=GOLD_LIGHT):
    d.polygon([(x, y + 13), (x + 7, y + 6), (x + 14, y + 13), (x + 7, y + 20)], fill=color)
    d.text((x + 26, y), text.upper(), font=font("SemiBold", 22), fill=color)


def caption(d, x, y, text):
    d.text((x, y), text, font=font("Regular", 22), fill=MIST)


def background():
    sc = Scene(W, H, k=1, ss=1, seed=2)
    sc.gradient([(0.0, INK), (0.5, hx("0D1638")), (1.0, hx("0B1F24"))], 70)
    sc.radial(300, 200, 1200, ROYAL, 0.35, power=1.8)
    sc.radial(2200, 3100, 1400, PINE, 0.45, power=1.8)
    L = sc.new()
    dots(sc, L, 420, (0, 0, W, H), [PEARL, SPRAY, GOLD_LIGHT, MINT], 0.6, 2.2, 40, 160, rng=random.Random(1))
    sc.put(L, glow=3, gs=0.6)
    return sc.image(vignette=0.25, grain=0.008).convert("RGBA")


def motifs(w, h):
    sc = Scene(w, h, k=1, ss=2, seed=4)
    sc.gradient([(0, hx("0F1A40")), (1, hx("0F2E33"))], 0)
    L = sc.new()
    karst(sc, L, 95, 330, 80, 260, top=hx("1C4E55"), bot=GROVE, rim=GOLD, rim_side=-1, rim_a=0.9, veins=1, seed=3, fade=0.25)
    sc.put(L, glow=3, gs=0.3)
    L = sc.new()
    cloud(sc, L, 250, 300, 34, top=hx("3F938A"), bot=hx("0F3436"), fill_a=0.97)
    sc.put(L, glow=5, gs=0.4)
    L = sc.new()
    ribbon(sc, L, [(440, 330), (500, 260), (560, 230), (620, 150), (690, 90)], 46,
           [ROYAL, AZURE, HYDRO, SPRAY], 230, twists=1.5, phase=0.4)
    ribbon(sc, L, [(440, 300), (510, 300), (560, 200), (640, 180), (700, 110)], 40,
           [PINE, LAGOON, JADE, MINT, DENDRO], 230, twists=1.3, phase=1.2, sheen=CELADON)
    line(sc, L, [(440, 320), (510, 285), (565, 215), (635, 165), (700, 100)], GOLD_LIGHT, 1.3, 230)
    sc.put(L, glow=12, gs=0.6)
    L = sc.new()
    orb(sc, L, 800, 200, 42, tilt=-20)
    bubble(sc, L, 850, 300, 9)
    bubble(sc, L, 870, 120, 6)
    sc.put(L, glow=10, gs=0.6)
    L = sc.new()
    for x, y, s, a in ((960, 160, 46, 30), (1000, 260, 38, 120), (1060, 180, 30, 230)):
        leaf(sc, L, x, y, s, a, random.choice([MINT, CELADON, DENDRO]), 220)
    flower(sc, L, 1160, 170, 30, PERIWINKLE, 240, rot=10)
    flower(sc, L, 1200, 260, 20, hx("B3ADF2"), 240, rot=40)
    sc.put(L, glow=8, gs=0.6)
    L = sc.new()
    sparkle(sc, L, 1300, 160, 34, GOLD_LIGHT)
    sparkle(sc, L, 1350, 250, 18, PEARL)
    ripples(sc, L, 1320, 210, 50, 50, n=3, color=SPRAY, alpha=90, width=1.2, gap=1.35, arcs=False)
    sc.put(L, glow=6, gs=0.8)
    return sc.image(vignette=0, grain=0.006).convert("RGBA")


def terminal(img, box):
    card(img, box, 22, fill=(13, 19, 48, 255))
    x0, y0, x1, y1 = box
    d = ImageDraw.Draw(img)
    for i, c in enumerate(("#e8788a", "#d7b46a", "#5dbba6")):
        d.ellipse((x0 + 24 + i * 28, y0 + 22, x0 + 40 + i * 28, y0 + 38), fill=hx(c))
    m = mono(25)
    lines = [[("you@larp", "#5dbba6"), (" ~ ", "#8a97b3"), ("$ ", "#d7b46a"), ("rice list", "#d9dee9")],
             [("  * ", "#d7b46a"), ("base", "#a9f0f4"), ("           the default look", "#8a97b3")],
             [("    autumn", "#d9dee9"), ("          a cosy rice of yours", "#8a97b3")],
             [("    neon-night", "#d9dee9"), ("      installed from GitHub", "#8a97b3")],
             [("you@larp", "#5dbba6"), (" ~ ", "#8a97b3"), ("$ ", "#d7b46a"), ("rice dev my-rice", "#d9dee9")],
             [("✓ ", "#a6dcbc"), ("live ", "#a6dcbc"), ("— every save is shown at once", "#8cc4ff")]]
    y = y0 + 64
    for ln in lines:
        x = x0 + 28
        for t, c in ln:
            d.text((x, y), t, font=m, fill=hx(c))
            x += d.textlength(t, font=m)
        y += 36
    sw = (x1 - x0 - 56) / 8
    for i, c in enumerate(TERM):
        r, col = divmod(i, 8)
        bx = x0 + 28 + col * sw
        by = y1 - 96 + r * 40
        d.rounded_rectangle((bx + 2, by, bx + sw - 4, by + 32), 6, fill=hx(c))


def main():
    img = background()
    d = ImageDraw.Draw(img)
    # header
    logo = Image.open(A("assets", "larp.png")).convert("RGBA")
    img.alpha_composite(logo.resize((130, 130), Image.LANCZOS), (M, 58))
    d.text((M + 160, 50), "Jade & Tide", font=font("Bold", 92, display=True), fill=PEARL)
    d.text((M + 166, 158), "LARP visual identity  ·  night tide, jade mist, a thread of gold", font=font("Regular", 30), fill=SPRAY)
    L = Image.new("RGBA", img.size, (0, 0, 0, 0))
    fs = Scene(W, H, ss=1)
    filigree(fs, L, 28, 28, 110, GOLD, 210, 1.6)
    filigree(fs, L, W - 28, 28, 110, GOLD, 210, 1.6, flip_x=True)
    filigree(fs, L, 28, H - 28, 110, GOLD, 210, 1.6, flip_y=True)
    filigree(fs, L, W - 28, H - 28, 110, GOLD, 210, 1.6, flip_x=True, flip_y=True)
    img.alpha_composite(L)
    d = ImageDraw.Draw(img)

    # logo column + hero wallpaper
    y = 260
    label(d, M, y, "Logo & app icon")
    card(img, (M, y + 50, M + 520, y + 570), 30, fill=(12, 18, 44, 255))
    img.alpha_composite(logo.resize((440, 440), Image.LANCZOS), (M + 40, y + 90))
    d = ImageDraw.Draw(img)
    caption(d, M, y + 590, "Pearl L, prompt, gold cursor; the two ribbons.")
    x = M
    for s in (128, 64, 48, 32, 24, 16):
        ic = Image.open(A("assets", "wsl-desktop.ico"))
        ic.size = (s, s)
        im = ic.convert("RGBA")
        img.alpha_composite(im, (x, y + 640 + (128 - s)))
        d.text((x, y + 780), str(s), font=font("Medium", 18), fill=MIST)
        x += s + 30
    label(d, M, y + 850, "Type")
    d.text((M, y + 900), "Inter", font=font("Bold", 64, display=True), fill=PEARL)
    d.text((M + 170, y + 924), "Display · UI · titles", font=font("Regular", 24), fill=MIST)
    d.text((M, y + 990), "DejaVu Sans Mono", font=mono(34), fill=SPRAY)
    d.text((M, y + 1036), "terminals · code", font=font("Regular", 24), fill=MIST)

    label(d, 680, y, "Default wallpaper — Jade & Tide")
    picture(img, A("assets", "wallpapers", "larp-jade-tide.jpg"), (680, y + 50, W - M, y + 50 + int((W - M - 680) * 10 / 16)))
    d = ImageDraw.Draw(img)

    # the two variants
    y = 1440
    wv = (W - 2 * M - 40) // 2
    hv = int(wv * 10 / 16)
    label(d, M, y, "Variant — Tide")
    label(d, M + wv + 40, y, "Variant — Jade")
    picture(img, A("assets", "wallpapers", "larp-tide.jpg"), (M, y + 50, M + wv, y + 50 + hv))
    picture(img, A("assets", "wallpapers", "larp-jade.jpg"), (M + wv + 40, y + 50, W - M, y + 50 + hv))
    d = ImageDraw.Draw(img)

    # palette
    y = 2210
    label(d, M, y, "Palette")
    sw, sh, gap = 128, 118, 14
    for r, (group, cols) in enumerate(PALETTE):
        yy = y + 54 + r * (sh + 70)
        d.text((M, yy + 40), group, font=font("SemiBold", 28), fill=PEARL)
        for i, (name, c) in enumerate(cols):
            bx = M + 150 + i * (sw + gap)
            card(img, (bx, yy, bx + sw, yy + sh), 16, fill=c + (255,), outline=(255, 255, 255, 40))
            d = ImageDraw.Draw(img)
            d.text((bx + 2, yy + sh + 8), name, font=font("Medium", 19), fill=SILVER)
            d.text((bx + 2, yy + sh + 32), hexc(c), font=mono(17), fill=MIST)
    # motifs
    mx = M + 150 + 8 * (sw + gap) + 30
    label(d, mx, y, "Motifs")
    mw, mh = W - M - mx, 400
    mo = motifs(1420, 400).resize((mw, int(400 * mw / 1420)), Image.LANCZOS)
    picture_box = (mx, y + 54, mx + mw, y + 54 + mo.size[1])
    card(img, picture_box, 22)
    img.paste(mo, picture_box[:2], rounded_mask(mo.size, 22))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle(picture_box, 22, outline=GOLD + (120,), width=2)
    caption(d, mx, picture_box[3] + 14, "pillars · gold-edged clouds · ribbons & gold thread · orbs · leaves · flowers · stars")

    # banner + terminal
    y = 2830
    label(d, M, y, "README banner")
    bw = 1300
    bh = int(bw * 480 / 1600)
    picture(img, A("docs", "banner.jpg"), (M, y + 50, M + bw, y + 50 + bh))
    d = ImageDraw.Draw(img)
    label(d, M + bw + 40, y, "Terminal & default desktop colors")
    terminal(img, (M + bw + 40, y + 50, W - M, y + 50 + bh + 0))
    d = ImageDraw.Draw(img)
    d.text((M, H - 70), "Everything here is drawn from code: tools/brand.py, make-icon.py, make-wallpaper.py, make-banner.py, "
           "make-board.py — no third-party image.", font=font("Regular", 21), fill=MIST)
    img.convert("RGB").save(OUT, quality=90, optimize=True, progressive=True)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
