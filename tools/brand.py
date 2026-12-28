#!/usr/bin/env python3
"""Nakaniwa visual identity "Jade & Tide": palette, fonts and a small procedural renderer shared by
the brand tools (make-icon.py, make-banner.py, make-wallpaper.py, make-board.py).

Everything is drawn from code (no external image), so the art is ours and can be regenerated at
any size. Reference and usage rules: docs/BRAND.md.

Renderer: a Scene holds a float RGB canvas. Shapes are drawn supersampled (ss×) on RGBA tiles,
then composited with an optional soft glow. Coordinates are "design pixels" (the size the scene
was declared with); `k` renders the same design smaller or larger (previews, icons)."""
import functools
import math
import random
import subprocess

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage


def hx(s):
    s = s.lstrip("#")
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


# ---- palette ------------------------------------------------------------------------------
# Tide: night water, royal blue, glowing water, silver, periwinkle
INK = hx("0A1029")         # deepest background
NIGHT = hx("121D47")       # night sky, surfaces
ROYAL = hx("1F3F94")       # deep water
AZURE = hx("3479D0")       # primary blue
HYDRO = hx("4CC6EE")       # glowing water
SPRAY = hx("A9F0F4")       # foam, highlights
SILVER = hx("D9DEE9")      # moonlight, soft text
PERIWINKLE = hx("9B93E8")  # flowers, rare accent
# Jade: forest mist, pine teal, jade, mint, living light
GROVE = hx("0C2427")       # deepest green
PINE = hx("1E5560")        # deep teal
LAGOON = hx("3E9190")      # teal
JADE = hx("5DBBA6")        # primary green
MINT = hx("A6DCBC")        # light green
CELADON = hx("D3EED9")     # palest green
DENDRO = hx("CDE46A")      # living glow (rare, small)
PLUM = hx("7A6CA8")        # muted violet (rare)
# Shared
GOLD = hx("D7B46A")        # ornament lines, cursor
GOLD_LIGHT = hx("F2DCA0")
GOLD_DEEP = hx("9C7638")
PEARL = hx("EEF3F8")       # text
MIST = hx("8A97B3")        # secondary text

# names used by older scripts
ABYSS, DEEP, TIDE, TIDE_LIGHT, JADE_DEEP, LAVENDER = NIGHT, ROYAL, AZURE, SPRAY, PINE, PERIWINKLE

PALETTE = [
    ("Tide", [("Ink", INK), ("Night", NIGHT), ("Royal", ROYAL), ("Azure", AZURE), ("Hydro", HYDRO),
              ("Spray", SPRAY), ("Silver", SILVER), ("Periwinkle", PERIWINKLE)]),
    ("Jade", [("Grove", GROVE), ("Pine", PINE), ("Lagoon", LAGOON), ("Jade", JADE), ("Mint", MINT),
              ("Celadon", CELADON), ("Dendro", DENDRO), ("Plum", PLUM)]),
    ("Shared", [("Gold deep", GOLD_DEEP), ("Gold", GOLD), ("Gold light", GOLD_LIGHT),
                ("Pearl", PEARL), ("Mist", MIST)]),
]


@functools.lru_cache(None)
def _face(family, style):
    """The file of a font and its place in it, wherever the distribution puts it."""
    out = subprocess.run(["fc-match", "-f", "%{family}|%{file}|%{index}", "%s:style=%s" % (family, style)],
                         check=True, capture_output=True, text=True).stdout
    name, path, index = out.split("|")
    if family.split()[0] not in name:
        raise SystemExit("font missing: %s (Arch: inter-font, ttf-jetbrains-mono; Debian: fonts-inter, fonts-jetbrains-mono)" % family)
    return path, int(index) & 0xffff


def font(weight, size, display=False):
    path, index = _face("Inter Display" if display else "Inter", weight)
    return ImageFont.truetype(path, int(size), index=index)


def mono(size, bold=False):
    path, index = _face("JetBrains Mono", "Bold" if bold else "Regular")
    return ImageFont.truetype(path, int(size), index=index)


def hexc(c):
    return "#%02X%02X%02X" % tuple(c[:3])


def lerp(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(len(a)))


def ramp(stops, t):
    """Color along stops [(pos, rgb)…] or evenly spaced [rgb…]."""
    if not isinstance(stops[0][0], (int, float)) or len(stops[0]) != 2:
        n = len(stops) - 1
        stops = [(i / n, c) for i, c in enumerate(stops)]
    if t <= stops[0][0]:
        return stops[0][1]
    for (p0, c0), (p1, c1) in zip(stops, stops[1:]):
        if t <= p1:
            return lerp(c0, c1, (t - p0) / ((p1 - p0) or 1))
    return stops[-1][1]


