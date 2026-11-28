#!/usr/bin/env python3
"""LARP — draws docs/banner.png (1600x480). Needs Pillow, Inter and a monospace font.
Usage: python3 tools/make-banner.py [output]"""
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1600, 480
OUT = sys.argv[1] if len(sys.argv) > 1 else "docs/banner.png"
INTER = "/usr/share/fonts/opentype/inter/Inter-{}.otf"
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"


def font(w, s):
    return ImageFont.truetype(INTER.format(w), s)


# background: navy → violet → crimson, with a faint grid
img = Image.new("RGB", (W, H))
px = img.load()
stops = [(0.0, (28, 30, 74)), (0.55, (34, 22, 60)), (1.0, (112, 22, 38))]
for x in range(W):
    t = x / (W - 1)
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        if a <= t <= b:
            k = (t - a) / (b - a)
            col = tuple(int(ca[i] + (cb[i] - ca[i]) * k) for i in range(3))
            break
    for y in range(H):
        px[x, y] = col
d = ImageDraw.Draw(img, "RGBA")
for x in range(0, W, 40):
    d.line([(x, 0), (x, H)], fill=(255, 255, 255, 10))
for y in range(0, H, 40):
    d.line([(0, y), (W, y)], fill=(255, 255, 255, 10))

# glow behind the title
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse((60, 70, 760, 330), fill=(140, 90, 255, 70))
img.paste(glow.filter(ImageFilter.GaussianBlur(70)), (0, 0), glow.filter(ImageFilter.GaussianBlur(70)))
d = ImageDraw.Draw(img, "RGBA")

# logo + title + subtitle
logo = Image.open("assets/larp.png").convert("RGBA").resize((150, 150), Image.LANCZOS)
img.paste(logo, (104, 118), logo)
d = ImageDraw.Draw(img, "RGBA")
d.text((282, 108), "LARP", font=font("Black", 150), fill=(255, 255, 255))
d.text((106, 282), "Linux Aesthetic Rice Playground", font=font("SemiBold", 38), fill=(222, 214, 255))
d.text((106, 338), "A Linux desktop one click away from Windows, made to be riced.",
       font=font("Regular", 25), fill=(196, 190, 230))
x = 106
for i, part in enumerate(["LARP Lite · WSL", "LARP Full · VM", "rices with any AI"]):
    if i:
        d.text((x, 388), "·", font=font("Regular", 22), fill=(150, 140, 200)); x += 26
    d.text((x, 388), part, font=font("Medium", 22), fill=(170, 160, 215))
    x += d.textlength(part, font=font("Medium", 22)) + 14

# terminal card
cx, cy, cw, ch = 1010, 92, 520, 300
shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ImageDraw.Draw(shadow).rounded_rectangle((cx + 6, cy + 14, cx + cw + 6, cy + ch + 14), 18, fill=(0, 0, 0, 120))
shadow = shadow.filter(ImageFilter.GaussianBlur(16))
img.paste(shadow, (0, 0), shadow)
d = ImageDraw.Draw(img, "RGBA")
d.rounded_rectangle((cx, cy, cx + cw, cy + ch), 18, fill=(22, 20, 32, 245), outline=(255, 255, 255, 60))
for i, c in enumerate([(255, 95, 86), (255, 189, 46), (39, 201, 63)]):
    d.ellipse((cx + 22 + i * 28, cy + 20, cx + 38 + i * 28, cy + 36), fill=c)
m = ImageFont.truetype(MONO, 23)
lines = [
    [("$ ", (130, 125, 160)), ("rice list", (160, 150, 255))],
    [("  base", (220, 220, 230))],
    [("* ", (120, 220, 140)), ("command-center", (255, 110, 120))],
    [("  hacker", (220, 220, 230))],
    [("$ ", (130, 125, 160)), ("rice dev my-rice", (160, 150, 255))],
    [("✓ ", (120, 220, 140)), ("live: saved → shown", (120, 220, 140))],
]
y = cy + 62
for line in lines:
    xx = cx + 26
    for txt, col in line:
        d.text((xx, y), txt, font=m, fill=col)
        xx += d.textlength(txt, font=m)
    y += 36

img.save(OUT, optimize=True)
print("wrote", OUT)
