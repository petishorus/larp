#!/usr/bin/env python3
"""Nakaniwa — the logo (Jade & Tide identity, docs/BRAND.md), drawn as vectors, then rendered:

  assets/logo/nakaniwa.svg         the emblem: a pearl "L", a prompt ">", a gold cursor, on the tide,
                               with a jade hill and its gold thread
  assets/logo/naka-small.svg   the same for 32 px and less: bigger shapes, no hill, no shadow
  assets/logo/naka-mark.svg    the shapes alone, for a dark background
  assets/logo/naka-symbolic.svg  one colour (currentColor), for bars and menus
  box/desktop/icons/nakaniwa.png, naka-mark.svg  the emblem (a picture: Qt draws neither the clip nor the
                               shadow of the SVG) and the shapes alone, for the desktop; the shapes are
                               also in the base look's bar
  assets/nakaniwa.png              the emblem, 1024 px (docs, the installer, Nakaniwa.exe's start screen)
  assets/nakaniwa-icon.png/.ico  the app icon, 256 px and 16 to 256

Needs rsvg-convert (package librsvg) and Pillow. Usage: python3 tools/make-icon.py"""
import io
import os
import shutil
import subprocess

from PIL import Image

S = 1024
SIZES = (16, 20, 24, 32, 40, 48, 64, 128, 256)

GRADIENTS = """\
    <linearGradient id="tide" x1=".1" y1="0" x2=".9" y2="1">
      <stop offset="0" stop-color="#1b3a94"/><stop offset=".42" stop-color="#2465b9"/>
      <stop offset=".74" stop-color="#2c8c9c"/><stop offset="1" stop-color="#4db69c"/>
    </linearGradient>
    <radialGradient id="light" cx=".22" cy=".06" r=".85">
      <stop offset="0" stop-color="#8fdcff" stop-opacity=".42"/><stop offset="1" stop-color="#8fdcff" stop-opacity="0"/>
    </radialGradient>
"""
SHAPES = """\
    <linearGradient id="pearl" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#dbe5f1"/>
    </linearGradient>
    <linearGradient id="gold" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#ffe9b0"/><stop offset="1" stop-color="#e0b258"/>
    </linearGradient>
    <linearGradient id="spray" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#a4eeff"/><stop offset="1" stop-color="#b9f2d6"/>
    </linearGradient>
"""
WAVES = """\
    <linearGradient id="wave" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#1b4fb4" stop-opacity=".9"/><stop offset="1" stop-color="#6fd3ea" stop-opacity=".75"/>
    </linearGradient>
    <linearGradient id="hill" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#1a6f80"/><stop offset=".6" stop-color="#4db69c"/><stop offset="1" stop-color="#a9dfbd"/>
    </linearGradient>
    <linearGradient id="rim" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#fff" stop-opacity=".42"/><stop offset=".4" stop-color="#fff" stop-opacity=".06"/>
      <stop offset="1" stop-color="#fff" stop-opacity=".14"/>
    </linearGradient>
    <filter id="soft" x="-30%" y="-30%" width="160%" height="160%">
      <feDropShadow dx="0" dy="16" stdDeviation="22" flood-color="#07103a" flood-opacity=".42"/>
    </filter>
"""


def tile(m=0, r=232):
    """A square with smooth ("continuous") corners, m px inside the edge."""
    w = S - 2 * m
    r = min(r, w / 2 / 1.5287)
    corner = [(1.528665, 0), (1.088493, 0), (.868407, 0), (.669934, .065496), (.631494, .074911),
              (.372824, .169059), (.169060, .372824), (.074911, .631494), (0, .868407), (0, 1.088493),
              (0, 1.528665)]
    turns = (lambda x, y: (m + w - x, m + y), lambda x, y: (m + w - y, m + w - x),
             lambda x, y: (m + x, m + w - y), lambda x, y: (m + y, m + x))
    out = []
    for i, turn in enumerate(turns):
        p = [f"{a:.1f} {b:.1f}" for a, b in (turn(x * r, y * r) for x, y in corner)]
        out.append(f"{'L' if i else 'M'}{p[0]}C{p[1]} {p[2]} {p[3]}L{p[4]}C{p[5]} {p[6]} {p[7]}C{p[8]} {p[9]} {p[10]}")
    return "".join(out) + "Z"


