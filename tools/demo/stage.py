"""The Windows desktop around the Nakaniwa window, drawn from scratch: an abstract wallpaper, a taskbar, generic icons."""
import os, subprocess
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
LOGO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "nakaniwa.png")
def font(style, size, fam="Inter"):
    f, i = subprocess.check_output(["fc-match", "-f", "%{file}|%{index}", fam + ":style=" + style], text=True).split("|"); return ImageFont.truetype(f, size, index=int(i) & 0xffff)
def wallpaper(w, h):
    y, x = np.mgrid[0:h, 0:w].astype(np.float32); u = x / w; v = y / h
    c = lambda s: np.array([int(s[i:i+2], 16) for i in (0, 2, 4)], np.float32)
    im = c("0a1433") + (c("16336f") - c("0a1433")) * np.clip(1.15 - v, 0, 1)[..., None]
    glow = np.exp(-(((u - .62) / .42) ** 2 + ((v - .46) / .40) ** 2)); im += (c("3a6fd8") - im) * (glow * .55)[..., None]
    # soft folds of silk, back to front, each one lit along its edge
    pal = ["1d4aa8", "2a62c9", "3b82e6", "5aa6f5", "7a7df0", "3f6fe0", "1f4fb8"]
    for i, p in enumerate(pal):
        t = i / (len(pal) - 1)
        edge = .30 + .085 * i + (.17 - .05 * t) * np.sin(2.6 * u + 1.1 + .55 * i) + .05 * np.sin(6.1 * u + 1.7 * i)
        d = v - edge; a = np.clip(d * h / 1.5, 0, 1)
        lit = np.exp(-np.clip(d, 0, 9) / .035) * .75 + np.exp(-np.clip(d, 0, 9) / .16) * .35
        side = .35 + .65 * np.exp(-((u - (.35 + .07 * i)) / .38) ** 2)
        col = c("0c1d4e") + (c(p) - c("0c1d4e")) * np.clip(.18 + lit * side, 0, 1)[..., None]
        col += (255 - col) * (np.exp(-np.clip(d, 0, 9) / .006) * .35 * side)[..., None]
        sh = np.exp(-np.clip(-d, 0, 9) / .05) * .35 * (d < 0); im *= (1 - sh)[..., None]
        im = im * (1 - a[..., None]) + col * a[..., None]
    im *= (1 - .35 * np.clip((np.hypot(u - .5, v - .5) - .45) / .5, 0, 1))[..., None]
    im += np.random.default_rng(1).normal(0, 1.1, (h, w, 1))
    return Image.fromarray(np.clip(im, 0, 255).astype("uint8"))
def rr(size, r):
    m = Image.new("L", (size[0] * 4, size[1] * 4)); ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0] * 4 - 1, size[1] * 4 - 1], r * 4, fill=255); return m.resize(size, Image.LANCZOS)
def grad(size, a, b):
    m = Image.linear_gradient("L").resize(size); return Image.composite(Image.new("RGB", size, b), Image.new("RGB", size, a), m)
def ico(kind, s):
    """generic app icons, drawn 4x then reduced"""
    n = s * 4; im = Image.new("RGBA", (n, n)); d = ImageDraw.Draw(im); q = lambda *v: [x * n for x in v]
    if kind == "start":
        g = grad((n, n), "#7cc4ff", "#2f7fe6")
        m = Image.new("L", (n, n)); e = ImageDraw.Draw(m)
        for a in (.10, .53):
            for b in (.10, .53): e.rounded_rectangle(q(a, b, a + .37, b + .37), n * .05, fill=255)
        im.paste(g, (0, 0), m)
    elif kind == "search": d.ellipse(q(.16, .16, .66, .66), outline="#e8eefc", width=int(n * .085)); d.line(q(.61, .61, .85, .85), fill="#e8eefc", width=int(n * .10))
    elif kind == "files":
        d.rounded_rectangle(q(.06, .16, .52, .5), n * .07, fill="#d99a2b"); d.rounded_rectangle(q(.06, .26, .94, .86), n * .08, fill="#d99a2b")
        im.paste(grad((n, n), "#ffd976", "#f3b13c"), (0, 0), (lambda m: (ImageDraw.Draw(m).rounded_rectangle(q(.06, .34, .94, .86), n * .08, fill=255), m)[1])(Image.new("L", (n, n))))
    elif kind == "web":
        im.paste(grad((n, n), "#63d6f5", "#2468dc"), (0, 0), (lambda m: (ImageDraw.Draw(m).ellipse(q(.07, .07, .93, .93), fill=255), m)[1])(Image.new("L", (n, n))))
        w = int(n * .045); d.ellipse(q(.32, .07, .68, .93), outline="#ffffffd0", width=w); d.line(q(.08, .5, .92, .5), fill="#ffffffd0", width=w); d.arc(q(.14, -.25, .86, .32), 25, 155, fill="#ffffffd0", width=w); d.arc(q(.14, .68, .86, 1.25), 205, 335, fill="#ffffffd0", width=w)
    elif kind == "mail":
        im.paste(grad((n, n), "#8a8cf5", "#5a55d6"), (0, 0), (lambda m: (ImageDraw.Draw(m).rounded_rectangle(q(.06, .18, .94, .82), n * .09, fill=255), m)[1])(Image.new("L", (n, n))))
        d.line(q(.12, .28, .5, .56, .88, .28), fill="white", width=int(n * .06), joint="curve")
    elif kind == "music":
        im.paste(grad((n, n), "#ff8fa8", "#e0486f"), (0, 0), (lambda m: (ImageDraw.Draw(m).rounded_rectangle(q(.08, .08, .92, .92), n * .2, fill=255), m)[1])(Image.new("L", (n, n))))
        d.ellipse(q(.27, .58, .47, .76), fill="white"); d.ellipse(q(.55, .52, .75, .70), fill="white"); d.line(q(.44, .67, .44, .30, .72, .24, .72, .61), fill="white", width=int(n * .06))
    elif kind == "nakaniwa": im = Image.open(LOGO).convert("RGBA").resize((n, n), Image.LANCZOS)
    return im.resize((s, s), Image.LANCZOS)