# ---- geometry -----------------------------------------------------------------------------
def spline(pts, n=400):
    """Catmull-Rom through pts, n samples."""
    p = [pts[0]] + list(pts) + [pts[-1]]
    out = []
    segs = len(pts) - 1
    for i in range(segs):
        p0, p1, p2, p3 = p[i], p[i + 1], p[i + 2], p[i + 3]
        m = max(2, n // segs)
        for j in range(m):
            t = j / m
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1[k]) + (-p0[k] + p2[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2
                                    + (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * t3) for k in (0, 1)))
    out.append(tuple(pts[-1]))
    return out


def normals(path):
    out = []
    for i in range(len(path)):
        a = path[max(0, i - 1)]
        b = path[min(len(path) - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy) or 1
        out.append((-dy / L, dx / L))
    return out


# ---- scene --------------------------------------------------------------------------------
class Scene:
    def __init__(self, W, H, k=1.0, ss=2, seed=7):
        self.W, self.H, self.k, self.ss = W, H, k, ss
        self.w, self.h = max(1, int(round(W * k))), max(1, int(round(H * k)))
        self.img = np.zeros((self.h, self.w, 3), np.float32)
        self.rng = random.Random(seed)

    # design -> layer px / base px
    def S(self, v):
        return v * self.k * self.ss

    def P(self, v):
        return v * self.k

    def new(self):
        return Image.new("RGBA", (self.w * self.ss, self.h * self.ss), (0, 0, 0, 0))

    # -- background fills (base resolution, numpy) --
    def gradient(self, stops, angle=90.0):
        a = math.radians(angle)
        dx, dy = math.cos(a), math.sin(a)
        y, x = np.mgrid[0:self.h, 0:self.w].astype(np.float32)
        span = abs(self.w * dx) + abs(self.h * dy)
        ox = 0 if dx >= 0 else self.w
        oy = 0 if dy >= 0 else self.h
        t = ((x - ox) * dx + (y - oy) * dy) / span
        pos = [s[0] for s in stops]
        for c in range(3):
            self.img[..., c] = np.interp(t, pos, [s[1][c] / 255 for s in stops])

    def _blend(self, sl, col, a, mode):
        c = np.array(col[:3], np.float32) / 255
        a = a[..., None]
        sub = self.img[sl]
        if mode == "screen":
            self.img[sl] = 1 - (1 - sub) * (1 - c * a)
        elif mode == "add":
            self.img[sl] = sub + c * a
        elif mode == "multiply":
            self.img[sl] = sub * (1 - a + c * a)
        else:
            self.img[sl] = sub * (1 - a) + c * a

    def radial(self, x, y, r, col, strength=1.0, mode="screen", power=2.0, sx=1.0, sy=1.0):
        X, Y, R = self.P(x), self.P(y), self.P(r)
        x0, x1 = int(max(0, X - R * sx)), int(min(self.w, X + R * sx + 1))
        y0, y1 = int(max(0, Y - R * sy)), int(min(self.h, Y + R * sy + 1))
        if x0 >= x1 or y0 >= y1:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        d = np.sqrt(((xx - X) / sx) ** 2 + ((yy - Y) / sy) ** 2) / max(R, 1e-3)
        a = np.clip(1 - d, 0, 1) ** power * strength
        self._blend((slice(y0, y1), slice(x0, x1)), col, a, mode)

    def band(self, y, half, col, alpha=0.5, mode="over", wav=(0.0, 0.0), seed=0, x0=0, x1=None, fade=0):
        """Horizontal mist band centered on y (design px), modulated along x."""
        x1 = self.W if x1 is None else x1
        Y, Hh = self.P(y), self.P(half)
        r0, r1 = int(max(0, Y - 3 * Hh)), int(min(self.h, Y + 3 * Hh))
        if r0 >= r1:
            return
        yy, xx = np.mgrid[r0:self.h if False else r1, 0:self.w].astype(np.float32)
        xd = xx / self.k
        off = self.P(wav[0]) * (np.sin(xd / 210 + seed) + 0.5 * np.sin(xd / 97 + seed * 2.3))
        a = np.exp(-((yy - Y - off) / Hh) ** 2) * alpha
        a *= 0.65 + 0.35 * np.sin(xd / 330 + seed * 1.7) * np.sin(xd / 141 + seed)
        if fade:
            a *= np.clip((xd - x0) / fade, 0, 1) * np.clip((x1 - xd) / fade, 0, 1)
        else:
            a *= ((xd >= x0) & (xd <= x1))
        self._blend((slice(r0, r1), slice(0, self.w)), col, np.clip(a, 0, 1), mode)

    # -- layers --
    def put(self, im, op=1.0, mode="over", glow=0.0, gs=1.0):
        small = im.convert("RGBa")
        if self.ss != 1:
            small = small.resize((self.w, self.h), Image.LANCZOS)
        if glow:
            f = 4 if self.w > 600 else 1
            g = small.resize((max(1, self.w // f), max(1, self.h // f)), Image.BILINEAR)
            g = g.filter(ImageFilter.GaussianBlur(max(0.5, self.P(glow) / f)))
            if f != 1:
                g = g.resize((self.w, self.h), Image.BILINEAR)
            G = np.asarray(g, np.float32)[..., :3] / 255
            self.img = 1 - (1 - self.img) * (1 - np.clip(G * gs, 0, 1))
        arr = np.asarray(small, np.float32) / 255
        P, A = arr[..., :3] * op, arr[..., 3:4] * op
        if mode == "screen":
            self.img = 1 - (1 - self.img) * (1 - P)
        elif mode == "add":
            self.img = self.img + P
        else:
            self.img = self.img * (1 - A) + P

    def image(self, vignette=0.35, grain=0.010, seed=3):
        img = np.clip(self.img, 0, 1)
        if vignette:
            y, x = np.mgrid[0:self.h, 0:self.w].astype(np.float32)
            d = ((x / self.w - 0.5) ** 2 + (y / self.h - 0.5) ** 2) * 2
            img = img * (1 - vignette * np.clip(d, 0, 1) ** 1.6)[..., None]
        rng = np.random.default_rng(seed)
        if grain:
            img = img + rng.normal(0, grain, (self.h, self.w, 1)).astype(np.float32)
        out = np.clip(img * 255 + rng.uniform(-0.5, 0.5, img.shape), 0, 255).astype(np.uint8)
        return Image.fromarray(out, "RGB")


# ---- motifs (all coordinates in design px) -------------------------------------------------
def ribbon(sc, layer, pts, width, colors, alpha=230, twists=1.6, phase=0.0, sheen=None, taper=0.85,
           edge=None, n=700):
    """A silk ribbon along a spline: width breathes (twist), a sheen band flips side as it turns."""
    path = [(sc.S(x), sc.S(y)) for x, y in spline(pts, n)]
    nrm = normals(path)
    N = len(path)
    W = sc.S(width)
    body = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    shine = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    db, ds = ImageDraw.Draw(body), ImageDraw.Draw(shine)
    sheen = sheen or SPRAY
    prev = None
    for i in range(N):
        t = i / (N - 1)
        tp = math.sin(math.pi * min(1, max(0, t))) ** taper
        tw = math.cos(math.pi * twists * t + phase)
        half = W * tp * (0.18 + 0.82 * abs(tw)) / 2
        x, y = path[i]
        nx, ny = nrm[i]
        side = 1 if tw >= 0 else -1
        L = (x + nx * half, y + ny * half)
        R = (x - nx * half, y - ny * half)
        S1 = (x + side * nx * half * 0.15, y + side * ny * half * 0.15)
        S2 = (x + side * nx * half * 0.85, y + side * ny * half * 0.85)
        if prev:
            pL, pR, pS1, pS2 = prev
            c = ramp(colors, t)
            a = int(alpha * (0.35 + 0.65 * tp))
            db.polygon([pL, L, R, pR], fill=c + (a,))
            sa = int(150 * tp * (0.4 + 0.6 * (1 - abs(tw))) * (alpha / 255))
            ds.polygon([pS1, S1, S2, pS2], fill=lerp(c, sheen, 0.6) + (sa,))
        prev = (L, R, S1, S2)
    body = body.filter(ImageFilter.GaussianBlur(sc.ss * 0.35))
    layer.alpha_composite(body)
    layer.alpha_composite(shine.filter(ImageFilter.GaussianBlur(sc.ss * 1.2)))
    if edge:
        line(sc, layer, pts, edge[0], edge[1], edge[2] if len(edge) > 2 else 200, n=n)


def line(sc, layer, pts, color, width=2.0, alpha=220, n=600, taper=True):
    path = [(sc.S(x), sc.S(y)) for x, y in spline(pts, n)]
    ov = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    N = len(path)
    for i in range(1, N):
        t = i / (N - 1)
        tp = math.sin(math.pi * t) ** 0.5 if taper else 1
        w = max(1, int(round(sc.S(width) * (0.3 + 0.7 * tp))))
        d.line([path[i - 1], path[i]], fill=tuple(color[:3]) + (int(alpha * (0.2 + 0.8 * tp)),), width=w)
    layer.alpha_composite(ov)


def dots(sc, layer, n, box, colors, rmin=0.8, rmax=2.6, amin=60, amax=230, rng=None, weight=None):
    rng = rng or sc.rng
    x0, y0, x1, y1 = box
    ov = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for _ in range(n):
        x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
        if weight and rng.random() > weight(x, y):
            continue
        r = sc.S(rng.uniform(rmin, rmax) * (rng.random() ** 2.2 * 0.8 + 0.2))
        c = rng.choice(colors)
        d.ellipse([sc.S(x) - r, sc.S(y) - r, sc.S(x) + r, sc.S(y) + r], fill=tuple(c[:3]) + (rng.randint(amin, amax),))
    layer.alpha_composite(ov)


def rounded_mask(size, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius=radius, fill=255)
    return m
