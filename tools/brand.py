#!/usr/bin/env python3
"""LARP visual identity "Jade & Tide": palette, fonts and a small procedural renderer shared by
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


def ellipse_pts(cx, cy, a, b, rot=0.0, t0=0.0, t1=2 * math.pi, n=180):
    r = math.radians(rot)
    cr, sr = math.cos(r), math.sin(r)
    pts = []
    for i in range(n + 1):
        t = t0 + (t1 - t0) * i / n
        x, y = a * math.cos(t), b * math.sin(t)
        pts.append((cx + x * cr - y * sr, cy + x * sr + y * cr))
    return pts


def spiral_pts(cx, cy, r0, r1, turns, start=0.0, n=160, cw=True):
    pts = []
    for i in range(n + 1):
        t = i / n
        a = start + (1 if cw else -1) * turns * 2 * math.pi * t
        r = r0 + (r1 - r0) * t
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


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


# ---- tiles --------------------------------------------------------------------------------
def paste(layer, tile, x, y):
    """alpha_composite tile onto layer at (x, y) layer px, clipped."""
    x, y = int(round(x)), int(round(y))
    W, H = layer.size
    tw, th = tile.size
    sx0, sy0 = max(0, -x), max(0, -y)
    dx0, dy0 = max(0, x), max(0, y)
    w = min(tw - sx0, W - dx0)
    h = min(th - sy0, H - dy0)
    if w <= 0 or h <= 0:
        return
    layer.alpha_composite(tile.crop((sx0, sy0, sx0 + w, sy0 + h)), (dx0, dy0))


def rgba_tile(rgb, alpha):
    """rgb (h,w,3) 0..1, alpha (h,w) 0..1 -> RGBA Image."""
    arr = np.dstack([np.clip(rgb, 0, 1), np.clip(alpha, 0, 1)[..., None]]) * 255
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def overlay(layer, draw_fn):
    """Draw on a fresh transparent image the size of layer, then composite (lets alpha blend)."""
    ov = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(ov))
    layer.alpha_composite(ov)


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


def poly_line(sc, layer, pts, color, width=2.0, alpha=220, closed=False):
    P = [(sc.S(x), sc.S(y)) for x, y in pts]
    if closed:
        P.append(P[0])
    overlay(layer, lambda d: d.line(P, fill=tuple(color[:3]) + (alpha,), width=max(1, int(round(sc.S(width)))),
                                    joint="curve"))


def sparkle(sc, layer, x, y, s, color=PEARL, alpha=255, thin=0.16, cross=True):
    X, Y, R = sc.S(x), sc.S(y), sc.S(s)
    k = R * thin

    def draw(d):
        if cross:
            r2, k2 = R * 0.45, R * 0.06
            d.polygon([(X - r2, Y - r2), (X + k2, Y - k2), (X + r2, Y + r2), (X - k2, Y + k2)],
                      fill=tuple(color[:3]) + (alpha // 3,))
            d.polygon([(X + r2, Y - r2), (X + k2, Y + k2), (X - r2, Y + r2), (X - k2, Y - k2)],
                      fill=tuple(color[:3]) + (alpha // 3,))
        d.polygon([(X, Y - R), (X + k, Y - k), (X + R, Y), (X + k, Y + k), (X, Y + R), (X - k, Y + k),
                   (X - R, Y), (X - k, Y - k)], fill=tuple(color[:3]) + (alpha,))
    overlay(layer, draw)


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


def leaf(sc, layer, x, y, s, ang, color=MINT, alpha=200, vein=None):
    X, Y, L = sc.S(x), sc.S(y), sc.S(s)
    a = math.radians(ang)
    ca, sa = math.cos(a), math.sin(a)
    top, bot = [], []
    n = 40
    for i in range(n + 1):
        t = i / n
        u = (t - 0.5) * L
        hw = L * 0.30 * math.sin(math.pi * t) ** 0.85 * (1.08 - 0.25 * t)
        bend = L * 0.06 * math.sin(math.pi * t)
        top.append((u, -hw + bend))
        bot.append((u, hw + bend))
    pts = top + bot[::-1]
    P = [(X + px * ca - py * sa, Y + px * sa + py * ca) for px, py in pts]
    vein = vein or lerp(color, PEARL, 0.5)
    V = [(X + px * ca - py * sa, Y + px * sa + py * ca) for px, py in
         [((i / 20 - 0.5) * L * 0.92, L * 0.06 * math.sin(math.pi * i / 20)) for i in range(21)]]

    def draw(d):
        d.polygon(P, fill=tuple(color[:3]) + (alpha,))
        d.line(V, fill=tuple(vein[:3]) + (min(255, alpha),), width=max(1, int(L * 0.035)))
    overlay(layer, draw)


def flower(sc, layer, x, y, s, color=PERIWINKLE, alpha=235, rot=0.0, center=GOLD_LIGHT):
    X, Y, R = sc.S(x), sc.S(y), sc.S(s)

    def draw(d):
        for i in range(5):
            a = math.radians(rot + i * 72)
            cx, cy = X + math.cos(a) * R * 0.52, Y + math.sin(a) * R * 0.52
            d.polygon(ellipse_pts(cx, cy, R * 0.52, R * 0.36, rot + i * 72, n=40), fill=tuple(color[:3]) + (alpha,))
        light = lerp(color, PEARL, 0.45)
        for i in range(5):
            a = math.radians(rot + i * 72)
            cx, cy = X + math.cos(a) * R * 0.42, Y + math.sin(a) * R * 0.42
            d.polygon(ellipse_pts(cx, cy, R * 0.26, R * 0.12, rot + i * 72, n=30), fill=light + (alpha // 2,))
        d.ellipse([X - R * 0.16, Y - R * 0.16, X + R * 0.16, Y + R * 0.16], fill=tuple(center[:3]) + (255,))
    overlay(layer, draw)


def cloud(sc, layer, x, y, s, top=PINE, bot=GROVE, line_c=GOLD, fill_a=0.92, flip=False, lw=0.075,
          shape=None, curls=(2, 4), inner=False):
    """Auspicious cloud: lobes with a flat base, gold outline, inner gold curls."""
    u = sc.S(s)
    lobes = shape or [(-0.95, 0.32, 0.66), (0.0, 0.0, 1.0), (1.15, -0.42, 1.28), (2.45, -0.1, 1.05), (3.35, 0.28, 0.72)]
    base = 0.62
    xmin = min(cx - r for cx, cy, r in lobes) - 0.3
    xmax = max(cx + r for cx, cy, r in lobes) + 0.3
    ymin = min(cy - r for cx, cy, r in lobes) - 0.3
    ymax = base + 0.3
    Wt, Ht = int((xmax - xmin) * u), int((ymax - ymin) * u)

    def T(px, py):
        return ((px - xmin) * u, (py - ymin) * u)
    m = Image.new("L", (Wt, Ht), 0)
    d = ImageDraw.Draw(m)
    for cx, cy, r in lobes:
        a, b = T(cx - r, cy - r), T(cx + r, cy + r)
        d.ellipse([a, b], fill=255)
    d.rectangle([0, T(0, base)[1], Wt, Ht], fill=0)
    M = np.asarray(m) > 127
    t = max(1, int(u * lw))
    er = ndimage.binary_erosion(M, iterations=t)
    edge = M & ~er
    Hh, Ww = M.shape
    yy, xx = np.mgrid[0:Hh, 0:Ww].astype(np.float32)
    c0, c1 = np.array(top, np.float32) / 255, np.array(bot, np.float32) / 255
    rgb = np.zeros((Hh, Ww, 3), np.float32)
    g = np.array(line_c, np.float32) / 255
    seams = np.zeros_like(M)
    prev = np.zeros_like(M)
    vis = {}
    # lobes painted left to right (each in front of its left neighbour), seam on its upper-left arc
    order = sorted(range(len(lobes)), key=lambda i: lobes[i][0])
    for i in order:
        cx, cy, r = lobes[i]
        X, Y = T(cx, cy)
        R = r * u
        d = np.sqrt((xx - X) ** 2 + (yy - Y) ** 2)
        disk = (d <= R) & M
        tt = np.clip((yy - (Y - R)) / (2 * R), 0, 1)[..., None]
        col = c0 * (1 - tt) + c1 * tt
        hl = np.clip(1 - np.sqrt((xx - X + R * 0.25) ** 2 + (yy - Y + R * 0.45) ** 2) / (R * 0.9), 0, 1)[..., None] ** 2
        col = col + hl * 0.10
        rgb[disk] = col[disk]
        for j in vis:
            vis[j] &= ~disk
        vis[i] = disk.copy()
        ang = np.degrees(np.arctan2(yy - Y, xx - X))
        ring = (d <= R) & (d > R - t) & prev & M & (ang > -175) & (ang < -40)
        seams |= ring
        prev |= disk
    rest = M & ~prev
    tt = (yy / Hh)[..., None]
    rgb[rest] = (c0 * (1 - tt) + c1 * tt)[rest]
    alpha = M.astype(np.float32) * fill_a
    rgb[seams] = g
    alpha[seams] = 1.0
    rgb[edge] = g
    alpha[edge] = 1.0
    if inner:
        e2 = ndimage.binary_erosion(M, iterations=t * 3)
        e3 = ndimage.binary_erosion(e2, iterations=max(1, t // 2))
        ring = e2 & ~e3
        rgb[ring] = rgb[ring] * 0.45 + g * 0.55
        alpha[ring] = np.maximum(alpha[ring], 0.9)
    for idx in curls:
        cx, cy, r = lobes[idx]
        X, Y = T(cx - 0.05 * r, cy + 0.12 * r)
        cm = Image.new("L", (Ww, Hh), 0)
        ImageDraw.Draw(cm).line(spiral_pts(X, Y, r * u * 0.05, r * u * 0.42, 1.25, start=math.pi * 0.9),
                                fill=255, width=t, joint="curve")
        C = (np.asarray(cm) > 127) & ndimage.binary_erosion(vis[idx], iterations=t)
        rgb[C] = g
        alpha[C] = 1.0
    tile = rgba_tile(rgb, alpha)
    if flip:
        tile = tile.transpose(Image.FLIP_LEFT_RIGHT)
        ox = sc.S(x) - (xmax - 0) * u
    else:
        ox = sc.S(x) + xmin * u
    paste(layer, tile, ox, sc.S(y) + ymin * u)


def orb(sc, layer, x, y, r, core=ROYAL, rim=HYDRO, ring=SPRAY, tilt=-20, ring_k=1.6, alpha=1.0, ring_w=0.06):
    """Water sphere with fresnel rim, highlight and a tilted orbit ring."""
    R = sc.S(r)
    half = int(R * ring_k * 1.15) + 4
    size = 2 * half
    c = half

    def ring_part(front):
        ov = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        d = ImageDraw.Draw(ov)
        pts = ellipse_pts(c, c, R * ring_k, R * ring_k * 0.28, tilt, n=240)
        rr = math.radians(tilt)
        for i in range(1, len(pts)):
            th = 2 * math.pi * i / 240
            if (math.sin(th) > 0) == front:
                a = int((230 if front else 110) * alpha)
                d.line([pts[i - 1], pts[i]], fill=tuple(ring[:3]) + (a,), width=max(1, int(R * ring_w)))
        return ov
    tile = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    if ring:
        tile.alpha_composite(ring_part(False))
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    X, Y = xx - c, yy - c
    d = np.sqrt(X * X + Y * Y) / R
    aa = np.clip((1 - d) * R, 0, 1)
    f = np.clip(d, 0, 1) ** 2.4
    c0, c1 = np.array(core, np.float32) / 255, np.array(rim, np.float32) / 255
    rgb = c0 * (1 - f[..., None]) + c1 * f[..., None]
    hl = np.clip(1 - np.sqrt((X + 0.32 * R) ** 2 + (Y + 0.38 * R) ** 2) / (0.75 * R), 0, 1) ** 2
    rgb = rgb + hl[..., None] * 0.35
    low = np.clip(1 - np.sqrt((X - 0.25 * R) ** 2 + (Y - 0.45 * R) ** 2) / (0.6 * R), 0, 1) ** 2
    rgb = rgb + low[..., None] * np.array(rim, np.float32) / 255 * 0.25
    a = (0.55 + 0.45 * np.clip(d, 0, 1) ** 3) * aa * alpha
    tile.alpha_composite(rgba_tile(rgb, a))
    ov = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    dd = ImageDraw.Draw(ov)
    dd.polygon(ellipse_pts(c - 0.36 * R, c - 0.44 * R, 0.24 * R, 0.11 * R, -38, n=40), fill=(255, 255, 255, int(220 * alpha)))
    dd.ellipse([c - 0.62 * R - R * 0.05, c - 0.12 * R - R * 0.05, c - 0.62 * R + R * 0.05, c - 0.12 * R + R * 0.05],
               fill=(255, 255, 255, int(170 * alpha)))
    arc = ellipse_pts(c, c, 0.82 * R, 0.82 * R, 0, math.radians(15), math.radians(105), 60)
    dd.line(arc, fill=tuple(SPRAY) + (int(150 * alpha),), width=max(1, int(R * 0.05)))
    tile.alpha_composite(ov)
    if ring:
        tile.alpha_composite(ring_part(True))
    paste(layer, tile, sc.S(x) - c, sc.S(y) - c)


def bubble(sc, layer, x, y, r, color=SPRAY, alpha=150):
    X, Y, R = sc.S(x), sc.S(y), sc.S(r)

    def draw(d):
        d.ellipse([X - R, Y - R, X + R, Y + R], fill=tuple(color[:3]) + (alpha // 7,),
                  outline=tuple(color[:3]) + (alpha,), width=max(1, int(R * 0.12)))
        h = R * 0.22
        d.ellipse([X - R * 0.45 - h, Y - R * 0.45 - h, X - R * 0.45 + h, Y - R * 0.45 + h], fill=(255, 255, 255, alpha))
    overlay(layer, draw)


def moon(sc, x, y, r, color=hx("F4F8FF")):
    sc.radial(x, y, r * 8, AZURE, 0.35, power=1.5)
    sc.radial(x, y, r * 3.6, SPRAY, 0.30, power=1.8)
    sc.radial(x, y, r * 1.7, PEARL, 0.45, power=2.2)
    X, Y, R = sc.P(x), sc.P(y), sc.P(r)
    x0, x1, y0, y1 = int(max(0, X - R - 2)), int(min(sc.w, X + R + 3)), int(max(0, Y - R - 2)), int(min(sc.h, Y + R + 3))
    yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    d = np.sqrt((xx - X) ** 2 + (yy - Y) ** 2)
    a = np.clip(R - d + 0.5, 0, 1)
    shade = np.clip(1 - np.sqrt((xx - X + R * 0.25) ** 2 + (yy - Y + R * 0.3) ** 2) / (1.6 * R), 0, 1)
    sub = sc.img[y0:y1, x0:x1]
    col = np.array(color, np.float32) / 255
    disc = col * (0.80 + 0.22 * shade[..., None]) + np.array(SPRAY, np.float32) / 255 * 0.06 * (1 - shade[..., None])
    # soft maria
    for dx, dy, rr, k in ((0.25, -0.1, 0.32, 0.05), (-0.2, 0.3, 0.22, 0.04), (0.35, 0.35, 0.18, 0.035)):
        m = np.clip(1 - np.sqrt((xx - X - dx * R) ** 2 + (yy - Y - dy * R) ** 2) / (rr * R), 0, 1) ** 1.5
        disc = disc - m[..., None] * k
    sc.img[y0:y1, x0:x1] = sub * (1 - a[..., None]) + disc * a[..., None]


def ripples(sc, layer, x, y, rx, ry, n=6, color=SPRAY, alpha=70, width=1.6, rot=0, gap=1.35, rng=None, arcs=True):
    rng = rng or sc.rng
    ov = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for i in range(n):
        f = gap ** i
        a = int(alpha * (1 - i / (n + 1)))
        if arcs:
            for _ in range(2):
                t0 = rng.uniform(0, 2 * math.pi)
                span = rng.uniform(0.6, 2.2)
                pts = ellipse_pts(sc.S(x), sc.S(y), sc.S(rx * f), sc.S(ry * f), rot, t0, t0 + span, 120)
                d.line(pts, fill=tuple(color[:3]) + (a,), width=max(1, int(sc.S(width))))
        else:
            pts = ellipse_pts(sc.S(x), sc.S(y), sc.S(rx * f), sc.S(ry * f), rot, n=240)
            d.line(pts, fill=tuple(color[:3]) + (a,), width=max(1, int(sc.S(width))))
    layer.alpha_composite(ov)


def rain(sc, layer, n, box, color=SPRAY, alpha=40, length=(30, 90), angle=100, width=1.0, rng=None):
    rng = rng or sc.rng
    x0, y0, x1, y1 = box
    a = math.radians(angle)
    ov = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for _ in range(n):
        x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
        L = rng.uniform(*length)
        d.line([(sc.S(x), sc.S(y)), (sc.S(x + L * math.cos(a)), sc.S(y + L * math.sin(a)))],
               fill=tuple(color[:3]) + (int(alpha * rng.uniform(0.4, 1)),), width=max(1, int(sc.S(width))))
    layer.alpha_composite(ov)


def karst(sc, layer, x, base, w, h, top=PINE, bot=GROVE, rim=GOLD, rim_side=1, rim_a=0.85, veins=2, seed=0,
          fade=0.35, lean=None):
    """Tall faceted stone pillar (karst peak) fading into mist at its foot, rim light, gold veins."""
    rng = random.Random(seed)
    u = sc.S(1)
    lean = rng.uniform(-0.25, 0.25) * w if lean is None else lean * w
    pad = 8
    Wt, Ht = int((w * 1.6 + abs(lean) * 2) * u) + 2 * pad, int(h * 1.05 * u) + 2 * pad
    ox, oy = sc.S(x) - Wt / 2, sc.S(base) - Ht + pad

    def T(px, py):
        return (Wt / 2 + px * u, Ht - pad + py * u)
    steps = 6
    left, right, mid = [], [], []
    for i in range(steps + 1):
        t = i / steps
        yv = -h * 0.86 * t
        half = w * (0.5 - 0.17 * t ** 1.3)
        c = lean * t ** 1.5
        left.append(T(c - half * (1 + rng.uniform(-0.12, 0.12)), yv))
        right.append(T(c + half * (1 + rng.uniform(-0.12, 0.12)), yv))
        mid.append(T(c + half * rng.uniform(0.05, 0.3) * rim_side * -1, yv))
    # rounded, slightly lumpy cap between the two top points
    (lx, ly), (rx, ry) = left[-1], right[-1]
    cx, cr = (lx + rx) / 2, (rx - lx) / 2
    cap = []
    for i in range(1, 12):
        a = math.pi * (1 - i / 12)
        bump = 1 + rng.uniform(-0.07, 0.07)
        cap.append((cx + cr * math.cos(a) * bump, min(ly, ry) - h * 0.14 * u * math.sin(a) ** 0.8 * bump))
    mid.append(cap[5])
    poly = left + cap + right[::-1]
    m = Image.new("L", (Wt, Ht), 0)
    ImageDraw.Draw(m).polygon(poly, fill=255)
    # dark facet on the side away from the light
    fm = Image.new("L", (Wt, Ht), 0)
    ImageDraw.Draw(fm).polygon(mid + ((right if rim_side > 0 else left)[::-1]), fill=255)
    M = np.asarray(m).astype(np.float32) / 255
    F = np.asarray(fm.filter(ImageFilter.GaussianBlur(u * 0.8))).astype(np.float32) / 255 * M
    Mb = M > 0.5
    yy = np.linspace(0, 1, Ht, dtype=np.float32)[:, None]
    c0, c1 = np.array(top, np.float32) / 255, np.array(bot, np.float32) / 255
    rgb = np.broadcast_to((c0 * (1 - yy[..., None]) + c1 * yy[..., None]), (Ht, Wt, 3)).copy()
    rgb *= (1 - 0.32 * F)[..., None]
    # horizontal strata
    rows = np.sin(np.linspace(0, h / 9, Ht, dtype=np.float32) + seed)[:, None]
    rgb *= (1 - 0.04 * (rows > 0.8))[..., None]
    fade_a = np.clip((1 - yy) / fade, 0, 1) if fade else np.ones_like(yy)
    alpha = M * fade_a
    sh = max(1, int(u * 3.0))
    shifted = np.roll(Mb, sh * rim_side, axis=1)
    rimm = Mb & ~shifted
    rimm = ndimage.binary_dilation(rimm, iterations=max(1, int(u * 0.6))) & Mb
    g = np.array(rim, np.float32) / 255
    ra = ndimage.gaussian_filter(rimm.astype(np.float32), u * 0.5) * rim_a * np.clip(1.25 - yy * 1.1, 0, 1)
    ra *= Mb
    rgb = rgb * (1 - ra[..., None]) + g * ra[..., None]
    tile = rgba_tile(rgb, alpha)
    vv = Image.new("RGBA", (Wt, Ht), (0, 0, 0, 0))
    dv = ImageDraw.Draw(vv)
    for _ in range(veins):
        px = lean * 0.7 + rng.uniform(-w * 0.18, w * 0.18)
        py = -h * rng.uniform(0.6, 0.88)
        pts = [T(px, py)]
        for _ in range(7):
            px += rng.uniform(-w * 0.07, w * 0.07)
            py += h * rng.uniform(0.04, 0.09)
            pts.append(T(px, py))
        dv.line(pts, fill=tuple(rim[:3]) + (120,), width=max(1, int(u * 1.2)))
    va = np.asarray(vv).astype(np.float32)
    va[..., 3] *= M * fade_a
    tile.alpha_composite(Image.fromarray(va.astype(np.uint8), "RGBA"))
    paste(layer, tile, ox, oy)


def filigree(sc, layer, x, y, s, color=GOLD, alpha=230, width=1.6, flip_x=False, flip_y=False):
    """Corner ornament: two lines meeting in a curl, with a small diamond."""
    fx, fy = (-1 if flip_x else 1), (-1 if flip_y else 1)

    def P(px, py):
        return (sc.S(x + fx * px * s), sc.S(y + fy * py * s))
    w = max(1, int(sc.S(width)))
    col = tuple(color[:3]) + (alpha,)

    def draw(d):
        d.line([P(0.0, 1.0), P(0.0, 0.18)], fill=col, width=w)
        d.line([P(1.0, 0.0), P(0.18, 0.0)], fill=col, width=w)
        sp = spiral_pts(0, 0, 0.02, 0.16, 1.1, start=0, n=60)
        d.line([P(px + 0.18, py + 0.18) for px, py in sp], fill=col, width=w, joint="curve")
        d.line([P(0.0, 0.18), P(0.08, 0.06), P(0.18, 0.0)], fill=col, width=w)
        k = 0.05
        for cx, cy in ((0.0, 1.0), (1.0, 0.0)):
            d.polygon([P(cx, cy - k), P(cx + k, cy), P(cx, cy + k), P(cx - k, cy)], fill=col)
    overlay(layer, draw)


def rounded_mask(size, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius=radius, fill=255)
    return m
