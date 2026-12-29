#!/usr/bin/env python3
"""Nakaniwa — the logo (Jade & Tide identity, docs/BRAND.md), drawn as vectors, then rendered:

  assets/logo/nakaniwa.svg       the emblem: the name, 中庭, on the moon of the desktop's own scene
                                 (jade peaks in the mist, the tide, the gold thread)
  assets/logo/naka-medium.svg    the same at 48 and 64 px: no far peaks, no reflection
  assets/logo/naka-small.svg     40 px and less: 中 on the moon, over the jade hill
  assets/logo/naka-mark.svg      the moon with 中 cut out of it, for a dark background (bars, menus)
  assets/logo/naka-symbolic.svg  the same in one colour (currentColor)
  box/desktop/icons/nakaniwa.png, naka-mark.svg  the emblem (a picture: Qt does not draw the clip of
                                 the SVG) and the mark, for the desktop; the mark is also in the base
                                 look's bar
  assets/nakaniwa.png            the emblem, 1024 px (docs, the installer, Nakaniwa.exe's start screen)
  assets/nakaniwa-icon.png/.ico  the app icon, 256 px and 16 to 256

Needs rsvg-convert (package librsvg) and Pillow. Usage: python3 tools/make-icon.py"""
import io
import os
import shutil
import subprocess

from PIL import Image

S = 1024
SIZES = (16, 20, 24, 32, 40, 48, 64, 128, 256)
INK = "#0f1a45"

# 庭 as an outline, 1000 units high around 0,0: from Zen Kaku Gothic New Bold (SIL Open Font License 1.1,
# copyright The Zen Kaku Gothic New Project Authors). 中 is drawn below, to the same measures.
NIWA = (
        "M-265 500Q-271 486 -285 467Q-300 447 -315 429Q-331 411 -343 403Q-305 387 -271 366Q-237 346 -210 320Q-255 256 -28"
        "3 156L-180 121Q-171 153 -161 180Q-151 208 -136 231Q-121 202 -110 170Q-99 137 -95 101H-223L-240 76Q-228 51 -214 1"
        "2Q-199 -27 -185 -66Q-171 -105 -164 -129H-267V-232H-41L-15 -204Q-26 -170 -40 -131Q-54 -91 -67 -57Q-81 -22 -89 -2H"
        "-8V-39H188V-125Q145 -120 106 -117Q66 -114 33 -113Q33 -128 29 -148Q25 -169 20 -189Q15 -209 9 -217Q59 -217 115 -22"
        "1Q171 -225 229 -233Q286 -242 337 -253Q387 -265 423 -280L491 -188Q458 -175 411 -164Q364 -153 313 -143V-39H505V70H"
        "313V200H473V305H33V200H188V70H36Q27 140 5 203Q-16 266 -51 319Q-9 346 49 358Q108 370 185 370Q278 370 338 368Q398 "
        "366 441 363Q484 359 522 353Q518 365 512 389Q505 412 502 437Q498 462 497 479Q455 479 400 479Q344 479 288 480Q231 "
        "480 185 480Q-16 480 -124 407Q-186 463 -265 500ZM-413 497Q-435 484 -468 468Q-501 452 -522 446Q-466 362 -440 235Q-"
        "415 109 -415 -63V-401H-25V-500H118V-401H502V-294H-294V-70Q-294 101 -318 244Q-342 387 -413 497Z")

