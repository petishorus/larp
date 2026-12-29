#!/usr/bin/env python3
"""Nakaniwa — paints the wallpapers of the Jade & Tide identity (docs/BRAND.md), from code only:

  python3 tools/make-wallpaper.py                       # the three, 2560x1600, into assets/wallpapers/
  python3 tools/make-wallpaper.py tide 0.5 /tmp/t.jpg   # one, at half size, elsewhere
  python3 tools/make-wallpaper.py panorama              # assets/naka-panorama.jpg, 2400x720: the key visual
                                                        # with more open sea on the left (banner, Nakaniwa Setup)

jade-tide  the key visual: a moonlit sea, jade peaks in the mist, two waves of satin and a jade hill
           edged with a gold thread (the logo tells the same story). The base desktop, the banner,
           Nakaniwa Setup and the start screen are all made from it.
tide       the same night, all water
jade       the same night, all forest

The left half and the middle stay quiet: windows and titles go there."""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

W, H = 2560, 1600
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HORIZON = 0.585          # of the height
MOON = (0.622, 0.235)    # its centre
MOON_RADIUS = 84         # px at 2560
# The scene's own coordinates: x is 0..1 across the wallpaper. A wider picture shows more of it on
# the left (x < 0); k is always its height / 1600.


# ---- helpers: images are float RGB in 0..1 ---------------------------------------------------
def rgb(s):
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(t, stops):
    """Colors along t (any shape): stops = [(position, "rrggbb"), …]."""
    xs = [p for p, _ in stops]
    cs = np.array([rgb(c) for _, c in stops])
    return np.stack([np.interp(t, xs, cs[:, i]) for i in range(3)], -1)


def over(img, color, alpha):
    a = np.clip(alpha, 0, 1)[..., None]
    img[:] = img * (1 - a) + color * a


def noise1(x, seed, octaves=5, gain=0.5, base=2.0):
    """Smooth 1D noise in about [-1, 1] (x in 0..1)."""
    rng = np.random.default_rng(seed)
    out, amp, tot, f = np.zeros_like(x), 1.0, 0.0, base
    for _ in range(octaves):
        v = rng.uniform(-1, 1, int(np.ceil(f)) + 4)
        out += amp * ndimage.map_coordinates(v, [x * f + 1], order=3, mode="nearest")
        tot += amp
        amp *= gain
        f *= 2
    return out / tot


def noise2(h, w, cells, seed, octaves=4, gain=0.5, stretch=1.0):
    """Smooth 2D noise in about [-1, 1]; cells: bumps across the width; stretch > 1: flat bumps."""
    rng = np.random.default_rng(seed)
    out, amp, tot = np.zeros((h, w)), 1.0, 0.0
    for _ in range(octaves):
        cy, cx = int(cells * stretch * h / w) + 4, int(cells) + 4
        g = rng.uniform(-1, 1, (cy, cx))
        yy, xx = np.linspace(1, cy - 2.001, h), np.linspace(1, cx - 2.001, w)
        out += amp * ndimage.map_coordinates(g, np.meshgrid(yy, xx, indexing="ij"), order=3, mode="nearest")
        tot += amp
        amp *= gain
        cells *= 2
    return out / tot


# ---- colors ----------------------------------------------------------------------------------
BLUE_1 = [(0, "0a1544"), (0.35, "17378c"), (0.62, "2a68c4"), (0.84, "4aa9e6"), (1, "a6e6f7")]
BLUE_2 = [(0, "081a48"), (0.35, "17509a"), (0.62, "2f8fcf"), (0.84, "62cfee"), (1, "c4f6f8")]
JADE_1 = [(0, "082a38"), (0.35, "15566a"), (0.62, "2f8a8e"), (0.84, "62c0ac"), (1, "c4ecd0")]
JADE_2 = [(0, "0b3a3c"), (0.35, "1f6f6a"), (0.62, "4aa78f"), (0.84, "92d8b0"), (1, "e0f6d6")]
GOLD = [(0, "a8803c"), (0.5, "d9b566"), (1, "fff0c4")]

