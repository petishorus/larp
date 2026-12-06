#!/usr/bin/env python3
"""LARP — draws docs/banner.jpg (1600x480) in the Jade & Tide identity (docs/BRAND.md): the name on
the night-tide side, the jade side with stone pillars on the right, the two ribbons between them.
Usage: python3 tools/make-banner.py [output]"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brand import *  # noqa: E402,F401,F403

W, H = 1600, 480
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "banner.jpg")


def scene():
    sc = Scene(W, H, k=1, ss=2, seed=3)
    sc.gradient([(0.0, INK), (0.42, hx("101E4A")), (0.68, hx("0E2A3C")), (1.0, hx("0C2A29"))], 8)
    sc.radial(300, 560, 700, ROYAL, 0.55, power=1.6)
    sc.radial(1350, 380, 620, PINE, 0.6, power=1.5)
    sc.radial(1300, 120, 380, CELADON, 0.08, power=2)
    moon(sc, 1030, 104, 40)
    L = sc.new()
    ripples(sc, L, 1030, 104, 66, 66, n=5, color=SPRAY, alpha=55, width=1.2, gap=1.3, rng=random.Random(2))
    sc.put(L, glow=4, gs=0.6)
    L = sc.new()
    dots(sc, L, 130, (0, 0, W, 330), [PEARL, SPRAY, SILVER], 0.6, 2.0, 50, 210, rng=random.Random(4))
    sc.put(L, glow=3, gs=0.8)
    L = sc.new()
    for x, y, s in ((860, 64, 10), (1180, 210, 8), (720, 40, 6), (1490, 58, 7)):
        sparkle(sc, L, x, y, s, PEARL)
    sc.put(L, glow=4)
    # pillars
    L = sc.new()
    for x, base, w, h, sd in ((1250, 360, 60, 230, 1), (1395, 330, 52, 200, 2), (1560, 360, 70, 260, 3), (1150, 380, 40, 140, 4)):
        karst(sc, L, x, base, w, h, top=hx("2B6E73"), bot=hx("1B4B52"), rim=MINT, rim_a=0.3, veins=0, seed=sd)
    sc.put(L, op=0.55)
    sc.band(340, 28, hx("3E8C8A"), 0.45, wav=(8, 0), seed=1, x0=1000, fade=260)
    L = sc.new()
    for x, base, w, h, sd in ((1325, 440, 78, 320, 5), (1500, 430, 64, 250, 6), (1210, 450, 52, 200, 7)):
        karst(sc, L, x, base, w, h, top=hx("1C4E55"), bot=GROVE, rim=GOLD, rim_side=-1, rim_a=0.9, veins=1, seed=sd)
    sc.put(L, glow=3, gs=0.35)
    sc.band(420, 34, hx("2F7A78"), 0.55, wav=(10, 0), seed=3, x0=950, fade=300)
    # ribbons
    tide_pts = [(-80, 500), (260, 478), (560, 490), (860, 430), (1120, 420), (1400, 320), (1700, 280)]
    jade_pts = [(-80, 470), (280, 500), (600, 462), (880, 470), (1150, 370), (1420, 380), (1700, 250)]
    L = sc.new()
    ribbon(sc, L, tide_pts, 52, [ROYAL, AZURE, HYDRO, SPRAY, HYDRO], 225, twists=2.2, phase=0.3)
    sc.put(L, glow=14, gs=0.7)
    L = sc.new()
    ribbon(sc, L, jade_pts, 46, [PINE, LAGOON, JADE, MINT, DENDRO], 225, twists=2.0, phase=1.4, sheen=CELADON)
    sc.put(L, glow=14, gs=0.7)
    L = sc.new()
    line(sc, L, [(-60, 485), (270, 490), (580, 476), (870, 450), (1135, 395), (1410, 350), (1680, 265)], GOLD_LIGHT, 1.4, 235)
    sc.put(L, glow=4, gs=0.9)
    # orbs, clouds, leaves
    L = sc.new()
    orb(sc, L, 905, 250, 20, tilt=-20)
    orb(sc, L, 760, 150, 9, tilt=12, core=hx("24489F"))
    br = random.Random(8)
    for _ in range(14):
        bubble(sc, L, br.uniform(640, 1100), br.uniform(160, 420), br.uniform(2, 5), SPRAY, br.randint(70, 160))
    sc.put(L, glow=8, gs=0.6)
    L = sc.new()
    cloud(sc, L, 1330, 482, 28, top=hx("3F938A"), bot=hx("0F3436"), fill_a=0.97)
    cloud(sc, L, 1105, 300, 13, top=hx("3F938A"), bot=hx("164246"), fill_a=0.9, flip=True)
    sc.put(L, glow=4, gs=0.45)
    L = sc.new()
    lr = random.Random(9)
    for _ in range(10):
        leaf(sc, L, lr.uniform(1050, 1580), lr.uniform(170, 430), lr.uniform(8, 16), lr.uniform(0, 360),
             lr.choice([MINT, CELADON, JADE, DENDRO]), lr.randint(140, 220))
    dots(sc, L, 50, (1000, 200, 1600, 460), [DENDRO, MINT, CELADON], 0.6, 1.8, 80, 220, rng=random.Random(10))
    sc.put(L, glow=4, gs=0.9)
    # darken behind the text
    sc.radial(330, 230, 620, INK, 0.45, mode="over", power=1.3, sx=1.3, sy=0.8)
    return sc.image(vignette=0.3, grain=0.008).convert("RGBA")


def text(img):
    logo = Image.open(os.path.join(ROOT, "assets", "larp.png")).convert("RGBA").resize((150, 150), Image.LANCZOS)
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((108, 118, 258, 268), 34, fill=(0, 0, 0, 150))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(14)))
    img.alpha_composite(logo, (100, 100))
    # title with a soft glow
    title = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(title).text((282, 86), "LARP", font=font("Black", 150, display=True), fill=PEARL + (255,))
    halo = title.filter(ImageFilter.GaussianBlur(16))
    img.alpha_composite(Image.eval(halo, lambda v: v // 3))
    img.alpha_composite(title)
    d = ImageDraw.Draw(img, "RGBA")
    sub = "Linux Aesthetic Rice Playground"
    d.text((106, 280), sub, font=font("SemiBold", 38), fill=SPRAY)
    end = 106 + d.textlength(sub, font=font("SemiBold", 38))
    d.line([(108, 336), (end - 14, 336)], fill=GOLD + (170,), width=1)
    d.polygon([(end, 332), (end + 4, 336), (end, 340), (end - 4, 336)], fill=GOLD_LIGHT)
    d.text((106, 348), "A Linux desktop one click away from Windows, made to be riced.", font=font("Regular", 24),
           fill=(200, 210, 230))
    x = 106
    f = font("Medium", 21)
    for i, part in enumerate(["Arch + Hyprland on WSL", "on your GPU", "rices with any AI"]):
        if i:
            d.text((x, 400), "◆", font=font("Regular", 13), fill=GOLD_LIGHT + (220,))
            x += 26
        d.text((x, 395), part, font=f, fill=MIST)
        x += d.textlength(part, font=f) + 14
    # filigree corners
    L = Image.new("RGBA", img.size, (0, 0, 0, 0))
    sc = Scene(W, H, k=1, ss=1)
    filigree(sc, L, 22, 22, 70, GOLD, 200, 1.4)
    filigree(sc, L, W - 22, H - 22, 70, GOLD, 200, 1.4, flip_x=True, flip_y=True)
    img.alpha_composite(L)
    return img


if __name__ == "__main__":
    text(scene()).convert("RGB").save(OUT, quality=90, optimize=True, progressive=True)
    print("wrote", OUT)