GRADIENTS = """\
    <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#0b1440"/><stop offset=".34" stop-color="#1d4296"/>
      <stop offset=".6" stop-color="#3b8fb5"/><stop offset=".76" stop-color="#8ed6c8"/>
    </linearGradient>
    <radialGradient id="halo" gradientUnits="userSpaceOnUse" cx="512" cy="430" r="580">
      <stop offset=".6" stop-color="#a5d8ff" stop-opacity=".6"/><stop offset="1" stop-color="#5a9fe8" stop-opacity="0"/>
    </radialGradient>
    <linearGradient id="hill" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#135a6b"/><stop offset=".55" stop-color="#36a08d"/><stop offset="1" stop-color="#97dcb7"/>
    </linearGradient>
    <linearGradient id="gold" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#d7a94f"/><stop offset=".5" stop-color="#ffeab4"/><stop offset="1" stop-color="#d7a94f"/>
    </linearGradient>
"""
MOON = """\
    <radialGradient id="moon" cx=".38" cy=".3" r=".85">
      <stop offset="0" stop-color="#fffef8"/><stop offset=".55" stop-color="#fbf3da"/><stop offset="1" stop-color="#ecd7a2"/>
    </radialGradient>
"""
SCENE = """\
    <linearGradient id="far" gradientUnits="userSpaceOnUse" x1="0" y1="500" x2="0" y2="800">
      <stop offset="0" stop-color="#3d86a6"/><stop offset="1" stop-color="#93d8cc"/>
    </linearGradient>
    <linearGradient id="near" gradientUnits="userSpaceOnUse" x1="0" y1="360" x2="0" y2="800">
      <stop offset="0" stop-color="#0c3347"/><stop offset=".6" stop-color="#1c6a70"/><stop offset="1" stop-color="#5fb8a8"/>
    </linearGradient>
    <linearGradient id="mist" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#a8f0e4" stop-opacity="0"/><stop offset=".5" stop-color="#b9f2e2" stop-opacity=".38"/>
      <stop offset="1" stop-color="#a8f0e4" stop-opacity="0"/>
    </linearGradient>
    <linearGradient id="water" gradientUnits="userSpaceOnUse" x1="0" y1="780" x2="0" y2="960">
      <stop offset="0" stop-color="#7fd0c8"/><stop offset=".5" stop-color="#2d86b0"/><stop offset="1" stop-color="#1a4a96"/>
    </linearGradient>
    <linearGradient id="wave" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#1b3f98"/><stop offset=".55" stop-color="#2467b4"/><stop offset="1" stop-color="#43a6cc"/>
    </linearGradient>
    <linearGradient id="rim" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#fff" stop-opacity=".45"/><stop offset=".4" stop-color="#fff" stop-opacity=".07"/>
      <stop offset="1" stop-color="#fff" stop-opacity=".16"/>
    </linearGradient>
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


def naka(cx, cy, h, bold=0):
    """中 as one path, `h` high around cx,cy; `bold` thickens it for the small sizes. Its two holes are
    the subpaths that follow the outline (fill-rule evenodd)."""
    k = h / 1000
    v, t, w = 66 * k + bold, 118 * k + 2 * bold, 464 * k + bold    # half the upright, the bars, half the box
    top, low, half = cy - 292 * k - bold, cy + 146 * k + bold, h / 2 + bold
    p = [(cx - v, cy - half), (cx + v, cy - half), (cx + v, top), (cx + w, top), (cx + w, low), (cx + v, low),
         (cx + v, cy + half), (cx - v, cy + half), (cx - v, low), (cx - w, low), (cx - w, top), (cx - v, top)]
    out = "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in p) + "Z"
    side = 134 * k + 2 * bold                                       # the box's sides, a little thicker
    for x0, x1 in ((cx - w + side, cx - v), (cx + v, cx + w - side)):
        out += f"M{x0:.1f} {top + t:.1f}H{x1:.1f}V{low - t:.1f}H{x0:.1f}Z"
    return out


def name(y1, y2, h):
    """中 over 庭, on the moon."""
    return (f'<path d="{naka(512, y1, h)}" fill="{INK}" fill-rule="evenodd"/>\n'
            f'    <path transform="translate(512 {y2}) scale({h / 1000:.3f})" d="{NIWA}" fill="{INK}"/>')


def peak(x, y, w, fill, lean=.12, base=800):
    """A karst peak: steep sides and a round top that leans a little."""
    h, t = base - y, x + w * lean
    return (f'<path d="M{x - w * 1.05:.0f} {base}C{x - w * .92:.0f} {base - h * .42:.0f} {t - w * .72:.0f} {y + h * .04:.0f} {t:.0f} {y}'
            f'C{t + w * .5:.0f} {y + h * .02:.0f} {x + w * .78:.0f} {base - h * .6:.0f} {x + w * .86:.0f} {base - h * .38:.0f}'
            f'C{x + w * .9:.0f} {base - h * .2:.0f} {x + w} {base - h * .1:.0f} {x + w * 1.1:.0f} {base}Z" fill="url(#{fill})"/>')


def svg(body, defs="", box=f"0 0 {S} {S}", size=""):
    head = f'<svg xmlns="http://www.w3.org/2000/svg"{size} viewBox="{box}">\n  <title>Nakaniwa</title>\n'
    return head + (f"  <defs>\n{defs}  </defs>\n" if defs else "") + body + "\n</svg>\n"


def hill(line, width):
    return (f'<path d="{line}V1024H0Z" fill="url(#hill)"/>\n'
            f'    <path d="{line}" fill="none" stroke="url(#gold)" stroke-width="{width}"/>')


def emblem(medium=False):
    """The full scene; `medium` (48 and 64 px) keeps what can still be seen."""
    clip = f'    <clipPath id="tile"><path d="{tile()}"/></clipPath>\n'
    if medium:
        moon, words = 404, name(246, 588, 294)
        peaks = [peak(150, 610, 62, "near"), peak(62, 520, 70, "near", -.05), peak(874, 590, 62, "near", .05), peak(958, 470, 74, "near", -.12)]
        glint = ""
    else:
        moon, words = 372, name(252, 578, 262)
        peaks = [peak(250, 660, 56, "far"), peak(775, 640, 60, "far", -.1), peak(330, 716, 44, "far"), peak(700, 712, 44, "far"),
                 peak(150, 600, 58, "near"), peak(66, 520, 66, "near", -.05), peak(866, 560, 60, "near", .05), peak(954, 452, 72, "near", -.12)]
        glint = "".join(f'\n    <rect x="{x}" y="{y}" width="{w}" height="7" rx="3.5" fill="#fff3cf" opacity="{o}"/>'
                        for x, y, w, o in ((387, 806, 250, .85), (403, 822, 190, .7), (459, 838, 130, .55)))
    scenery = "\n    ".join(peaks)
    return svg(f"""\
  <g clip-path="url(#tile)">
    <rect width="{S}" height="{S}" fill="url(#sky)"/>
    <rect width="{S}" height="{S}" fill="url(#halo)"/>
    <circle cx="512" cy="430" r="{moon}" fill="url(#moon)"/>
    {scenery}
    <rect y="640" width="{S}" height="190" fill="url(#mist)"/>
    <rect y="792" width="{S}" height="232" fill="url(#water)"/>{glint}
    {words}
    <path d="M0 868C190 800 350 812 536 872S862 934 1024 860V1024H0Z" fill="url(#wave)"/>
    {hill("M0 958C200 990 370 968 552 920S850 868 1024 914", 14 if medium else 9)}
  </g>
  <path d="{tile(3, 230)}" fill="none" stroke="url(#rim)" stroke-width="6"/>""", GRADIENTS + MOON + SCENE + clip)


def small():
    clip = f'    <clipPath id="tile"><path d="{tile(0, 220)}"/></clipPath>\n'
    return svg(f"""\
  <g clip-path="url(#tile)">
    <rect width="{S}" height="{S}" fill="url(#sky)"/>
    <circle cx="512" cy="482" r="434" fill="url(#moon)"/>
    <path d="{naka(512, 466, 590, 9)}" fill="{INK}" fill-rule="evenodd"/>
    {hill("M0 880C190 820 370 830 552 884S860 930 1024 860", 16)}
  </g>""", GRADIENTS + MOON + clip)


def mark(colour=None):
    """The moon, 中 cut out of it: one path, without clip or mask (Qt and rofi draw it too)."""
    moon = "M512 32A480 480 0 1 1 512 992A480 480 0 1 1 512 32Z"
    return svg(f'  <path d="{moon}{naka(512, 512, 640, 14)}" fill="{colour or "url(#moon)"}" fill-rule="evenodd"/>',
               "" if colour else MOON, size="" if colour else ' width="96" height="96"')


def render(path, size):
    png = subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), path], check=True, stdout=subprocess.PIPE).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


def icon(size):
    return render(f'assets/logo/{"naka-small" if size <= 40 else "naka-medium" if size <= 64 else "nakaniwa"}.svg', size)


if __name__ == "__main__":
    os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    os.makedirs("assets/logo", exist_ok=True)
    for file, text in (("nakaniwa", emblem()), ("naka-medium", emblem(True)), ("naka-small", small()),
                       ("naka-mark", mark()), ("naka-symbolic", mark("currentColor"))):
        with open(f"assets/logo/{file}.svg", "w", encoding="utf-8", newline="\n") as f:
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