# layers of peaks, far to near: seed, how many, height min/max, width min/max, from/to (x), roughness
PEAKS = [(3, 16, 0.030, 0.105, 0.014, 0.032, -0.05, 1.05, 0.05), (53, 4, 0.05, 0.150, 0.018, 0.034, -0.05, 0.17, 0.07),
         (17, 8, 0.05, 0.190, 0.016, 0.034, 0.36, 1.05, 0.06), (29, 6, 0.09, 0.290, 0.020, 0.040, 0.66, 1.06, 0.07),
         (38, 4, 0.13, 0.400, 0.026, 0.046, 0.80, 1.08, 0.07)]
FEW_PEAKS = [PEAKS[0], (17, 5, 0.04, 0.12, 0.016, 0.034, 0.62, 1.06, 0.06), (29, 3, 0.08, 0.18, 0.02, 0.04, 0.86, 1.06, 0.07)]

SCENES = {
    "jade-tide": dict(
        sky=[(0, "070d26"), (0.30, "0f1f55"), (0.55, "1b4685"), (0.74, "2f7f9f"), (0.90, "6db7b6"), (1, "a9dccb")],
        sea=[(0, "5aa9b0"), (0.10, "2a6f94"), (0.35, "153c78"), (1, "0a1740")],
        far="5fa6ae", near="08262c", haze="8fd0c6", rim="c8f3e4", moon="fdf6df", halo="9fdcf0",
        peaks=PEAKS, waves=(BLUE_1, BLUE_2, JADE_1, JADE_2)),
    "tide": dict(
        sky=[(0, "060b22"), (0.30, "0d1b4e"), (0.55, "19418a"), (0.76, "2f79bd"), (0.92, "6fb9de"), (1, "b2e2f0")],
        sea=[(0, "5fa9d6"), (0.10, "2b6cb0"), (0.35, "153a7c"), (1, "091540")],
        far="5b95c4", near="081a40", haze="8fc6e6", rim="cdeefb", moon="fbf7ea", halo="a5dcf7",
        peaks=FEW_PEAKS, waves=(BLUE_1, BLUE_2, BLUE_1, BLUE_2)),
    "jade": dict(
        sky=[(0, "061a20"), (0.30, "0c3238"), (0.55, "1a5a5c"), (0.76, "3f9088"), (0.92, "8ecbaf"), (1, "d0ecd2")],
        sea=[(0, "79bfa8"), (0.10, "317f7a"), (0.35, "15504f"), (1, "082428")],
        far="6fb39f", near="06231f", haze="a6dcbc", rim="e2f7da", moon="fdf8e2", halo="c2ecd2",
        peaks=PEAKS, waves=(JADE_1, JADE_1, JADE_1, JADE_2)),
}


# ---- shapes ----------------------------------------------------------------------------------
def towers(x, seed, n, hmin, hmax, wmin, wmax, lo, hi, rough):
    """The crest of a row of karst towers: steep sides, a rounded top, one to three shoulders each."""
    rng = np.random.default_rng(seed)
    crest = np.zeros_like(x)
    for j in range(n):
        cx = lo + (hi - lo) * (j + rng.uniform(0.1, 0.9)) / n
        hh = hmin + (hmax - hmin) * rng.random() ** 1.5
        ww = rng.uniform(wmin, wmax) * (0.55 + 0.6 * hh / hmax)
        parts = [(cx, hh, ww)]
        for _ in range(rng.integers(1, 4)):
            q = rng.uniform(0.35, 0.86)
            parts.append((cx + rng.choice([-1, 1]) * ww * rng.uniform(0.45, 1.25), hh * q, ww * rng.uniform(0.45, 0.85)))
        for px, ph, pw in parts:
            lean = rng.uniform(-0.35, 0.35)
            u = (x - px) / pw
            u = u * (1 + lean * np.sign(u))
            tower = np.clip(1 - np.abs(u) ** rng.uniform(1.5, 2.4), 0, None) ** rng.uniform(0.75, 1.15)
            crest = np.maximum(crest, ph * np.maximum(tower, 0.16 * np.exp(-np.abs(u) * 0.9)))
    crest = crest * (1 + rough * noise1(x, seed + 1, 7, 0.66, 18))
    crest += 0.0032 * np.minimum(1, crest / 0.05) * noise1(x, seed + 2, 6, 0.75, 90)
    return np.clip(crest, 0, None)


def across(img, k):
    """The scene's x of each column."""
    w = img.shape[1]
    return (np.arange(w) - w) / (W * k) + 1


