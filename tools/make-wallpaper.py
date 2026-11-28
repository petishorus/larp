#!/usr/bin/env python3
"""LARP wallpapers, drawn from code in the "Jade & Tide" identity (docs/BRAND.md).

  python3 tools/make-wallpaper.py                 # all three, 2560x1600, into assets/wallpapers/
  python3 tools/make-wallpaper.py jade-tide 0.5 /tmp/x.jpg   # one, at half size, elsewhere

jade-tide  the default: night tide on the left, jade mist on the right, two ribbons between
tide       moonlit water, ripples, orbs and rain
jade       stone pillars in jade mist, gold-edged clouds, drifting leaves
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brand import *  # noqa: E402,F401,F403

W, H = 2560, 1600
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def sky_sparkles(sc, box, n=140, colors=(PEARL, SPRAY, SILVER), weight=None):
    L = sc.new()
    dots(sc, L, n, box, list(colors), 0.6, 2.4, 50, 220, weight=weight)
    sc.put(L, glow=4, gs=0.8)


def stars(sc, spots, color=PEARL):
    L = sc.new()
    for x, y, s in spots:
        sparkle(sc, L, x, y, s, color)
    sc.put(L, glow=s * 0.6 if spots else 0, gs=1.0)


def leaves(sc, rng, n, box, colors, smin=18, smax=46, glow=10, alpha=(120, 220)):
    L = sc.new()
    x0, y0, x1, y1 = box
    for _ in range(n):
        leaf(sc, L, rng.uniform(x0, x1), rng.uniform(y0, y1), rng.uniform(smin, smax), rng.uniform(0, 360),
             rng.choice(colors), rng.randint(*alpha))
    sc.put(L, glow=glow, gs=0.9)


# ---------------------------------------------------------------------------------------------
def jade_tide(sc):
    rng = random.Random(11)
    sc.gradient([(0.0, INK), (0.30, hx("0F1C46")), (0.55, hx("0E2340")), (0.78, hx("0D2A31")), (1.0, hx("0B2523"))], 18)
    sc.radial(560, 1250, 1300, ROYAL, 0.55, power=1.7)
    sc.radial(2050, 1100, 1200, PINE, 0.55, power=1.6)
    sc.radial(1280, 1650, 900, LAGOON, 0.20, power=2)
    sc.radial(1300, -200, 1100, NIGHT, 0.6, mode="over", power=1.4)

    # sky: moon, halo rings, stars
    moon(sc, 470, 330, 92)
    L = sc.new()
    ripples(sc, L, 470, 330, 150, 150, n=7, color=SPRAY, alpha=60, width=1.4, gap=1.33, rng=random.Random(3))
    ripples(sc, L, 1250, 430, 380, 95, n=5, color=SPRAY, alpha=45, width=1.4, gap=1.38, rot=-4, rng=random.Random(8))
    sc.put(L, glow=6, gs=0.6)
    sky_sparkles(sc, (0, 0, W, 900), 170, weight=lambda x, y: 1 - y / 1000)
    stars(sc, [(980, 190, 16), (1460, 120, 10), (230, 640, 11), (1880, 260, 13), (2330, 140, 9), (760, 520, 8)])

    # jade side: three planes of stone pillars sinking into mist
    L = sc.new()
    for x, base, w, h, sd in ((1820, 1060, 150, 560, 1), (2140, 1010, 120, 470, 2), (2420, 1080, 170, 640, 3),
                              (1600, 1100, 90, 330, 4)):
        karst(sc, L, x, base, w, h, top=hx("2B6E73"), bot=hx("1B4B52"), rim=MINT, rim_a=0.35, veins=0, seed=sd)
    sc.put(L, op=0.55)
    sc.radial(2080, 640, 700, CELADON, 0.10, power=2.0)
    sc.band(1000, 70, hx("3E8C8A"), 0.45, wav=(18, 0), seed=1, x0=1350, fade=500)
    L = sc.new()
    for x, base, w, h, sd in ((1960, 1240, 190, 760, 5), (2330, 1200, 150, 600, 6), (1700, 1260, 120, 470, 7)):
        karst(sc, L, x, base, w, h, top=hx("1C4E55"), bot=GROVE, rim=GOLD, rim_side=-1, rim_a=0.9, veins=1, seed=sd)
    sc.put(L, glow=5, gs=0.35)
    sc.band(1190, 80, hx("2F7A78"), 0.55, wav=(22, 0), seed=3, x0=1250, fade=600)
    sc.band(1330, 110, hx("1E5A5C"), 0.6, wav=(30, 0), seed=5, x0=1100, fade=700)

    # tide side: light rain over the water
    L = sc.new()
    rain(sc, L, 160, (-100, 0, 1300, 1500), SPRAY, 22, (40, 120), 102, 1.0, rng=random.Random(5))
    sc.put(L)

    # the two ribbons, crossing twice, with a gold thread between them
    tide_pts = [(-150, 1430), (300, 1290), (760, 1330), (1180, 1150), (1600, 1180), (2020, 960), (2400, 900), (2750, 700)]
    jade_pts = [(-150, 1250), (320, 1400), (800, 1220), (1220, 1310), (1650, 1060), (2050, 1120), (2420, 820), (2750, 780)]
    L = sc.new()
    ribbon(sc, L, tide_pts, 120, [ROYAL, AZURE, HYDRO, SPRAY, HYDRO], alpha=225, twists=2.4, phase=0.3)
    sc.put(L, glow=30, gs=0.75)
    L = sc.new()
    ribbon(sc, L, jade_pts, 105, [PINE, LAGOON, JADE, MINT, DENDRO], alpha=225, twists=2.1, phase=1.4, sheen=CELADON)
    sc.put(L, glow=30, gs=0.75)
    L = sc.new()
    tr = random.Random(17)
    for pts, cols in ((tide_pts, [SPRAY, PEARL, HYDRO]), (jade_pts, [CELADON, DENDRO, MINT])):
        path = spline(pts, 300)
        for _ in range(70):
            px, py = path[tr.randrange(len(path))]
            r = tr.uniform(0.8, 3.2) * (tr.random() ** 2 * 0.8 + 0.2)
            X, Y = px + tr.gauss(0, 30), py + tr.gauss(0, 30)
            dots(sc, L, 1, (X, Y, X + 0.01, Y + 0.01), cols, r, r, 120, 255, rng=tr)
    sc.put(L, glow=6, gs=1.0)
    L = sc.new()
    ribbon(sc, L, [(-150, 1180), (420, 1150), (900, 1050), (1350, 990), (1800, 870), (2300, 720), (2750, 600)], 26,
           [AZURE, HYDRO, SPRAY], alpha=150, twists=3.0, phase=0.8)
    ribbon(sc, L, [(-150, 1520), (500, 1500), (1100, 1440), (1700, 1330), (2200, 1300), (2750, 1180)], 22,
           [LAGOON, JADE, MINT], alpha=140, twists=2.6, phase=0.2, sheen=CELADON)
    sc.put(L, glow=12, gs=0.6)
    L = sc.new()
    gold_pts = [(-100, 1340), (330, 1345), (780, 1275), (1200, 1230), (1625, 1120), (2040, 1040), (2410, 860), (2700, 740)]
    line(sc, L, gold_pts, GOLD_LIGHT, 2.2, 235)
    sc.put(L, glow=8, gs=0.9)

    # foreground clouds: a night one on the left, jade ones on the right
    L = sc.new()
    cloud(sc, L, 2080, 1470, 78, top=hx("3F938A"), bot=hx("0F3436"), fill_a=0.96)
    cloud(sc, L, 1560, 900, 34, top=hx("3F938A"), bot=hx("164246"), fill_a=0.85, flip=True)
    cloud(sc, L, 140, 1530, 66, top=hx("3462C0"), bot=hx("0D1840"), fill_a=0.96, flip=True)
    sc.put(L, glow=7, gs=0.45)

    # orbs and bubbles on the tide side
    L = sc.new()
    orb(sc, L, 330, 960, 50, tilt=-22)
    orb(sc, L, 820, 700, 26, tilt=14, core=hx("24489F"))
    orb(sc, L, 1120, 980, 15, tilt=-8, ring=None)
    br = random.Random(8)
    for _ in range(26):
        x = br.uniform(60, 1300)
        y = br.uniform(620, 1480)
        bubble(sc, L, x, y, br.uniform(3, 12), SPRAY, br.randint(70, 170))
    sc.put(L, glow=14, gs=0.6)

    # periwinkle flowers by the night cloud
    L = sc.new()
    fr = random.Random(4)
    for x, y, s in ((430, 1490, 22), (500, 1540, 17), (380, 1560, 15), (560, 1480, 12), (300, 1470, 13), (610, 1545, 10)):
        flower(sc, L, x, y, s, PERIWINKLE, 235, rot=fr.uniform(0, 72))
    sc.put(L, glow=8, gs=0.5)

    # leaves drifting off the jade ribbon
    leaves(sc, random.Random(9), 16, (1450, 640, 2500, 1350), [MINT, CELADON, JADE, DENDRO], 16, 40)
    stars(sc, [(1630, 1090, 18), (2240, 930, 14), (980, 1240, 12), (1280, 1170, 9)], GOLD_LIGHT)
    L = sc.new()
    dots(sc, L, 90, (1300, 700, 2560, 1500), [DENDRO, MINT, CELADON], 0.8, 2.6, 80, 230, rng=random.Random(12))
    sc.put(L, glow=6, gs=0.9)


def tide(sc):
    sc.gradient([(0.0, INK), (0.40, hx("13235C")), (0.70, hx("1D4596")), (0.76, hx("10235A")), (1.0, hx("0A1438"))], 90)
    sc.radial(1280, 1180, 1500, AZURE, 0.35, power=1.6)
    # light column rising from the sea
    sc.radial(1280, 640, 1100, HYDRO, 0.22, power=1.8, sx=0.20, sy=1.0)
    sc.radial(1280, 700, 900, SPRAY, 0.14, power=2.2, sx=0.07, sy=1.0)
    sc.radial(1280, 1150, 500, SPRAY, 0.25, power=2.0, sx=1.0, sy=0.25)
    moon(sc, 2020, 290, 96)
    L = sc.new()
    for i, (y, rx) in enumerate(((330, 150), (560, 230), (800, 320), (1040, 420))):
        ripples(sc, L, 1280, y, rx, rx * 0.18, n=2, color=SPRAY, alpha=110 - i * 15, width=1.8, gap=1.12, arcs=False)
    ripples(sc, L, 2020, 290, 150, 150, n=5, color=SPRAY, alpha=50, width=1.3, gap=1.3, rng=random.Random(4))
    sc.put(L, glow=9, gs=0.8)
    sky_sparkles(sc, (0, 0, W, 1150), 240, weight=lambda x, y: 1 - y / 1250)
    stars(sc, [(1280, 200, 30), (620, 240, 14), (1660, 520, 11), (300, 420, 10), (2330, 640, 12), (900, 700, 9)])
    # the sea: horizon at 1215, glints under the moon and the column
    sc.band(1215, 10, SPRAY, 0.35, mode="screen", seed=1)
    L = sc.new()
    gr = random.Random(14)
    for cx, k in ((2020, 1.0), (1280, 0.8)):
        for _ in range(int(110 * k)):
            y = gr.uniform(1225, 1600)
            dy = (y - 1215) / 385
            x = cx + gr.gauss(0, 30 + dy * 230)
            ln = gr.uniform(10, 40) * (0.5 + dy * 1.6)
            poly_line(sc, L, [(x - ln, y), (x + ln, y)], SPRAY, 1.2 + dy * 1.4, int(gr.randint(60, 170) * (1 - dy * 0.4)))
    sc.put(L, glow=5, gs=0.8)
    L = sc.new()
    rain(sc, L, 300, (-100, -100, W + 100, 1200), SPRAY, 22, (40, 140), 98, 1.0, rng=random.Random(6))
    sc.put(L)
    # waves sweeping across the sea, crossing below the column
    L = sc.new()
    ribbon(sc, L, [(-200, 1300), (400, 1420), (900, 1330), (1280, 1250), (1700, 1350), (2200, 1430), (2760, 1320)],
           130, [ROYAL, AZURE, HYDRO, SPRAY, HYDRO, AZURE], 220, twists=2.4, phase=0.2)
    sc.put(L, glow=30, gs=0.65)
    L = sc.new()
    ribbon(sc, L, [(-200, 1480), (500, 1300), (1000, 1400), (1280, 1300), (1600, 1250), (2150, 1360), (2760, 1500)],
           110, [ROYAL, AZURE, PERIWINKLE, SPRAY, HYDRO, ROYAL], 210, twists=2.0, phase=1.3)
    sc.put(L, glow=30, gs=0.65)
    L = sc.new()
    line(sc, L, [(-100, 1390), (450, 1365), (950, 1365), (1280, 1275), (1650, 1300), (2180, 1395), (2700, 1410)], GOLD_LIGHT, 2.0, 225)
    sc.put(L, glow=8, gs=0.9)
    L = sc.new()
    orb(sc, L, 560, 780, 66, tilt=-18)
    orb(sc, L, 1960, 900, 46, tilt=20)
    orb(sc, L, 900, 470, 24, tilt=8, core=hx("24489F"))
    orb(sc, L, 1620, 640, 28, tilt=-14)
    orb(sc, L, 1130, 960, 14, ring=None)
    br = random.Random(13)
    for _ in range(55):
        bubble(sc, L, br.uniform(80, 2480), br.uniform(420, 1180), br.uniform(3, 13), SPRAY, br.randint(70, 170))
    sc.put(L, glow=16, gs=0.6)
    L = sc.new()
    cloud(sc, L, 2010, 1560, 72, top=hx("3462C0"), bot=hx("0D1840"), fill_a=0.97)
    cloud(sc, L, 470, 1580, 64, top=hx("3462C0"), bot=hx("0D1840"), fill_a=0.97, flip=True)
    sc.put(L, glow=7, gs=0.45)
    L = sc.new()
    fr = random.Random(7)
    for _ in range(18):
        x = fr.choice((fr.uniform(40, 760), fr.uniform(1800, 2520)))
        flower(sc, L, x, fr.uniform(1470, 1590), fr.uniform(9, 22), fr.choice((PERIWINKLE, hx("B3ADF2"))), 235,
               rot=fr.uniform(0, 72))
    sc.put(L, glow=8, gs=0.5)


def jade(sc):
    sc.gradient([(0.0, hx("0A1C1F")), (0.45, hx("123A3E")), (0.8, hx("1D5A5A")), (1.0, hx("2A7468"))], 90)
    sc.radial(1700, 380, 1300, LAGOON, 0.40, power=1.6)
    sc.radial(1750, 380, 420, CELADON, 0.18, power=2.2)
    sc.radial(600, 1500, 1200, PINE, 0.5, power=1.6)
    # big faint ring of light
    L = sc.new()
    ripples(sc, L, 1750, 520, 360, 360, n=3, color=MINT, alpha=60, width=1.6, gap=1.45, arcs=False)
    ripples(sc, L, 1750, 520, 300, 300, n=4, color=GOLD_LIGHT, alpha=50, width=1.2, gap=1.5, rng=random.Random(5))
    sc.put(L, glow=8, gs=0.6)
    sky_sparkles(sc, (0, 0, W, 1000), 150, colors=(CELADON, MINT, GOLD_LIGHT), weight=lambda x, y: 1 - y / 1100)
    # far, mid, near pillars
    L = sc.new()
    for i, (x, h) in enumerate(((180, 520), (520, 380), (900, 600), (1300, 440), (2200, 560), (2480, 420), (1600, 300))):
        karst(sc, L, x, 1000, 110 + (i % 3) * 30, h, top=hx("3D8580"), bot=hx("2A6A66"), rim=CELADON, rim_a=0.3, veins=0, seed=20 + i)
    sc.put(L, op=0.5)
    sc.band(950, 80, hx("5FA79A"), 0.5, wav=(20, 0), seed=2, fade=0)
    L = sc.new()
    for i, (x, h, w) in enumerate(((340, 760, 190), (1040, 660, 160), (2040, 820, 210), (2400, 600, 150))):
        karst(sc, L, x, 1220, w, h, top=hx("1F5458"), bot=hx("123A3E"), rim=GOLD, rim_side=1 if x < 1600 else -1,
              rim_a=0.9, veins=3, seed=40 + i)
    sc.put(L, glow=5, gs=0.35)
    sc.band(1180, 90, hx("3F8D86"), 0.55, wav=(26, 0), seed=4)
    sc.band(1340, 120, hx("24635F"), 0.6, wav=(30, 0), seed=7)
    # living ribbon spiralling up through the scene
    L = sc.new()
    ribbon(sc, L, [(-120, 1380), (420, 1250), (900, 1360), (1280, 1120), (1520, 820), (1840, 700), (2150, 520),
                   (2420, 260), (2700, 60)], 110, [PINE, LAGOON, JADE, MINT, DENDRO, CELADON], 225,
           twists=2.6, phase=0.6, sheen=CELADON)
    sc.put(L, glow=30, gs=0.6)
    L = sc.new()
    line(sc, L, [(-100, 1300), (430, 1310), (900, 1300), (1300, 1080), (1540, 800), (1860, 680), (2180, 480), (2600, 120)], GOLD_LIGHT, 2.0, 225)
    sc.put(L, glow=8, gs=0.9)
    L = sc.new()
    cloud(sc, L, 1880, 1480, 86, top=hx("3F938A"), bot=hx("0F3436"), fill_a=0.96)
    cloud(sc, L, 360, 1520, 70, top=hx("3F938A"), bot=hx("0F3436"), fill_a=0.96, flip=True)
    cloud(sc, L, 820, 700, 32, top=hx("3F938A"), bot=hx("164246"), fill_a=0.8)
    cloud(sc, L, 2380, 420, 28, top=hx("3F938A"), bot=hx("164246"), fill_a=0.8, flip=True)
    sc.put(L, glow=7, gs=0.45)
    leaves(sc, random.Random(31), 30, (100, 300, 2500, 1450), [MINT, CELADON, JADE, DENDRO], 16, 44)
    stars(sc, [(1750, 520, 26), (1500, 860, 14), (980, 1180, 12), (2160, 700, 11), (600, 600, 10)], GOLD_LIGHT)
    L = sc.new()
    dots(sc, L, 160, (0, 500, W, 1550), [DENDRO, MINT, CELADON], 0.8, 2.8, 80, 230, rng=random.Random(33))
    sc.put(L, glow=6, gs=0.9)


SCENES = {"jade-tide": jade_tide, "tide": tide, "jade": jade}


def render(name, k=1.0):
    sc = Scene(W, H, k=k, ss=2, seed=1)
    SCENES[name](sc)
    return sc.image(vignette=0.38, grain=0.010)


def main():
    names = [sys.argv[1]] if len(sys.argv) > 1 else list(SCENES)
    k = float(sys.argv[2]) if len(sys.argv) > 2 else 1.0
    for n in names:
        out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(ROOT, "assets", "wallpapers", "larp-%s.jpg" % n)
        render(n, k).save(out, quality=92, optimize=True, progressive=True)
        print(out)


if __name__ == "__main__":
    main()
