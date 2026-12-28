#!/usr/bin/env python3
"""Nakaniwa — draws docs/brand-board.jpg: one page that shows the whole "Jade & Tide" identity (key
visual, logo, icons, wallpapers, palette, type, terminal). Run make-icon.py, make-menu-icons.py and
make-wallpaper.py (and its panorama) first. Usage: python3 tools/make-board.py [output]"""
import io
import os
import subprocess
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brand import (INK, MIST, NIGHT, PALETTE, PEARL, SILVER, SPRAY, font, hexc, hx, mono,  # noqa: E402
                   rounded_mask)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "brand-board.jpg")
W, H, M, GAP = 2400, 4400, 96, 40
TERM = ["#1a2350", "#e8788a", "#5dbba6", "#d7b46a", "#4a8fe7", "#9b93e8", "#4cc6ee", "#d9dee9",
        "#3a4677", "#f29ba8", "#a6dcbc", "#f2dca0", "#8cc4ff", "#c2bcf5", "#a9f0f4", "#eef3f8"]
ICONS = ["apps", "terminal", "files", "web", "editor", "arrange", "mode", "hidden", "desktop", "close-all", "screenshot",
         "clipboard", "pick", "keys", "fullscreen", "look", "make", "theme", "settings", "restart", "close", "power"]
SURFACE, LINE = (15, 24, 56), (43, 56, 102)


def A(*p):
    return os.path.join(ROOT, *p)