def curve(x, y0, slope, waves):
    return y0 + slope * (np.maximum(x, 0) - 0.5) + sum(a * np.sin(2 * np.pi * (f * x + p)) for a, f, p in waves)


def satin(img, k, top, low, left, right, shine, seed, shadow, rim, opacity=1.0):
    """A wave of satin under the curve `top`; its folds run between `top` and `low`. `left`, `right`:
    its colors on each side of the picture, dark to lit."""
    h = img.shape[0]
    x = across(img, k)
    depth = np.arange(h)[:, None] - top[None, :] * h
    slope = np.sqrt(1 + np.gradient(top * h) ** 2)[None, :]
    img *= (1 - shadow * np.exp(-(np.clip(-depth, 0, None) / slope / (70 * k)) ** 0.9) * (depth < 0))[..., None]
    u = depth / np.maximum((low - top)[None, :] * h, 40 * k)          # 0 at the crest, 1 at the low curve
    grid = np.linspace(0, 1, 4096)
    at = np.clip((u + 0.055 * np.sin(2 * np.pi * (x * 0.8 + seed * 0.13))[None, :] * u + 0.02) / 2.2, 0, 1)
    fold = np.interp(at, grid, noise1(grid, seed, 2, 0.5, 3.2))
    weave = np.interp(at, grid, noise1(grid, seed + 1, 4, 0.6, 16))
    t = np.clip(0.60 - 0.46 * smooth(0, 1.25, u) + 0.44 * fold + 0.055 * weave, 0, 1)
    side = smooth(0.05, 0.95, x + 0.10 * np.sin(2 * np.pi * (u * 0.3 + 0.1)))[..., None]
    col = ramp(t, left) * (1 - side) + ramp(t, right) * side
    gloss = np.clip(fold * 1.5 - 0.30, 0, 1) ** 2 * np.exp(-u * 1.2)
    gloss = gloss * (0.35 + 0.65 * np.sin(np.pi * np.clip(x * 0.9 + 0.08, 0, 1)))[None, :]
    below = np.clip(depth, 0, None) / slope
    edge = np.exp(-below / (2.4 * k)) + 0.45 * np.exp(-below / (16 * k))
    edge = edge * rim * (0.45 + 0.55 * np.sin(np.pi * np.clip(x + 0.02, 0, 1))[None, :])
    col = col + (gloss * 0.38 + edge * 0.55)[..., None] * rgb(shine)
    over(img, col, smooth(-0.8, 0.8, depth / slope) * opacity)


def thread(img, k, path, width):
    """The gold thread: a thin line of metal along a curve, with a soft glow."""
    h = img.shape[0]
    x = across(img, k)
    d = np.abs(np.arange(h)[:, None] - path[None, :] * h) / np.sqrt(1 + np.gradient(path * h) ** 2)[None, :]
    img += (np.exp(-(d / (9 * k)) ** 1.3) * 0.19)[..., None] * rgb("ffd98a")
    metal = 0.62 + 0.38 * np.sin(2 * np.pi * (x * 2.3 + 0.1)) * np.sin(2 * np.pi * (x * 0.7 + 0.3))
    over(img, ramp(metal, GOLD)[None, :, :], 1 - smooth(width * k * 0.5, width * k * 0.5 + 1.2, d))


