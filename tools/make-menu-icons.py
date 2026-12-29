#!/usr/bin/env python3
"""Nakaniwa — draws the icons of the Nakaniwa menu (box/desktop/icons/*.svg), one family: a 24-px grid, a
round 1.7-px line, a tile whose color says what the entry is about; and the icon of the Settings
app (naka-settings.svg, the same tile as Make a rice's). Original drawings (MIT, like the rest of
Nakaniwa). Usage: python3 tools/make-menu-icons.py"""
import os
import subprocess

TILES = {  # family: tile top, tile bottom, line
    "app": ("#3a7ddb", "#1d459f", "#eaf6ff"),        # programs: the tide
    "window": ("#3f9f94", "#1b6068", "#e6fbee"),     # windows: jade
    "tool": ("#7a74cf", "#443f95", "#f0eeff"),       # tools: periwinkle
    "look": ("#1d2a63", "#121a42", "#f2dca0"),       # the look: a gold line on navy
    "system": ("#56678f", "#2f3b63", "#eef3f8"),     # settings: mist
    "power": ("#b4506e", "#6d2a4b", "#ffe6ea"),
}
ICONS = {  # name: family, drawing (stroke; class f: filled)
    "apps": ("app", '<rect x="4" y="4" width="6.5" height="6.5" rx="1.8"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1.8"/>'
                    '<rect x="4" y="13.5" width="6.5" height="6.5" rx="1.8"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1.8" class="f"/>'),
    "terminal": ("app", '<rect x="3" y="4.5" width="18" height="15" rx="3"/><path d="M7 9.5l3 2.7-3 2.7M12.5 15.2h4.2"/>'),
    "files": ("app", '<path d="M3 17.2V7a2 2 0 0 1 2-2h4.1a2 2 0 0 1 1.5.7L12 7.4h7a2 2 0 0 1 2 2v7.8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM3 11h18"/>'),
    "web": ("app", '<circle cx="12" cy="12" r="8.7"/><path d="M3.3 12h17.4M12 3.3c2.4 2.4 3.6 5.3 3.6 8.7s-1.2 6.3-3.6 8.7c-2.4-2.4-3.6-5.3-3.6-8.7s1.2-6.3 3.6-8.7z"/>'),
    "editor": ("app", '<path d="M19.5 12v6a2.3 2.3 0 0 1-2.3 2.3H6.8A2.3 2.3 0 0 1 4.5 18V6.5A2.3 2.3 0 0 1 6.8 4.2H11"/>'
                      '<path d="M18.3 3.3a1.7 1.7 0 0 1 2.4 2.4L13.3 13.1l-3.1.7.7-3.1zM8 16.7h6.5"/>'),
    "arrange": ("window", '<rect x="3.5" y="4" width="8" height="16" rx="2" class="f"/><rect x="14.5" y="4" width="6" height="7" rx="2"/><rect x="14.5" y="14" width="6" height="6" rx="2"/>'),
    "hidden": ("window", '<path d="M3.5 14.5V7a2.5 2.5 0 0 1 2.5-2.5h12A2.5 2.5 0 0 1 20.5 7v7.5" stroke-dasharray="2.6 2.9"/><path d="M12 8.5v8M8.7 13.4L12 16.7l3.3-3.3M5 20h14"/>'),
    "desktop": ("window", '<rect x="3" y="4" width="18" height="12.5" rx="2.5"/><path d="M12 16.5V20M8 20h8"/><path d="M6.5 13h11" opacity=".75"/>'),
    "close-all": ("window", '<path d="M7.5 7V6A2.5 2.5 0 0 1 10 3.5h8A2.5 2.5 0 0 1 20.5 6v8a2.5 2.5 0 0 1-2.5 2.5h-1"/><rect x="3.5" y="7.5" width="13" height="13" rx="2.5"/><path d="M7.8 11.8l4.4 4.4M12.2 11.8l-4.4 4.4"/>'),
    "mode": ("window", '<rect x="3.5" y="3.5" width="11" height="9.5" rx="2.2"/><path d="M17.5 8h.7A2.3 2.3 0 0 1 20.5 10.3v7.9a2.3 2.3 0 0 1-2.3 2.3h-7.4a2.3 2.3 0 0 1-2.3-2.3V16.5"/>'),
    "clipboard": ("tool", '<path d="M8.5 5H7a2.3 2.3 0 0 0-2.3 2.3v10.9A2.3 2.3 0 0 0 7 20.5h10a2.3 2.3 0 0 0 2.3-2.3V7.3A2.3 2.3 0 0 0 17 5h-1.5"/><rect x="8.5" y="3.3" width="7" height="3.7" rx="1.5"/><path d="M8.5 11.5h7M8.5 15.5h4.5"/>'),
    "screenshot": ("tool", '<path d="M3.5 8V6A2.5 2.5 0 0 1 6 3.5h2M16 3.5h2A2.5 2.5 0 0 1 20.5 6v2M20.5 16v2a2.5 2.5 0 0 1-2.5 2.5h-2M8 20.5H6A2.5 2.5 0 0 1 3.5 18v-2"/><circle cx="12" cy="12" r="3.6"/>'),
    "pick": ("tool", '<path d="M14.2 6.2l3.6 3.6M12.7 7.7l3.6 3.6-7.6 7.6H5.1v-3.6z"/><path d="M14.2 6.2l1.5-1.5a2.55 2.55 0 0 1 3.6 3.6l-1.5 1.5"/>'),
    "keys": ("tool", '<rect x="2.7" y="6" width="18.6" height="12" rx="2.5"/><path d="M6.5 10h.01M10.2 10h.01M13.8 10h.01M17.5 10h.01" stroke-width="2.2"/><path d="M8 14.2h8"/>'),
    "fullscreen": ("tool", '<path d="M14 4h6v6M20 4l-6.5 6.5M10 20H4v-6M4 20l6.5-6.5"/>'),
    "look": ("look", '<path d="M12 3.3a8.7 8.7 0 0 0 0 17.4c1.5 0 2.2-1 2.2-2 0-1.5-1.2-1.7-1.2-2.9 0-.9.7-1.6 1.7-1.6h2A4 4 0 0 0 20.7 10.3C20.2 6.3 16.5 3.3 12 3.3z"/>'
                     '<path d="M7.6 12.4h.01M9.3 8.4h.01M13.4 7.2h.01M16.9 9.7h.01" stroke-width="2.3"/>'),
    "theme": ("look", '<rect x="3.5" y="4" width="17" height="16" rx="2.8"/><path d="M3.5 8.5h17"/><path d="M6.8 6.3h.01M9 6.3h.01" stroke-width="1.9"/><path d="M12 8.5V20" opacity=".7"/><path d="M14.7 12h3M14.7 15.5h3M6.5 12h2.7"/>'),
    "make": ("look", '<path d="M3.5 12h17c0 3.7-1.9 6-4.5 7.1V20.5H8v-1.4C5.4 18 3.5 15.7 3.5 12z"/><path d="M6.3 11.8c.3-1.9 1.5-2.9 2.9-2.9.7-1.2 1.7-1.7 2.8-1.7s2.1.5 2.8 1.7c1.4 0 2.6 1 2.9 2.9"/><path d="M18.6 2.7l.6 1.7 1.7.6-1.7.6-.6 1.7-.6-1.7-1.7-.6 1.7-.6z" class="f" stroke-width=".8"/>'),
    "settings": ("system", '<path d="M4 7h7.5M17 7h3M4 17h3M12.5 17H20"/><circle cx="14.2" cy="7" r="2.7"/><circle cx="9.8" cy="17" r="2.7"/>'),
    "power": ("power", '<path d="M12 3.5v8M7.2 6.4a7.7 7.7 0 1 0 9.6 0"/>'),
    "restart": ("system", '<path d="M19.8 12a7.8 7.8 0 1 1-2.4-5.6L20 8.8M20 4.3v4.5h-4.5"/>'),
    "close": ("window", '<rect x="3.5" y="4.5" width="17" height="15" rx="2.8"/><path d="M9.3 9.3l5.4 5.4M14.7 9.3l-5.4 5.4"/>'),
}
SVG = """<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
  <defs><linearGradient id="t" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient></defs>
  <rect x="2" y="2" width="60" height="60" rx="17" fill="url(#t)"/>
  <rect x="2.75" y="2.75" width="58.5" height="58.5" rx="16.25" fill="none" stroke="{edge}" stroke-opacity="{o}" stroke-width="1.5"/>
  <g transform="translate(14.6 14.6) scale(1.45)" fill="none" stroke="{c}" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">{d}</g>
</svg>
"""
SETTINGS = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" width="128" height="128">
  <defs><linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1e2a5e"/><stop offset="1" stop-color="#0b1230"/></linearGradient></defs>
  <rect x="4" y="4" width="120" height="120" rx="28" fill="url(#bg)"/>
  <rect x="4.75" y="4.75" width="118.5" height="118.5" rx="27.25" fill="none" stroke="#d7b46a" stroke-opacity="0.45" stroke-width="1.5"/>
  <g fill="none" stroke-width="8" stroke-linecap="round">
    <g stroke="#3a4a86"><path d="M30 40H98M30 64H98M30 88H98"/></g>
    <path d="M30 40H74" stroke="#4cc6ee"/><path d="M30 64H50" stroke="#d7b46a"/><path d="M30 88H82" stroke="#5dbba6"/>
  </g>
  <g fill="#eef3f8"><circle cx="76" cy="40" r="10"/><circle cx="50" cy="64" r="10"/><circle cx="84" cy="88" r="10"/></g>
</svg>
"""

if __name__ == "__main__":
    out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "box", "desktop", "icons")
    os.makedirs(out, exist_ok=True)
    for name, (family, d) in ICONS.items():
        a, b, c = TILES[family]
        d = d.replace('class="f"', 'fill="%s" fill-opacity=".9"' % c)
        gold = family == "look"
        with open(os.path.join(out, name + ".svg"), "w", encoding="utf-8", newline="\n") as f:
            f.write(SVG.format(a=a, b=b, c=c, d=d, edge="#d7b46a" if gold else "#ffffff", o=".75" if gold else ".16"))
    with open(os.path.join(out, "naka-settings.svg"), "w", encoding="utf-8", newline="\n") as f:
        f.write(SETTINGS)
    # Nakaniwa Setup's last page: Windows Forms draws no SVG
    png = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(out))), "assets", "setup")
    os.makedirs(png, exist_ok=True)
    for name in ("make", "desktop", "restart"):
        subprocess.run(["rsvg-convert", "-w", "132", os.path.join(out, name + ".svg"), "-o", os.path.join(png, name + ".png")], check=True)
    print("wrote", len(ICONS) + 1, "icons in", out)