def svg(path, width):
    png = subprocess.run(["rsvg-convert", "-w", str(width), path], check=True, capture_output=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


class Board:
    def __init__(self):
        self.img = Image.new("RGB", (W, H), INK)
        self.d = ImageDraw.Draw(self.img)

    def card(self, x, y, w, h, fill=SURFACE, r=30, line=LINE):
        self.d.rounded_rectangle((x, y, x + w, y + h), r, fill=fill, outline=line, width=2)

    def picture(self, im, x, y, w, h, r=30):
        im = im.convert("RGB").resize((w, h), Image.LANCZOS)
        self.img.paste(im, (x, y), rounded_mask((w, h), r))
        self.d.rounded_rectangle((x, y, x + w - 1, y + h - 1), r, outline=LINE, width=2)

    def put(self, im, x, y):
        self.img.paste(im, (int(x), int(y)), im)

    def title(self, x, y, text, note=""):
        f = font("SemiBold", 40, display=True)
        self.d.text((x, y), text, font=f, fill=PEARL)
        if note:
            self.d.text((x + self.d.textlength(text, font=f) + 24, y + 12), note, font=font("Regular", 26), fill=MIST)

    def text(self, x, y, text, size=26, color=MIST, weight="Regular", anchor=None):
        self.d.text((x, y), text, font=font(weight, size), fill=color, anchor=anchor)


def main():
    b = Board()
    full = W - 2 * M
    # the key visual, over the whole width
    pano = Image.open(A("assets", "naka-panorama.jpg")).convert("RGB")
    b.img.paste(pano, (0, 0))
    fade = Image.new("L", (1, 160))
    fade.putdata([int(255 * (i / 159) ** 1.6) for i in range(160)])
    b.img.paste(Image.new("RGB", (W, 160), INK), (0, 560), fade.resize((W, 160)))
    b.d.text((M - 6, 150), "Jade & Tide", font=font("Bold", 150, display=True), fill=PEARL)
    b.d.text((M, 340), "The identity of Nakaniwa: night tide, jade mist, a thread of gold", font=font("Medium", 40, display=True), fill=SPRAY)

    # the logo
    y = 770
    b.title(M, y, "Logo")
    y += 80
    side = 560
    b.card(M, y, side, side, NIGHT)
    b.put(svg(A("assets", "logo", "nakaniwa.svg"), 400), M + 80, y + 80)
    x = M + side + GAP
    w = full - side - GAP
    b.card(x, y, w, 260)
    px = x + 50
    for s in (128, 96, 64, 48, 40, 32, 24, 20, 16):
        im = svg(A("assets", "logo", "naka-small.svg" if s <= 40 else "naka-medium.svg" if s <= 64 else "nakaniwa.svg"), s)
        b.put(im, px, y + 172 - s)
        b.text(px + s / 2, y + 196, str(s), 22, anchor="ma")
        px += s + 62
    b.text(x + w - 50, y + 60, "simpler drawings", 26, SILVER, anchor="ra")
    b.text(x + w - 50, y + 96, "at 64 and 40 px", 26, SILVER, anchor="ra")
    hw = (w - GAP) // 2
    b.card(x, y + 300, hw, 260, (6, 10, 28))
    b.put(svg(A("assets", "logo", "naka-mark.svg"), 170), x + 60, y + 345)
    b.text(x + 270, y + 384, "The mark", 32, PEARL, "SemiBold")
    b.text(x + 270, y + 430, "in bars and buttons,", 26)
    b.text(x + 270, y + 464, "on a dark background", 26)
    x2 = x + hw + GAP
    b.card(x2, y + 300, hw, 260, (238, 243, 248), line=(238, 243, 248))
    sym = svg(A("assets", "logo", "naka-symbolic.svg"), 170)
    ink = Image.new("RGBA", sym.size, NIGHT + (255,))
    ink.putalpha(sym.getchannel("A"))
    b.put(ink, x2 + 60, y + 345)
    b.text(x2 + 270, y + 384, "One color", 32, NIGHT, "SemiBold")
    b.text(x2 + 270, y + 430, "for print, or on", 26, (74, 88, 122))
    b.text(x2 + 270, y + 464, "a light background", 26, (74, 88, 122))

    # wallpapers
    y += side + 80
    b.title(M, y, "Wallpapers", "one scene: the moon, jade peaks in the mist, the tide, the gold thread")
    y += 80
    pw = (full - 2 * GAP) // 3
    ph = pw * 10 // 16
    for i, (f, n) in enumerate((("jade-tide", "Jade & Tide, the default"), ("tide", "Tide"), ("jade", "Jade"))):
        px = M + i * (pw + GAP)
        b.picture(Image.open(A("assets", "wallpapers", "naka-%s.jpg" % f)), px, y, pw, ph)
        b.text(px + 4, y + ph + 16, n, 26, SILVER)

    # palette
    y += ph + 110
    b.title(M, y, "Palette", "dark grounds, light for what shines; gold is a line, not a fill")
    y += 80
    cols = [(g, n, c) for g, cs in PALETTE for n, c in cs]
    n = 7
    cw, ch, g = (full - (n - 1) * 24) // n, 120, 24
    for i, (_, name, c) in enumerate(cols):
        px, py = M + (i % n) * (cw + g), y + (i // n) * (ch + 104)
        b.card(px, py, cw, ch, c, 24)
        b.text(px + 6, py + ch + 14, name, 26, PEARL, "Medium")
        b.d.text((px + 6, py + ch + 50), hexc(c), font=mono(22), fill=MIST)
    y += -(-len(cols) // n) * (ch + 104) + 36

    # icons
    b.title(M, y, "Icons", "a 24 px grid, one round line; the tile's color says what it is about")
    y += 80
    n, s = 11, 116
    b.card(M, y, full, 2 * s + 3 * 56)
    step = (full - 2 * 60 - s) / (n - 1)
    for i, name in enumerate(ICONS):
        b.put(svg(A("box", "desktop", "icons", name + ".svg"), s), M + 60 + (i % n) * step, y + 56 + (i // n) * (s + 56))
    y += 2 * s + 3 * 56 + 80

    # type and terminal
    hw = (full - GAP) // 2
    b.title(M, y, "Type")
    b.title(M + hw + GAP, y, "Terminal")
    y += 80
    h = 400
    b.card(M, y, hw, h)
    b.d.text((M + 50, y + 40), "Inter", font=font("Bold", 110, display=True), fill=PEARL)
    b.text(M + 360, y + 84, "titles in Inter Display,", 30, SILVER)
    b.text(M + 360, y + 124, "everything else in Inter", 30, SILVER)
    b.d.text((M + 50, y + 218), "JetBrains Mono", font=mono(62, True), fill=SPRAY)
    b.text(M + 54, y + 312, "terminals and code", 30, SILVER)
    x = M + hw + GAP
    b.card(x, y, hw, h, (13, 19, 48))
    m, ly = mono(32), y + 48
    for parts in ([("you@nakaniwa", "#5dbba6"), (" ~ ", "#8a97b3"), ("❯ ", "#d7b46a"), ("rice list", "#d9dee9")],
                  [("* base        ", "#a9f0f4"), ("Jade & Tide", "#8a97b3")],
                  [("  porcelain   ", "#d9dee9"), ("white glaze, cobalt ink", "#8a97b3")],
                  [("  vesper      ", "#d9dee9"), ("dunes at dusk", "#8a97b3")]):
        px = x + 50
        for t, c in parts:
            b.d.text((px, ly), t, font=m, fill=hx(c))
            px += b.d.textlength(t, font=m)
        ly += 48
    sw = (hw - 100 - 7 * 14) / 8
    for i, c in enumerate(TERM):
        px, py = x + 50 + (i % 8) * (sw + 14), y + h - 130 + (i // 8) * 46
        b.d.rounded_rectangle((px, py, px + sw, py + 34), 10, fill=hx(c))
    y += h + 60
    b.text(M, y, "Every picture here is drawn by the scripts of tools/, under Nakaniwa's license (MIT).", 26)
    img = b.img.crop((0, 0, W, y + 90))
    img.save(OUT, quality=90, optimize=True, progressive=True)
    print("wrote", OUT, img.size)


if __name__ == "__main__":
    main()