# ---- the scene, back to front ----------------------------------------------------------------
def sky(img, s, xx, yy, k):
    h, w = img.shape[:2]
    rw = W * k                      # the width of the wallpaper at this size
    x, y, wide = xx / rw, yy / h, w / rw
    over(img, rgb(s["sky"][0][1]), 0.42 * smooth(0.55, 0.0, x) * smooth(1.0, 0.2, y / HORIZON))
    mx, my, r = MOON[0] * rw, MOON[1] * h, MOON_RADIUS * k
    d = np.hypot(xx - mx, yy - my)
    img += (np.exp(-(d / (620 * k)) ** 1.1) * 0.30 + np.exp(-(d / (210 * k)) ** 1.5) * 0.26)[..., None] * rgb(s["halo"])
    veil = noise2(h, w, 2.2 * wide, 41, 6, 0.55, 4.2) + 0.35 * noise2(h, w, 6 * wide, 43, 5, 0.5, 3)
    veil = smooth(0.02, 0.75, veil) * smooth(0.02, 0.16, y) * (1 - smooth(0.36, 0.56, y))
    over(img, rgb(s["halo"]), veil * (0.10 + 0.40 * np.exp(-(d / (620 * k)) ** 1.3)))
    rng = np.random.default_rng(8)
    dots = Image.new("L", (w * 2, h * 2))
    draw = ImageDraw.Draw(dots)
    for _ in range(int(420 * wide)):
        px, py = rng.uniform(rw - w, rw), rng.uniform(0, 1) ** 1.35 * 0.46 * h
        if np.hypot(px - mx, py - my) < 210 * k:
            continue
        q = (rng.uniform(0.45, 1.0) if rng.random() < 0.93 else rng.uniform(1.2, 1.9)) * k * 2
        light = int(rng.uniform(60, 240) * max(0, 1 - (py / (0.5 * h)) ** 1.5))
        px += w - rw
        draw.ellipse((px * 2 - q, py * 2 - q, px * 2 + q, py * 2 + q), fill=light)
    img += (np.asarray(dots.resize((w, h), Image.LANCZOS), float) / 255)[..., None] * rgb("eef6ff")
    seas = ndimage.gaussian_filter(noise2(h, w, 30 * wide, 15, 3), 5 * k)
    limb = np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1))
    moon = rgb(s["moon"]) * (0.86 + 0.14 * limb - 0.05 * smooth(-0.10, 0.35, seas))[..., None]
    over(img, moon, 1 - smooth(r - 1.2, r + 1.2, d))


def peaks(img, s, xx, yy, k):
    h, w = img.shape[:2]
    rw = W * k
    y, mx, line, wide = yy / h, MOON[0] * rw, across(img, k), w / rw
    land = yy < HORIZON * h + 1
    haze = ramp(np.clip(y / HORIZON, 0, 1), s["sky"]) * 0.55 + rgb(s["haze"]) * 0.45
    for i, spec in enumerate(s["peaks"]):
        t = (i + 0.4) / (len(s["peaks"]) - 0.6)                       # 0 far, 1 near
        crest = towers(line, *spec)
        if i == 0 and line[0] < -0.1:                                 # a wider picture: far peaks on the left too
            crest = np.maximum(crest, towers(line, 71, int(-15 * line[0]), 0.025, 0.085, 0.014, 0.032, line[0], -0.04, 0.05))
        crest = ndimage.gaussian_filter1d(crest, 1.1 * k)
        depth = yy - (HORIZON - crest)[None, :] * h
        rock = noise2(h, w, (60 + 14 * i) * wide, 80 + i, 5, 0.6, 0.35)
        slope = ndimage.gaussian_filter1d(np.gradient(crest * h), 5 * k)
        side = np.interp(xx + 0.10 * depth + 14 * k * rock, xx[0], slope)
        face = smooth(-1.1, 1.1, -side * np.sign(xx - mx) + 0.55 * rock)       # turned to the moon or away
        col = (rgb(s["far"]) * (1 - t ** 0.8) + rgb(s["near"]) * t ** 0.8) * (0.80 + 0.34 * face)[..., None]
        rim = np.exp(-np.clip(depth, 0, None) / ((2.2 + 1.2 * i) * k)) * (0.25 + 0.75 * face) * np.exp(-np.abs(xx - mx) / (0.34 * rw))
        col += (rim * 0.42 + face * (1 - t * 0.5) * 0.12)[..., None] * rgb(s["rim"])
        tall = 0.19 - 0.028 * i
        mist = smooth(0, 1, (y - (HORIZON - tall)) / tall)
        mist = np.clip(mist * (1 - 0.10 * i) + 0.22 * noise2(h, w, 5 * wide, 120 + i, 4, 0.5, 3) * mist, 0, 1)[..., None]
        over(img, col * (1 - mist) + haze * mist, smooth(-0.9, 0.9, depth) * land * (0.62 + 0.38 * min(1, 0.35 + t)))
        bank = np.exp(-((y - (HORIZON - 0.012 - 0.014 * (i % 2))) / 0.030) ** 2) * 0.26
        over(img, rgb(s["haze"]), bank * (1 + 0.7 * noise2(h, w, 4 * wide, 140 + i, 4, 0.5, 4)) * land)


