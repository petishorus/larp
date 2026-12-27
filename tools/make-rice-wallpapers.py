#!/usr/bin/env python3
"""Wallpapers of the official rices, drawn from code (no outside image), like tools/make-wallpaper.py.

  python3 tools/make-rice-wallpapers.py                      # all three, 2560x1600, into rices/<id>/assets/wallpapers/
  python3 tools/make-rice-wallpapers.py vesper 0.5 /tmp/x.jpg   # one, at half size, elsewhere

porcelain  ink-blue hills in the mist on white glaze, mended with a seam of gold (kintsugi)
basalt     the contour lines of a dark relief, one of them glowing
vesper     dunes at dusk, one behind the other, under a low sun
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

W, H = 2560, 1600
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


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
    """Smooth 1D noise in about [-1, 1] (x in 0..1): cubic between random values, a few octaves."""
    rng = np.random.default_rng(seed)
    out, amp, tot, f = np.zeros_like(x), 1.0, 0.0, base
    for _ in range(octaves):
        n = int(np.ceil(f)) + 4
        v = rng.uniform(-1, 1, n)
        out += amp * ndimage.map_coordinates(v, [x * f + 1], order=3, mode="nearest")
        tot += amp
        amp *= gain
        f *= 2
    return out / tot


def noise2(h, w, cells, seed, octaves=4, gain=0.5):
    """Smooth 2D noise in about [-1, 1]; cells: how many bumps across the width."""
    rng = np.random.default_rng(seed)
    out, amp, tot = np.zeros((h, w)), 1.0, 0.0
    for _ in range(octaves):
        cy, cx = int(cells * h / w) + 4, int(cells) + 4
        g = rng.uniform(-1, 1, (cy, cx))
        yy = np.linspace(1, cy - 2.001, h)
        xx = np.linspace(1, cx - 2.001, w)
        out += amp * ndimage.map_coordinates(g, np.meshgrid(yy, xx, indexing="ij"), order=3, mode="nearest")
        tot += amp
        amp *= gain
        cells *= 2
    return out / tot


def save(img, path, grain, seed=5):
    rng = np.random.default_rng(seed)
    img = np.clip(img + rng.normal(0, grain, img.shape[:2])[..., None], 0, 1)
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    Image.fromarray((img * 255 + 0.5).astype(np.uint8)).save(path, quality=90, optimize=True, progressive=True)


# ---------------------------------------------------------------------------------------------
def vesper(w, h):
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    x, y, k = xx / w, yy / h, w / 2560
    img = ramp(y + 0.05 * (x - 0.6), [(0.0, "1d1436"), (0.20, "3a1f56"), (0.38, "75316b"), (0.52, "c04f6c"),
                                       (0.62, "ee7d63"), (0.70, "ffb072"), (0.80, "ffd39a")])
    sx, sy, r = 0.655 * w, 0.535 * h, 150 * k
    d = np.hypot(xx - sx, yy - sy)
    img += np.exp(-(d / (760 * k)) ** 1.25)[..., None] * rgb("ff8a5c") * 0.34
    img += np.exp(-(d / (300 * k)) ** 1.6)[..., None] * rgb("ffc58a") * 0.30
    # long thin clouds, lit from below
    c = noise2(h, w, 3, 21, 5)
    st = ndimage.zoom(noise2(h // 2, max(8, w // 40), 5, 8, 4), (h / (h // 2), w / max(8, w // 40)), order=1)[:h, :w]
    m = smooth(0.12, 0.62, st + 0.35 * c) * smooth(0.06, 0.24, y) * (1 - smooth(0.46, 0.60, y))
    over(img, ramp(y, [(0.1, "6b3a7c"), (0.35, "e0708a"), (0.52, "ffb98c")]), m * 0.42)
    # first stars
    rng = np.random.default_rng(3)
    L = Image.new("L", (w, h))
    dr = ImageDraw.Draw(L)
    for _ in range(190):
        px, py = rng.uniform(0, w), rng.uniform(0, 1) ** 1.7 * 0.34 * h
        q = rng.uniform(0.5, 1.5) * k
        dr.ellipse((px - q, py - q, px + q, py + q), fill=int(rng.uniform(70, 230) * (1 - py / (0.36 * h))))
    img += (np.asarray(L, float) / 255)[..., None] * rgb("ffeedd")
    # the sun
    disc = 1 - smooth(r - 1.2, r + 1.2, d)
    over(img, ramp((yy - sy + r) / (2 * r), [(0, "fff3d2"), (0.6, "ffdca0"), (1, "ffb877")]), disc)
    # dunes, from the far haze to the dark foreground: each a crest line, a lit side, a shaded side
    line = np.arange(w) / w
    dunes = [  # base, height, seed, bumps, lit, shade, rim
        (0.615, 0.030, 4, 2.2, "e58478", "c9667a", 0.30), (0.665, 0.045, 11, 1.8, "cf6a78", "a64c74", 0.42),
        (0.725, 0.060, 23, 1.5, "ad5073", "7b376a", 0.55), (0.795, 0.075, 35, 1.25, "85406d", "56285a", 0.62),
        (0.880, 0.085, 47, 1.1, "5b2c5c", "371b45", 0.60), (0.985, 0.095, 58, 0.9, "38203f", "1c1029", 0.45)]
    for i, (base, amp, seed, bumps, lit, shade, rim) in enumerate(dunes):
        n = noise1(line, seed, 3, 0.32, bumps)
        crest = (base - amp * (1 - np.abs(n) * 1.55)) * h           # folded noise: sharp dune crests
        crest = ndimage.gaussian_filter1d(crest, (5 - 0.5 * i) * k)
        depth = yy - crest[None, :]
        mask = smooth(-0.8, 0.8, depth)
        # the ridge comes down the dune at an angle: one side faces the sun, the other is in shade
        slope = ndimage.gaussian_filter1d(np.gradient(crest), 9 * k)
        side = np.interp(xx - np.clip(depth, 0, None) * 1.15 - 18 * k * np.sin(depth / (70 * k)), np.arange(w), slope)
        face = smooth(-0.16, 0.16, -side * np.tanh((xx - sx) / (0.16 * w)) + 0.05 * noise2(h, w, 5 + i, 70 + i, 3))
        col = rgb(shade) + (rgb(lit) - rgb(shade)) * face[..., None]
        fall = smooth(0, (0.16 + 0.03 * i) * h, depth)
        nxt = rgb(dunes[min(i + 1, 5)][5])
        col = col * (1 - 0.55 * fall[..., None]) + nxt * 0.55 * fall[..., None]
        # wind ripples on the two near dunes
        if i >= 3:
            warp = noise2(h, w, 7, 90 + i, 3) * 40 * k
            rip = np.sin((depth * (1.0 - 0.0002 * depth) + warp + xx * 0.10) / ((3.2 + 1.5 * (i - 3)) * k))
            col = col * (1 + (0.035 * rip * smooth(6 * k, 60 * k, depth))[..., None])
        near = np.exp(-np.abs(xx - sx) / (0.42 * w))
        glow = np.exp(-np.clip(depth, 0, None) / ((5 + 3 * i) * k)) * rim * (0.25 + 0.75 * near)
        col = col + glow[..., None] * rgb("ffb27a") * 0.75
        over(img, col, mask)
        if i < 4:   # haze between two dunes
            hz = np.exp(-((yy - (base + 0.035) * h) / (0.030 * h)) ** 2) * (0.20 - 0.045 * i)
            over(img, rgb("ffb08a"), hz * (0.4 + 0.6 * near))
    v = np.hypot(x - 0.55, (y - 0.5) * 0.8)
    return img * (1 - 0.30 * smooth(0.35, 0.85, v))[..., None], 0.008


# ---------------------------------------------------------------------------------------------
def basalt(w, h):
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    x, y, k = xx / w, yy / h, w / 2560
    f = noise2(h, w, 2.6, 77, 4, 0.36)
    f += 0.95 * np.exp(-(((x - 0.72) / 0.20) ** 2 + ((y - 0.44) / 0.26) ** 2))    # a summit, right of the middle
    f = ndimage.gaussian_filter(f, 7 * k)
    gy, gx = np.gradient(f)
    g = np.hypot(gx, gy) + 1e-9
    # the relief: light from the top left
    s = 900 / k
    light = (-gx * 0.62 - gy * 0.62) * s / np.sqrt(1 + (g * s) ** 2)
    t = (f - f.min()) / (f.max() - f.min())
    img = ramp(t, [(0, "0c0d0f"), (0.45, "131518"), (1, "1f2226")]) * (1 + 0.34 * light)[..., None]
    step = 0.074

    def contour(level_f, width):     # distance to the nearest line in pixels: the same width everywhere
        dist = np.abs(level_f - np.round(level_f)) / (g / step)
        return 1 - smooth(width * k * 0.5, width * k * 0.5 + 1.1, dist)
    lv = f / step
    major = np.round(lv) % 5 == 0
    flat = smooth(0.00004 / k, 0.00022 / k, g)
    lines = np.where(major, contour(lv, 2.0) * 0.50, contour(lv, 1.0) * 0.27) * flat
    # one line glows: the one around the summit
    level = 0.93
    dist = np.abs(f - level) / g
    near = smooth(0.40, 0.50, x)
    room = 1 - near * np.exp(-(dist / (17 * k)) ** 2)      # the other lines leave it some room
    over(img, ramp(t, [(0, "6a7078"), (1, "c4c9d1")]), lines * (0.55 + 0.6 * t) * room)
    ember = (1 - smooth(1.5 * k, 1.5 * k + 1.2, dist)) * near
    halo = ndimage.gaussian_filter(ember, 26 * k) * 5.0 + ndimage.gaussian_filter(ember, 6 * k) * 1.1
    img += np.clip(halo, 0, 1)[..., None] * rgb("ff5a26") * 0.42
    over(img, rgb("ff7a4a"), ember)
    v = np.hypot(x - 0.6, (y - 0.48) * 0.8)
    return img * (1 - 0.42 * smooth(0.30, 0.85, v))[..., None], 0.006


# ---------------------------------------------------------------------------------------------
def crack(rng, p, q, rough=0.16, n=7):
    """A broken line from p to q (midpoint displacement)."""
    pts = [np.array(p, float), np.array(q, float)]
    for _ in range(n):
        out = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            v = b - a
            out += [(a + b) / 2 + np.array([-v[1], v[0]]) * rng.normal(0, rough), b]
        pts = out
        rough *= 0.86
    return pts


def porcelain(w, h):
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    x, y, k = xx / w, yy / h, w / 2560
    img = ramp(y, [(0, "eef2f3"), (0.45, "f8f8f4"), (1, "eceff0")])
    img += (0.012 * noise2(h, w, 5, 2, 3))[..., None]                             # the glaze is never quite flat
    # a pale sun: a disc of thin glaze with an ink-blue rim
    d = np.hypot(xx - 0.30 * w, yy - 0.36 * h)
    r = 210 * k
    over(img, rgb("dfe8f1"), (1 - smooth(r - 1.5, r + 1.5, d)) * (0.35 + 0.65 * smooth(-r, r, yy - 0.36 * h)))
    over(img, rgb("3f68ae"), (1 - smooth(1.0 * k, 1.0 * k + 1.3, np.abs(d - r - 16 * k))) * 0.50)
    # hills in washes of cobalt: strong along the ridge, thinning into the mist below
    line = np.arange(w) / w
    hills = [(0.60, 0.11, 5, 3.2, "a9bfdc", 0.55), (0.67, 0.17, 19, 2.6, "84a2cd", 0.66),
             (0.76, 0.21, 31, 2.2, "5a80ba", 0.78), (0.87, 0.21, 44, 1.9, "365fa6", 0.88),
             (1.00, 0.20, 52, 1.6, "1c4189", 0.96)]
    for i, (base, amp, seed, bumps, col, op) in enumerate(hills):
        n = noise1(line, seed, 6, 0.45, bumps)
        lift = 0.55 + 0.75 * np.abs(line - 0.42) ** 0.9 * 1.6                      # a valley left of the middle
        crest = (base - amp * (0.42 + 0.75 * n) * lift) * h
        crest = ndimage.gaussian_filter1d(crest, 2.2 * k)
        depth = yy - crest[None, :]
        wash = np.exp(-np.clip(depth, 0, None) / ((0.105 + 0.012 * i) * h))
        bleed = 0.80 + 0.32 * noise2(h, w, 9, 60 + i, 5)                           # pigment pools and thins
        edge = 0.24 * np.exp(-np.clip(depth, 0, None) / (5 * k))
        a = smooth(-0.9, 0.9, depth) * op * np.clip(wash * bleed + edge, 0, 1)
        over(img, rgb("f4f6f5"), smooth(-0.9, 0.9, depth) * (0.62 + 0.30 * smooth(0, 0.12 * h, depth)))
        over(img, rgb(col), a)
    # the seam of gold: the plate was broken there, and mended
    rng = np.random.default_rng(28)
    ss = 2
    L = Image.new("L", (w * ss, h * ss))
    dr = ImageDraw.Draw(L)

    def draw(pts, w0, w1):
        m = len(pts) - 1
        for j in range(m):
            q = (w0 + (w1 - w0) * j / m) * k * ss * (1 + 0.30 * np.sin(j * 0.9) * np.sin(j * 0.23))
            a, b = pts[j] * ss, pts[j + 1] * ss
            dr.line((*a, *b), fill=255, width=max(1, int(round(q))))
            dr.ellipse((b[0] - q / 2, b[1] - q / 2, b[0] + q / 2, b[1] + q / 2), fill=255)
    main_ = crack(rng, (1.01 * w, 0.10 * h), (0.565 * w, 1.01 * h), 0.11)
    draw(main_, 8.5, 6.0)
    for at, to, w0 in ((0.24, (0.60, -0.01), 5.0), (0.46, (1.01, 0.60), 5.5), (0.80, (0.86, 1.01), 4.0)):
        p = main_[int(at * (len(main_) - 1))]
        b = crack(rng, p, (to[0] * w, to[1] * h), 0.085)
        draw(b, w0, 2.2)
    m = np.asarray(L.resize((w, h), Image.LANCZOS), float) / 255
    sh = ndimage.shift(ndimage.gaussian_filter(m, 5 * k), (4 * k, 3 * k))
    over(img, rgb("5b6470"), sh * 0.34)
    # metal: raised, lit from the top left, a little uneven
    hgt = ndimage.gaussian_filter(m, 1.8 * k)
    gy, gx = np.gradient(hgt)
    lit = np.clip(0.52 - (gx + gy) * 2.0 * k + 0.20 * noise2(h, w, 26, 9, 3), 0, 1)
    over(img, ramp(lit, [(0, "7d5418"), (0.4, "b98932"), (0.65, "ddb45c"), (1, "fff0c0")]), m)
    return img, 0.004


SCENES = {"porcelain": porcelain, "basalt": basalt, "vesper": vesper}


def main():
    names = [sys.argv[1]] if len(sys.argv) > 1 else list(SCENES)
    k = float(sys.argv[2]) if len(sys.argv) > 2 else 1.0
    for n in names:
        out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(ROOT, "rices", n, "assets", "wallpapers", n + ".jpg")
        img, grain = SCENES[n](int(W * k), int(H * k))
        save(img, out, grain)
        print(out, os.path.getsize(out) // 1024, "KB")


if __name__ == "__main__":
    main()
