#!/usr/bin/env python3
"""LARP — draws the logo: assets/larp.png (1024, docs) and the app icon assets/wsl-desktop.png (256) +
assets/wsl-desktop.ico (16→256) used by the shortcuts, the window and the taskbar (internal file names
kept, see docs/decisions/0010).
Monogram: a bold "L" whose foot is a terminal cursor, on the navy → violet → crimson gradient of
the banner. Needs Pillow and Inter. Usage: python3 tools/make-icon.py"""
from PIL import Image, ImageDraw, ImageFilter

S = 1024
NAVY, VIOLET, CRIMSON = (34, 36, 92), (88, 46, 160), (178, 34, 70)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def logo(size=S):
    k = size / S
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    # diagonal gradient
    grad = Image.new("RGB", (size, size))
    px = grad.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1))
            px[x, y] = lerp(NAVY, VIOLET, t / 0.55) if t < 0.55 else lerp(VIOLET, CRIMSON, (t - 0.55) / 0.45)
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), int(230 * k), fill=255)
    img.paste(grad, (0, 0), mask)
    d = ImageDraw.Draw(img, "RGBA")
    # soft inner highlight
    hl = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(hl).ellipse((int(-200 * k), int(-380 * k), int(900 * k), int(520 * k)), fill=(255, 255, 255, 34))
    hl = hl.filter(ImageFilter.GaussianBlur(int(60 * k) or 1))
    img = Image.alpha_composite(img, Image.composite(hl, Image.new("RGBA", (size, size)), mask))
    d = ImageDraw.Draw(img, "RGBA")
    # the "L": a white stem…
    r = int(46 * k)
    d.rounded_rectangle((int(300 * k), int(230 * k), int(440 * k), int(790 * k)), r, fill=(255, 255, 255))
    # …and a foot that is a terminal cursor (pink), detached like a blinking block
    d.rounded_rectangle((int(300 * k), int(650 * k), int(560 * k), int(790 * k)), r, fill=(255, 255, 255))
    d.rounded_rectangle((int(600 * k), int(650 * k), int(740 * k), int(790 * k)), r, fill=(255, 92, 170))
    # prompt chevron above the cursor
    w = int(52 * k)
    d.line([(int(560 * k), int(300 * k)), (int(700 * k), int(410 * k)), (int(560 * k), int(520 * k))],
           fill=(214, 200, 255), width=w, joint="curve")
    for p in ((560, 300), (700, 410), (560, 520)):
        d.ellipse((int(p[0] * k) - w // 2, int(p[1] * k) - w // 2, int(p[0] * k) + w // 2, int(p[1] * k) + w // 2),
                  fill=(214, 200, 255))
    return img


if __name__ == "__main__":
    big = logo()
    big.save("assets/larp.png", optimize=True)
    big.resize((256, 256), Image.LANCZOS).save("assets/wsl-desktop.png", optimize=True)
    big.save("assets/wsl-desktop.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("wrote assets/larp.png, assets/wsl-desktop.png, assets/wsl-desktop.ico")