def sea(img, s, xx, yy, k):
    """The picture upside down, stirred, and the moon's road on the water."""
    h, w = img.shape[:2]
    rw = W * k
    h0, mx, wide = int(HORIZON * h), MOON[0] * rw, w / rw
    z = np.clip((yy - h0) / (h - h0), 0, 1)
    ry = np.clip(2 * h0 - yy - 1 + noise2(h, w, 16 * wide, 202, 4, 0.6, 12) * (1 + 60 * z) * k, 0, h0 - 1)
    rx = np.clip(xx + w - rw + noise2(h, w, 30 * wide, 201, 4, 0.6, 9) * (2 + 46 * z) * k, 0, w - 1)
    soft = ndimage.gaussian_filter(img, (3 * k, 1.2 * k, 0))
    mirror = np.stack([ndimage.map_coordinates(soft[..., i], [ry, rx], order=1, mode="nearest") for i in range(3)], -1)
    share = (0.72 - 0.50 * smooth(0, 0.55, z))[..., None]
    water = ramp(z, s["sea"]) * (1 - share) + mirror * share
    road = np.exp(-((xx - mx) / ((0.012 + 0.085 * z) * rw)) ** 2)
    glitter = smooth(0.10, 0.42, noise2(h, w, 70 * wide, 203, 3, 0.6, 7) + 0.10 - 0.30 * z) * road
    water += (road * 0.16 * (1 - z) + glitter * 0.62 * (1 - 0.65 * z))[..., None] * rgb(s["moon"])
    img[h0:] = water[h0:]
    # mist on the horizon: the water meets the sky without a line
    reach = int(60 * k)
    near = np.exp(-((yy[h0 - reach:h0 + reach, :1] - h0) / (20 * k)) ** 2)[..., None]
    band = img[h0 - 2 * reach:h0 + 2 * reach]
    fog = ndimage.gaussian_filter1d(band, 16 * k, axis=0)[reach:-reach]
    img[h0 - reach:h0 + reach] = img[h0 - reach:h0 + reach] * (1 - near) + fog * near


def waves(img, s, k):
    x = across(img, k)
    a, b, c, d = s["waves"]
    c1 = curve(x, 0.735, -0.075, [(0.040, 0.62, 0.06), (0.010, 1.35, 0.30)])
    c2 = curve(x, 0.800, 0.020, [(0.046, 0.70, 0.40), (0.010, 1.5, 0.10)])
    c3 = curve(x, 0.900, -0.060, [(0.050, 0.66, 0.95), (0.009, 1.4, 0.55)])
    satin(img, k, c1, c3 - 0.02, a, b, "d2f4ff", 3, 0.30, 0.55, 0.96)
    satin(img, k, c2, curve(x, 0.99, -0.010, [(0.055, 0.60, 0.30)]), b, c, "d8fbff", 11, 0.50, 0.45)
    satin(img, k, c3, curve(x, 1.14, -0.05, [(0.05, 0.6, 0.8)]), c, d, "f0ffe2", 24, 0.55, 0.35)
    thread(img, k, c3, 3.4)


def paint(name, k=1.0, width=None):
    """The scene as a PIL image, k times 2560x1600, or `width` px wide: more sea on the left."""
    s, w, h = SCENES[name], width or int(W * k), int(H * k)
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    xx += W * k - w
    img = ramp(yy / h / HORIZON, s["sky"])
    sky(img, s, xx, yy, k)
    peaks(img, s, xx, yy, k)
    sea(img, s, xx, yy, k)
    waves(img, s, k)
    img *= (1 - 0.34 * smooth(0.34, 0.80, np.hypot(xx / (W * k) - 0.54, (yy / h - 0.50) * 0.85)))[..., None]
    grain = np.random.default_rng(5).normal(0, 0.0045, (h, w))[..., None]
    return Image.fromarray((np.clip(img + grain, 0, 1) * 255 + 0.5).astype(np.uint8))


def main():
    if sys.argv[1:2] == ["panorama"]:
        out = os.path.join(ROOT, "assets", "naka-panorama.jpg")
        paint("jade-tide", 0.45, 2400).save(out, quality=90, optimize=True, progressive=True)
        print(out)
        return
    names = [sys.argv[1]] if len(sys.argv) > 1 else list(SCENES)
    k = float(sys.argv[2]) if len(sys.argv) > 2 else 1.0
    for n in names:
        out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(ROOT, "assets", "wallpapers", "naka-%s.jpg" % n)
        paint(n, k).save(out, quality=91, optimize=True, progressive=True)
        print(out)


if __name__ == "__main__":
    main()