def shapes(small=False, colour=None):
    """The L, the prompt and the cursor. `small`: thicker, for 32 px and less."""
    pearl, spray, gold = (colour,) * 3 if colour else ("url(#pearl)", "url(#spray)", "url(#gold)")
    if small:
        return (f'<path d="M192 184a36 36 0 0 1 36-36h88a36 36 0 0 1 36 36V676h148a36 36 0 0 1 36 36v88a36 36 0 0 1-36 36H256a64 64 0 0 1-64-64Z" fill="{pearl}"/>\n'
                f'    <path d="M522 218L722 390L522 562" fill="none" stroke="{spray}" stroke-width="128" stroke-linecap="round" stroke-linejoin="round"/>\n'
                f'    <rect x="632" y="676" width="200" height="160" rx="36" fill="{gold}"/>')
    return (f'<path d="M246 232a44 44 0 0 1 44-44h44a44 44 0 0 1 44 44V632h150a40 40 0 0 1 40 40v52a40 40 0 0 1-40 40H318a72 72 0 0 1-72-72Z" fill="{pearl}"/>\n'
            f'    <path d="M524 252L694 396L524 540" fill="none" stroke="{spray}" stroke-width="96" stroke-linecap="round" stroke-linejoin="round"/>\n'
            f'    <rect x="626" y="632" width="152" height="132" rx="40" fill="{gold}"/>')


def svg(body, defs="", box=f"0 0 {S} {S}", size=""):
    head = f'<svg xmlns="http://www.w3.org/2000/svg"{size} viewBox="{box}">\n  <title>Nakaniwa</title>\n'
    return head + (f"  <defs>\n{defs}  </defs>\n" if defs else "") + body + "\n</svg>\n"


def emblem():
    clip = f'    <clipPath id="tile"><path d="{tile()}"/></clipPath>\n'
    hill = "M0 900C200 950 370 916 552 850S850 772 1024 838"
    return svg(f"""\
  <g clip-path="url(#tile)">
    <rect width="{S}" height="{S}" fill="url(#tide)"/>
    <rect width="{S}" height="{S}" fill="url(#light)"/>
    <path d="M0 742C170 676 330 694 520 780S850 892 1024 770V1024H0Z" fill="url(#wave)"/>
    <path d="{hill}V1024H0Z" fill="url(#hill)"/>
    <path d="{hill}" fill="none" stroke="#ffe2a0" stroke-width="7" opacity=".85"/>
  </g>
  <path d="{tile(3, 230)}" fill="none" stroke="url(#rim)" stroke-width="6"/>
  <g filter="url(#soft)">
    {shapes()}
  </g>""", GRADIENTS + SHAPES + WAVES + clip)


def small():
    return svg(f'  <path d="{tile(0, 220)}" fill="url(#tide)"/>\n  <path d="{tile(0, 220)}" fill="url(#light)"/>\n'
               f'  <g>\n    {shapes(True)}\n  </g>', GRADIENTS + SHAPES)


def render(path, size):
    png = subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), path], check=True, stdout=subprocess.PIPE).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


def icon(size):
    return render("assets/logo/naka-small.svg" if size <= 40 else "assets/logo/nakaniwa.svg", size)


if __name__ == "__main__":
    os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    os.makedirs("assets/logo", exist_ok=True)
    for name, text in (("nakaniwa", emblem()), ("naka-small", small()),
                       ("naka-mark", svg(f"  <g>\n    {shapes()}\n  </g>", SHAPES, "200 164 624 624", ' width="96" height="96"')),
                       ("naka-symbolic", svg(f"  <g>\n    {shapes(True, 'currentColor')}\n  </g>", "", "132 112 760 760"))):
        with open(f"assets/logo/{name}.svg", "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
    for src, dst in (("naka-mark", "box/desktop/icons/naka-mark.svg"),
                     ("naka-mark", "box/desktop/base/assets/waybar/naka-mark.svg")):
        shutil.copyfile(f"assets/logo/{src}.svg", dst)
    render("assets/logo/nakaniwa.svg", S).save("assets/nakaniwa.png", optimize=True)
    render("assets/logo/nakaniwa.svg", 256).save("box/desktop/icons/nakaniwa.png", optimize=True)
    icon(256).save("assets/nakaniwa-icon.png", optimize=True)
    ico = [icon(s) for s in SIZES]
    ico[-1].save("assets/nakaniwa-icon.ico", sizes=[(s, s) for s in SIZES], append_images=ico[:-1])
    print("wrote assets/logo/*.svg, assets/nakaniwa.png, assets/nakaniwa-icon.png, assets/nakaniwa-icon.ico")