class Stage:
    """k = pixels per point; w x h points"""
    BAR = 48
    def __init__(s, w, h, k, clock, date):
        s.k, s.w, s.h = k, w, h; P = s.P = lambda v: int(round(v * k)); W, H = P(w), P(h)
        im = wallpaper(W, H); by = H - P(s.BAR)
        bar = im.crop((0, by - P(30), W, H)).filter(ImageFilter.GaussianBlur(P(22))).crop((0, P(30), W, P(30) + H - by)); im.paste(Image.blend(bar, Image.new("RGB", bar.size, "#101a38"), .62), (0, by))
        d = ImageDraw.Draw(im, "RGBA"); d.line([0, by, W, by], fill=(255, 255, 255, 34), width=max(1, P(.8)))
        f = font("Regular", P(11.5)); d.text((W - P(16), by + P(16)), clock, font=f, fill="#eef3fb", anchor="rm"); d.text((W - P(16), by + P(32)), date, font=f, fill="#eef3fb", anchor="rm")
        x = W - P(16) - int(d.textlength(date, font=f)) - P(26); cy = by + P(24)
        for i in range(3): r = P(4 + 4 * i); d.arc([x - r, cy + P(5) - r, x + r, cy + P(5) + r], 225, 315, fill="#eef3fb", width=max(1, P(1.6)))
        x -= P(28); d.polygon([(x - P(6), cy - P(2.5)), (x - P(3), cy - P(2.5)), (x + P(1), cy - P(6)), (x + P(1), cy + P(6)), (x - P(3), cy + P(2.5)), (x - P(6), cy + P(2.5))], fill="#eef3fb"); d.arc([x - P(3), cy - P(5), x + P(7), cy + P(5)], 310, 50, fill="#eef3fb", width=max(1, P(1.5)))
        s.apps = ["start", "search", "files", "web", "mail", "music", "nakaniwa"]; s.x0 = w / 2 - len(s.apps) * 44 / 2; s.by = h - s.BAR
        s.base = im; s.icons = {a: ico(a, P(26 if a != "search" else 22)) for a in s.apps}
    def spot(s, a): return s.x0 + 44 * s.apps.index(a) + 22, s.by + 24
    def draw(s, hover=0, running=0, press=0):
        im = s.base.copy(); P = s.P
        for a in s.apps:
            x, y = s.spot(a); i = s.icons[a]
            if a == "nakaniwa" and (hover or running):
                ov = Image.new("RGBA", (P(40), P(40)), (255, 255, 255, int(38 * max(hover, running)))); im.paste(ov, (P(x - 20), P(y - 20)), Image.composite(ov.getchannel("A"), Image.new("L", ov.size), rr(ov.size, P(6))))
            if a == "nakaniwa" and press: z = 1 - .14 * press; i = i.resize((int(i.width * z), int(i.height * z)), Image.LANCZOS)
            im.paste(i, (P(x) - i.width // 2, P(y) - i.height // 2), i)
            if a == "nakaniwa" and running: ww = 3 + 7 * running; ImageDraw.Draw(im, "RGBA").rounded_rectangle([P(x - ww), P(y + 18), P(x + ww), P(y + 21)], P(1.5), fill="#7cc4ff")
        return im
