#!/usr/bin/env python3
"""LARP — ricekit: reads, checks, installs and presents rices (format v2, LARP Lite and LARP Full).

Used by the `rice` command and by the CI. Standard library only (Python 3.11+).

  ricekit.py check   <rice dir>... [--draft] validate (exit 1 on errors; --draft: no preview yet is fine)
  ricekit.py info    <rice dir>             human-readable summary
  ricekit.py env     <rice dir>             shell variables for `rice apply` (sourced by bash)
  ricekit.py write   <rice dir> <state dir> <xfconf dir>   files built from rice.toml (LARP Lite)
  ricekit.py full-write <rice dir> <out dir>               files built from rice.toml (LARP Full:
                                                           Hyprland Lua, kitty, apps, window colors)
  ricekit.py fetch   <rice dir> <dest dir>  remote assets ([[download]]), checked by sha256
  ricekit.py install <source> <rices dir> [--yes]          install a shared rice
  ricekit.py export  <rice dir> <folder>    copy a rice to a folder of its own (e.g. a GitHub repo clone)
  ricekit.py shot    <rice dir>             screenshot of the desktop -> preview.jpg
  ricekit.py bundle  <rice dir>             context to paste in an AI chat (rice ask)
  ricekit.py take    <rice dir> <backup dir> [file|--undo]   write the files of an AI answer (rice take)
  ricekit.py gallery [--check]              README gallery from rices/*/rice.toml

A rice is a folder:
  rice.toml     required — description and settings (see docs/RICES.md)
  preview.jpg   required — what it looks like (or preview.png / preview.webp)
  assets/       optional — wallpapers, configs… (small files only)
  apply.sh      optional — extra steps in bash, run after the settings of rice.toml
  README.md     optional
"""
import hashlib, json, os, re, shlex, shutil, subprocess, sys, tarfile, tempfile, urllib.request, zipfile

try:
    import tomllib
except ModuleNotFoundError:  # Python < 3.11
    sys.exit("ricekit needs Python 3.11 or newer (Ubuntu 24.04 has it).")

SCHEMA = 2
ID_RE = re.compile(r"^[a-z0-9][a-z0-9-]{1,30}$")
HEX_RE = re.compile(r"^#[0-9a-fA-F]{6}$")
SHA_RE = re.compile(r"^[0-9a-f]{64}$")
SEMVER_RE = re.compile(r"^\d+\.\d+(\.\d+)?$")
PREVIEWS = ("preview.jpg", "preview.png", "preview.webp")

# Limits: keep the repository light (big files belong in [[download]])
MAX_RICE_BYTES = 15 * 1024 * 1024
MAX_FILE_BYTES = 4 * 1024 * 1024
MAX_PREVIEW_BYTES = 1536 * 1024
ALLOWED_EXT = {".jpg", ".jpeg", ".png", ".webp", ".svg", ".gif", ".toml", ".md", ".txt", ".sh", ".py",
               ".css", ".conf", ".ini", ".json", ".jsonc", ".yml", ".yaml", ".xml", ".rc", ".theme", ".rasi", ".yuck",
               ".scss", ".lua", ".desktop", ".ttf", ".otf", ".glsl", ".frag", ".qml", ".kdl", ""}
KNOWN_TOP = {"schema", "id", "name", "version", "author", "description", "license", "tags", "homepage",
             "engine", "look", "wallpaper", "window", "terminal", "packages", "download", "credits", "requires",
             "eww", "hyprland"}
ENGINES = ("lite", "full")
LITE_ONLY_LOOK = {"title_font", "workspaces", "buttons"}
COLOR_RE = re.compile(r"^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$")
# [hyprland] (LARP Full): key -> (kind, bounds or choices)
HYPR_KEYS = {
    "gaps_in": ("int", (0, 100)), "gaps_out": ("int", (0, 200)), "border_size": ("int", (0, 20)),
    "rounding": ("int", (0, 60)), "border_angle": ("int", (0, 360)),
    "blur_size": ("int", (1, 30)), "blur_passes": ("int", (1, 6)),
    "active_opacity": ("float", (0.3, 1)), "inactive_opacity": ("float", (0.3, 1)),
    "blur": ("bool", None), "shadow": ("bool", None),
    "active_border": ("colors", None), "inactive_border": ("color", None), "shadow_color": ("color", None),
    "animations": ("choice", ("default", "fast", "none")), "layout": ("choice", ("dwindle", "master")),
    "terminal": ("command", None), "launcher": ("command", None),
}
# Components of LARP Full whose configuration is a folder of the rice: at least one of these files
FULL_CONF = {"waybar": ("config.jsonc", "config"), "quickshell": ("shell.qml",)}
KNOWN_LOOK = {"gtk_theme", "icon_theme", "cursor_theme", "font", "mono_font", "title_font", "workspaces", "buttons"}
KNOWN_TERM = {"font", "foreground", "background", "cursor", "palette", "opacity"}
KNOWN_WIN = {"bar", "text", "accent"}
LICENSES = {"MIT", "Apache-2.0", "GPL-2.0", "GPL-3.0", "GPL-3.0-or-later", "LGPL-3.0", "BSD-2-Clause",
            "BSD-3-Clause", "MPL-2.0", "CC0-1.0", "CC-BY-4.0", "OFL-1.1", "CC-BY-SA-4.0", "Unlicense", "ISC"}


def die(msg, code=1):
    print(msg, file=sys.stderr)
    sys.exit(code)


def load(rdir):
    path = os.path.join(rdir, "rice.toml")
    with open(path, "rb") as f:
        data = tomllib.load(f)
    data.setdefault("id", os.path.basename(os.path.abspath(rdir)))
    return data


def engine_of(d):
    return d.get("engine", "lite")


def here_engine():
    """Engine of this system: LARP Full's setup writes ~/.config/wsl-desktop/engine."""
    try:
        e = open(os.path.expanduser("~/.config/wsl-desktop/engine")).read().strip()
        return e if e in ENGINES else "lite"
    except OSError:
        return "lite"


# This file lives in extensions/ricing/; the LARP root (repository or installed copy) is two up.
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))


def components_dir(engine):
    # LARP's components sit next to this file; LARP Lite's (legacy/) are not installed any more.
    return os.path.join(HERE, "components") if engine == "full" else os.path.join(HERE, "lite-components")


def preview_of(rdir):
    for p in PREVIEWS:
        if os.path.isfile(os.path.join(rdir, p)):
            return p
    return None


def image_size(path):
    """(width, height) of a PNG/JPEG/WebP without external libraries, or None."""
    with open(path, "rb") as f:
        head = f.read(32)
        if head[:8] == b"\x89PNG\r\n\x1a\n":
            return int.from_bytes(head[16:20], "big"), int.from_bytes(head[20:24], "big")
        if head[:4] == b"RIFF" and head[8:12] == b"WEBP":
            f.seek(12); chunk = f.read(30)
            if chunk[:4] == b"VP8X":
                return 1 + int.from_bytes(chunk[12:15], "little"), 1 + int.from_bytes(chunk[15:18], "little")
            if chunk[:4] == b"VP8 ":
                return int.from_bytes(chunk[14:16], "little") & 0x3FFF, int.from_bytes(chunk[16:18], "little") & 0x3FFF
            return None
        if head[:2] == b"\xff\xd8":
            f.seek(2)
            while True:
                m = f.read(2)
                if len(m) < 2 or m[0] != 0xFF:
                    return None
                if m[1] in (0xC0, 0xC1, 0xC2):
                    f.read(3); h = int.from_bytes(f.read(2), "big"); w = int.from_bytes(f.read(2), "big")
                    return w, h
                ln = int.from_bytes(f.read(2), "big"); f.seek(ln - 2, 1)
    return None


# ---------------------------------------------------------------------------------------------
# check
# ---------------------------------------------------------------------------------------------
# eww 0.6 is GTK3: CSS properties GTK3 does not know make it ignore the WHOLE eww.scss.
GTK3_BAD_CSS = {
    "line-height": "remove it (GTK3 has no line-height; use margin/padding)",
    "display": "remove it (layout is done in eww.yuck with box :orientation)",
    "gap": "use :spacing on the (box) in eww.yuck",
    "row-gap": "use :spacing on the (box) in eww.yuck", "column-gap": "use :spacing on the (box) in eww.yuck",
    "width": "use min-width, or :width on the widget in eww.yuck",
    "height": "use min-height, or :height on the widget in eww.yuck",
    "max-width": "remove it (use :limit-width on the label)", "max-height": "remove it",
    "position": "remove it (place windows with :geometry in eww.yuck)",
    "top": "remove it (use :geometry / margin)", "left": "remove it (use :geometry / margin)",
    "right": "remove it (use :geometry / margin)", "bottom": "remove it (use :geometry / margin)",
    "z-index": "remove it", "overflow": "remove it", "flex": "use :hexpand / :halign in eww.yuck",
    "flex-direction": "use (box :orientation \"v\")", "justify-content": "use :halign / :space-evenly",
    "align-items": "use :valign / :halign", "grid-template-columns": "nest (box) widgets instead",
    "transform": "remove it (GTK3 cannot transform widgets)", "filter": "remove it",
    "backdrop-filter": "remove it (blur comes from picom, not CSS)", "text-transform": "write the text in capitals",
    "cursor": "remove it", "visibility": "use :visible in eww.yuck", "content": "remove it",
    "white-space": "use :wrap on the label", "text-overflow": "use :limit-width / :truncate on the label",
    "word-wrap": "use :wrap on the label", "object-fit": "remove it", "aspect-ratio": "remove it",
    "user-select": "remove it", "pointer-events": "remove it", "vertical-align": "use :valign in eww.yuck",
    "text-align": "use :xalign on the label (0 left, 0.5 center, 1 right)",
}


def _strip(src, line_comment):
    src = re.sub(r"/\*.*?\*/", lambda m: re.sub(r"[^\n]", " ", m.group()), src, flags=re.S)
    out = []
    for ln in src.split("\n"):
        q = None
        for i, ch in enumerate(ln):
            if q:
                q = None if ch == q and ln[i - 1] != "\\" else q
            elif ch in "\"'":
                q = ch
            elif ln.startswith(line_comment, i) and not (line_comment == "//" and ln[i - 1:i] == ":"):
                ln = ln[:i]; break
        out.append(ln)
    return "\n".join(out)


def scss_rules(src):
    """[(line, selector chain, property, value)] from SCSS, comments removed. Naive but enough for lint."""
    src = _strip(src, "//")
    stack, buf, out, line, start = [], "", [], 1, 1
    for ch in src:
        if ch == "{":
            stack.append(buf.strip()); buf = ""
        elif ch == "}":
            if buf.strip():
                _decl(buf, stack, out, start)
            buf = ""
            if stack:
                stack.pop()
        elif ch == ";":
            _decl(buf, stack, out, start); buf = ""
        else:
            if not buf.strip():
                start = line
            buf += ch
        if ch == "\n":
            line += 1
    return out


def _decl(buf, stack, out, line):
    m = re.match(r"\s*([a-zA-Z-]+)\s*:\s*(.+?)\s*$", buf, re.S)
    if m and stack:
        out.append((line, " ".join(stack), m.group(1).lower(), m.group(2)))


def yuck_forms(src):
    """Balance check + [(head, text)] for every (form ...) in eww.yuck; None if unbalanced."""
    src = _strip(src, ";")
    forms, opens, q = [], [], None
    for i, ch in enumerate(src):
        if q:
            if ch == q and src[i - 1] != "\\":
                q = None
            continue
        if ch in "\"'`":
            q = ch
        elif ch == "(":
            opens.append(i)
        elif ch == ")":
            if not opens:
                return None, src.count("\n", 0, i) + 1
            j = opens.pop(); text = src[j:i + 1]
            forms.append((re.match(r"\(\s*([\w-]*)", text).group(1), text))
    if opens:
        return None, src.count("\n", 0, opens[-1]) + 1
    return forms, 0


def check_eww(rdir, d, E, W):
    edir = os.path.join(rdir, "assets", "eww")
    yp, sp = os.path.join(edir, "eww.yuck"), os.path.join(edir, "eww.scss")
    if not os.path.isfile(yp):
        return
    ysrc = open(yp, encoding="utf-8", errors="replace").read()
    forms, bad = yuck_forms(ysrc)
    if forms is None:
        E(f"assets/eww/eww.yuck: unbalanced parentheses near line {bad} (eww will not load anything)")
        return
    allsrc = ysrc
    for inc in re.findall(r'\(\s*include\s+"([^"]+)"', _strip(ysrc, ";")):
        ip = os.path.normpath(os.path.join(edir, inc))
        if not os.path.isfile(ip):
            E(f"eww.yuck includes {inc}, which does not exist" + (" — run: rice kit " + d.get("id", "")
              if "kit" in inc else ""))
            continue
        isrc = open(ip, encoding="utf-8", errors="replace").read()
        ifo, _ = yuck_forms(isrc)
        forms += ifo or []; allsrc += "\n" + isrc
    windows = {re.match(r"\(\s*defwindow\s+([\w-]+)", t).group(1) for h, t in forms
               if h == "defwindow" and re.match(r"\(\s*defwindow\s+([\w-]+)", t)}
    for w in d.get("eww", {}).get("open", []):
        if w not in windows:
            E(f"[eww] open: '{w}' is not a (defwindow {w} …) in eww.yuck (windows: {', '.join(sorted(windows)) or 'none'})")
    for ref in sorted(set(re.findall(r"\.config/eww/([\w.-]+(?:/[\w.-]+)+)", allsrc))):
        if not os.path.isfile(os.path.join(edir, ref)):
            E(f"eww.yuck uses ~/.config/eww/{ref}, but assets/eww/{ref} does not exist")
    if not os.path.isfile(sp):
        return
    ssrc = open(sp, encoding="utf-8", errors="replace").read()
    for imp in re.findall(r'@import\s+"([^"]+)"', _strip(ssrc, "//")):
        base, name = os.path.split(imp)
        cands = [os.path.join(edir, base, n + e) for n in (name, "_" + name) for e in ("", ".scss")]
        hit = next((c for c in cands if os.path.isfile(c)), None)
        if not hit:
            E(f"eww.scss imports \"{imp}\", which does not exist" + (" — run: rice kit " + d.get("id", "")
              if "kit" in imp else ""))
        else:
            ssrc += "\n" + open(hit, encoding="utf-8", errors="replace").read()
    rules = scss_rules(ssrc)
    spaced = set()
    for line, sel, prop, val in rules:
        if prop.startswith("$") or prop.startswith("-gtk"):
            continue
        if prop in GTK3_BAD_CSS:
            E(f"eww.scss line {line}: '{prop}' is not GTK3 CSS and disables the whole file — {GTK3_BAD_CSS[prop]}")
        elif prop.startswith("margin") and re.search(r"(^|\s)-\d", val):
            E(f"eww.scss line {line}: negative margin disables the whole file — use :geometry or smaller padding")
        elif re.search(r"#[0-9a-fA-F]{8}\b|#[0-9a-fA-F]{4}\b", val):
            E(f"eww.scss line {line}: '{val}' — GTK3 knows only #rrggbb; use rgba(r, g, b, alpha)")
        elif "`" in val:
            E(f"eww.scss line {line}: backticks in '{val}' (a chat app added them?) — remove them")
        elif "var(--" in val:
            E(f"eww.scss line {line}: CSS variables var(--…) are not GTK3 — use SCSS variables ($name: value;)")
        if prop == "letter-spacing":
            spaced |= set(re.findall(r"\.([\w-]+)", sel.split(",")[-1].split()[-1] if sel else ""))
    if spaced:
        for h, t in forms:
            if h != "label":
                continue
            m = re.search(r':class\s+"([^"]*)"', t)
            cls = set(m.group(1).split()) if m else set()
            hit = cls & spaced
            if hit and not re.search(r":show-truncated\s+false", t):
                ln = ysrc.count("\n", 0, max(ysrc.find(t[:40]), 0)) + 1
                W(f"eww.yuck line {ln}: label with class '{sorted(hit)[0]}' has letter-spacing — "
                  f"add :show-truncated false or eww cuts it with \"…\"")
    classes = {c for _, sel, _, _ in rules for c in re.findall(r"\.([\w-]+)", sel)}
    for w in sorted(windows & classes):
        W(f"eww window '{w}' also gets the CSS class .{w}: the .{w} style of eww.scss applies to the whole "
          f"window too (double frame). Rename the class, e.g. .{w}-box")


def check_hyprland(rdir, d, E, W):
    """[hyprland] settings and assets/hypr/rice.lua (LARP Full)."""
    h = d.get("hyprland", {})
    if not isinstance(h, dict):
        E("[hyprland]: a table of settings"); h = {}
    for k, v in h.items():
        if k not in HYPR_KEYS:
            W(f"[hyprland] unknown key '{k}' (known: {', '.join(sorted(HYPR_KEYS))}; anything else: assets/hypr/rice.lua)")
            continue
        kind, arg = HYPR_KEYS[k]
        if kind == "int" and not (isinstance(v, int) and not isinstance(v, bool) and arg[0] <= v <= arg[1]):
            E(f"[hyprland] {k}: whole number from {arg[0]} to {arg[1]}")
        elif kind == "float" and not (isinstance(v, (int, float)) and not isinstance(v, bool) and arg[0] <= v <= arg[1]):
            E(f"[hyprland] {k}: number from {arg[0]} to {arg[1]}")
        elif kind == "bool" and not isinstance(v, bool):
            E(f"[hyprland] {k}: true or false")
        elif kind == "color" and not COLOR_RE.match(str(v)):
            E(f"[hyprland] {k}: color like \"#1e1e2e\" or \"#1e1e2ecc\" (with alpha)")
        elif kind == "colors":
            cols = v if isinstance(v, list) else [v]
            if not (1 <= len(cols) <= 4 and all(isinstance(c, str) and COLOR_RE.match(c) for c in cols)):
                E(f"[hyprland] {k}: a color or a list of 2 to 4 colors (gradient), like [\"#89b4fa\", \"#cba6f7\"]")
        elif kind == "choice" and v not in arg:
            E(f"[hyprland] {k}: one of {', '.join(arg)}")
        elif kind == "command" and not (isinstance(v, str) and v.strip() and "\n" not in v):
            E(f"[hyprland] {k}: the command to run, e.g. \"kitty\" or \"rofi -show drun\"")
    lua = os.path.join(rdir, "assets", "hypr", "rice.lua")
    if os.path.isfile(lua):
        src = open(lua, encoding="utf-8", errors="replace").read()
        luac = shutil.which("luac") or shutil.which("luac5.5") or shutil.which("luac5.4")
        if luac:
            r = subprocess.run([luac, "-p", lua], capture_output=True, text=True)
            if r.returncode:
                E("assets/hypr/rice.lua: " + r.stderr.strip().replace(lua, "rice.lua"))
        code = _strip(src, "--")
        if re.search(r"\bhl\.monitor\s*\(", code):
            E("assets/hypr/rice.lua: hl.monitor is LARP's (the screen follows the LARP Full window): remove it")
        if re.search(r"\bkb_layout\b", code):
            W("assets/hypr/rice.lua: the keyboard layout is the user's setting, not the rice's: remove kb_layout")
        if re.search(r"larp-(autofit|bridge|clipboard)", code):
            E("assets/hypr/rice.lua: LARP's helpers are started by LARP: do not start or stop them")
    for other in ("hyprland.lua", "hyprland.conf"):
        if os.path.isfile(os.path.join(rdir, "assets", "hypr", other)):
            W(f"assets/hypr/{other} is not loaded: LARP Full loads assets/hypr/rice.lua (its base keeps the "
              "window size, clipboard and shortcuts working)")


def check(rdir, quiet=False, draft=False):
    errs, warns = [], []
    E, W = errs.append, warns.append
    name = os.path.basename(os.path.abspath(rdir))
    if not os.path.isfile(os.path.join(rdir, "rice.toml")):
        if os.path.isfile(os.path.join(rdir, "apply.sh")):
            W("old format (apply.sh only): add a rice.toml to be listed in the gallery (see docs/RICES.md)")
        else:
            E("rice.toml missing")
        return report(name, errs, warns, quiet)
    try:
        d = load(rdir)
    except Exception as e:
        E(f"rice.toml is not valid TOML: {e}")
        return report(name, errs, warns, quiet)

    for k in d:
        if k not in KNOWN_TOP:
            W(f"unknown key '{k}' (typo?)")
    if d.get("schema") != SCHEMA:
        E(f"schema = {SCHEMA} is required (first line of rice.toml)")
    if not ID_RE.match(str(d.get("id", ""))):
        E("id / folder name: 2-31 characters, lowercase letters, digits and '-'")
    if d.get("id") != name and os.path.basename(os.path.dirname(os.path.abspath(rdir))) == "rices":
        E(f"id '{d.get('id')}' must match the folder name '{name}'")
    for k in ("name", "author", "description", "license", "version"):
        if not str(d.get(k, "")).strip():
            E(f"'{k}' is required")
    if len(str(d.get("description", ""))) > 120:
        W("description: keep it under 120 characters (one line in the gallery)")
    if d.get("version") and not SEMVER_RE.match(str(d["version"])):
        E("version: use 1.0 or 1.0.0")
    if d.get("license") and d["license"] not in LICENSES:
        W(f"license '{d['license']}' is not a common SPDX id ({', '.join(sorted(LICENSES))})")
    if "tags" in d and (not isinstance(d["tags"], list) or not all(isinstance(t, str) for t in d["tags"])):
        E("tags: list of strings")

    eng = engine_of(d)
    if eng not in ENGINES:
        E(f"engine: \"lite\" (LARP Lite, the default) or \"full\" (LARP Full), not '{eng}'")
        eng = "lite"
    look = d.get("look", {})
    for k in look:
        if k not in KNOWN_LOOK:
            W(f"[look] unknown key '{k}'")
        elif eng == "full" and k in LITE_ONLY_LOOK:
            W(f"[look] {k} is used by LARP Lite only (on LARP Full: [hyprland] and the bar's config)")
    if "workspaces" in look and not (isinstance(look["workspaces"], list) and 1 <= len(look["workspaces"]) <= 9):
        E("[look] workspaces: list of 1 to 9 names")
    if "buttons" in look and not re.match(r"^[OTHMCS|]*$", str(look["buttons"])):
        E("[look] buttons: letters O T H M C S and one '|' (e.g. \"CHM|\" or \"O|HMC\")")

    for sect, keys in (("window", KNOWN_WIN), ("terminal", KNOWN_TERM)):
        s = d.get(sect, {})
        for k, v in s.items():
            if k not in keys:
                W(f"[{sect}] unknown key '{k}'")
            elif k in ("bar", "text", "accent", "foreground", "background", "cursor") and not HEX_RE.match(str(v)):
                E(f"[{sect}] {k}: color like \"#1e1e2e\"")
    term = d.get("terminal", {})
    if "palette" in term and not (isinstance(term["palette"], list) and len(term["palette"]) == 16
                                  and all(HEX_RE.match(str(c)) for c in term["palette"])):
        E("[terminal] palette: exactly 16 colors like \"#1e1e2e\"")
    if "opacity" in term and not (isinstance(term["opacity"], (int, float)) and 0.3 <= term["opacity"] <= 1):
        E("[terminal] opacity: number between 0.3 and 1")

    wp = d.get("wallpaper", {})
    if wp:
        p = wp.get("path", "")
        if not p:
            E("[wallpaper] path is required")
        elif p.startswith("/") or ".." in p.split("/"):
            E("[wallpaper] path must stay inside the rice folder (e.g. \"assets/wallpapers\")")
        elif not (os.path.exists(os.path.join(rdir, p)) or any(dl.get("dest", "").startswith(p.rstrip("/"))
                                                               for dl in d.get("download", []))):
            E(f"[wallpaper] {p} not found (and no [[download]] provides it)")
        if "interval" in wp and not (isinstance(wp["interval"], int) and wp["interval"] >= 0):
            E("[wallpaper] interval: minutes (0 = no rotation)")

    comps_dir = components_dir(eng)
    comps = sorted(f[:-3] for f in os.listdir(comps_dir) if f.endswith(".sh")) if os.path.isdir(comps_dir) else []
    req = d.get("requires", [])
    if not isinstance(req, list) or any(r not in comps for r in req):
        E(f"requires: list of components among {', '.join(comps)} (see {os.path.relpath(comps_dir, ROOT)}/README.md)")
        req = [r for r in req if r in comps] if isinstance(req, list) else []
    if eng == "full":
        for c, names in FULL_CONF.items():
            if c in req and not any(os.path.isfile(os.path.join(rdir, "assets", c, n)) for n in names):
                E(f"requires {c}: its configuration goes in assets/{c}/ ({' or '.join(names)})")
        notif = [c for c in ("mako", "swaync", "dunst") if c in req]
        if len(notif) > 1:
            W(f"requires: {' and '.join(notif)} are all notification daemons: keep one")
        check_hyprland(rdir, d, E, W)
    elif "hyprland" in d:
        E("[hyprland] is for LARP Full rices: add engine = \"full\" (and use [packages] pacman)")
    ew = d.get("eww", {})
    if ew:
        if "eww" not in req:
            E("[eww] needs requires = [\"eww\"]")
        if not os.path.isfile(os.path.join(rdir, "assets", "eww", "eww.yuck")):
            E("[eww] needs assets/eww/eww.yuck (the eww configuration)")
        if not (isinstance(ew.get("open"), list) and ew["open"] and all(isinstance(x, str) for x in ew["open"])):
            E("[eww] open: list of eww window names to open, e.g. [\"bar\", \"dashboard\"]")
        else:
            check_eww(rdir, d, E, W)

    pk = d.get("packages", {})
    for k in pk:
        if k not in ("apt", "pacman"):
            W(f"[packages] unknown key '{k}' (apt for LARP Lite, pacman for LARP Full)")
    apt = pk.get("apt", [])
    if not isinstance(apt, list) or not all(isinstance(x, str) and re.match(r"^[a-z0-9][a-z0-9+.-]+$", x) for x in apt):
        E("[packages] apt: list of Ubuntu package names")
    elif apt and eng == "full":
        E("[packages] apt is for LARP Lite: LARP Full runs Arch Linux, use pacman = [...] (official Arch packages)")
    pac = pk.get("pacman", [])
    if not isinstance(pac, list) or not all(isinstance(x, str) and re.match(r"^[a-z0-9@_+][a-z0-9@._+-]*$", x) for x in pac):
        E("[packages] pacman: list of Arch package names")
    elif pac and eng == "lite":
        E("[packages] pacman is for LARP Full rices (engine = \"full\"); LARP Lite uses apt = [...]")

    for i, dl in enumerate(d.get("download", []), 1):
        tag = f"[[download]] #{i}"
        if not str(dl.get("url", "")).startswith("https://"):
            E(f"{tag}: url must be https://")
        if not SHA_RE.match(str(dl.get("sha256", ""))):
            E(f"{tag}: sha256 (64 lowercase hex) is required — get it with: sha256sum <file>")
        dest = str(dl.get("dest", ""))
        if not dest.startswith("assets/") or ".." in dest.split("/"):
            E(f"{tag}: dest must be inside assets/ (e.g. \"assets/wallpapers/\")")
        if not dl.get("license"):
            E(f"{tag}: license of the downloaded file is required")

    credits = d.get("credits", [])
    if not isinstance(credits, list):
        E("credits: use [[credits]] blocks (what, author, license, source)")
        credits = []
    for i, c in enumerate(credits, 1):
        for k in ("what", "license"):
            if not c.get(k):
                E(f"[[credits]] #{i}: '{k}' is required")

    # Files: preview, sizes, types
    pv = preview_of(rdir)
    if not pv and draft:
        W("no preview yet: normal while you work — at the end, rice shot " + name + " (required to share)")
    elif not pv:
        E("preview.jpg (or .png / .webp) is required — create it with: rice shot " + name)
    else:
        pp = os.path.join(rdir, pv)
        if os.path.getsize(pp) > MAX_PREVIEW_BYTES:
            E(f"{pv}: {os.path.getsize(pp) // 1024} KB, max {MAX_PREVIEW_BYTES // 1024} KB (rice shot makes a light one)")
        sz = image_size(pp)
        if not sz:
            E(f"{pv}: unreadable image")
        elif sz[0] < 960 or not (1.2 <= sz[0] / max(sz[1], 1) <= 2.4):
            E(f"{pv}: {sz[0]}x{sz[1]} — at least 960 px wide, landscape (screen-like)")
    total, has_images = 0, False
    for root, dirs, files in os.walk(rdir):
        dirs[:] = [x for x in dirs if x != ".git"]
        for f in files:
            fp = os.path.join(root, f); rel = os.path.relpath(fp, rdir)
            if os.path.islink(fp):
                E(f"{rel}: symbolic links are not allowed"); continue
            n = os.path.getsize(fp); total += n
            ext = os.path.splitext(f)[1].lower()
            if ext not in ALLOWED_EXT:
                E(f"{rel}: file type '{ext}' not allowed here (binaries and archives go in [[download]])")
            if n > MAX_FILE_BYTES:
                E(f"{rel}: {n // 1024} KB, max {MAX_FILE_BYTES // 1024} KB per file (use [[download]] for big files)")
            if rel.startswith("assets") and ext in (".jpg", ".jpeg", ".png", ".webp", ".svg", ".gif", ".ttf", ".otf"):
                has_images = True
    if total > MAX_RICE_BYTES:
        E(f"rice is {total // 1024 // 1024} MB, max {MAX_RICE_BYTES // 1024 // 1024} MB (use [[download]] for big files)")
    if has_images and not credits:
        E("assets contain images/fonts: add [[credits]] (what, author, license, source) for each")

    # Script
    sh = os.path.join(rdir, "apply.sh")
    if os.path.isfile(sh):
        r = subprocess.run(["bash", "-n", sh], capture_output=True, text=True)
        if r.returncode:
            E("apply.sh: syntax error: " + r.stderr.strip())
        src = open(sh, encoding="utf-8", errors="replace").read()
        if re.search(r"^\s*rice_(begin|end)\b", src, re.M):
            E("apply.sh (format v2) must not call rice_begin / rice_end: the rice command does it")
        if re.search(r"rm\s+-[a-zA-Z]*r[a-zA-Z]*f?\s+(/|~|\$HOME)(\s|$)", src):
            E("apply.sh: removes a whole system or home folder")
        if re.search(r"(curl|wget)[^|\n]*\|\s*(sudo\s+)?(ba)?sh", src):
            W("apply.sh: pipes a download into a shell (prefer [[download]] with sha256)")
        if shutil.which("shellcheck"):
            r = subprocess.run(["shellcheck", "-S", "error", "-x", sh], capture_output=True, text=True)
            if r.returncode:
                E("apply.sh: shellcheck errors:\n" + r.stdout.strip())
    return report(name, errs, warns, quiet)


def report(name, errs, warns, quiet):
    if not quiet or errs or warns:
        status = "FAIL" if errs else "ok"
        print(f"[{status}] {name}")
        for e in errs:
            print(f"   x {e}")
        for w in warns:
            print(f"   ! {w}")
    return not errs


# ---------------------------------------------------------------------------------------------
# apply helpers
# ---------------------------------------------------------------------------------------------
def env(rdir):
    d = load(rdir); look = d.get("look", {}); wp = d.get("wallpaper", {})
    out = {
        "R_ID": d["id"], "R_NAME": d.get("name", d["id"]),
        "R_GTK": look.get("gtk_theme", ""), "R_ICONS": look.get("icon_theme", ""),
        "R_CURSOR": look.get("cursor_theme", ""),
        "R_FONT": look.get("font", ""), "R_MONO": look.get("mono_font", ""),
        "R_TITLE_FONT": look.get("title_font", ""),
        "R_WORKSPACES": " ".join(look.get("workspaces", [])), "R_BUTTONS": look.get("buttons", ""),
        "R_WALLPAPER": wp.get("path", ""), "R_WP_INTERVAL": str(wp.get("interval", 0)),
        "R_HAS_DOWNLOADS": "1" if d.get("download") else "",
        "R_EWW_OPEN": " ".join(d.get("eww", {}).get("open", [])),
        "R_ENGINE": engine_of(d),
    }
    for k, v in out.items():
        print(f"{k}={shlex.quote(str(v))}")
    print("R_APT=(" + " ".join(shlex.quote(x) for x in d.get("packages", {}).get("apt", [])) + ")")
    print("R_REQUIRES=(" + " ".join(shlex.quote(x) for x in d.get("requires", [])) + ")")
    print("R_PACMAN=(" + " ".join(shlex.quote(x) for x in d.get("packages", {}).get("pacman", [])) + ")")


def write(rdir, state, xfdir):
    """frame.conf (title bar colors of the LARP Lite window) and the terminal settings."""
    d = load(rdir)
    w = d.get("window", {})
    if w:
        with open(os.path.join(state, "frame.conf"), "w") as f:
            for k in ("bar", "text", "accent"):
                if k in w:
                    f.write(f"{k}={w[k]}\n")
        print(os.path.join(state, "frame.conf"))
    t = d.get("terminal", {})
    if t:
        props = [("font-use-system", "bool", "false" if "font" in t else "true")]
        if "font" in t:
            props.append(("font-name", "string", t["font"]))
        if any(k in t for k in ("foreground", "background", "palette", "cursor")):
            props.append(("color-use-theme", "bool", "false"))
        for k, p in (("foreground", "color-foreground"), ("background", "color-background"), ("cursor", "color-cursor")):
            if k in t:
                props.append((p, "string", t[k]))
        if "palette" in t:
            props.append(("color-palette", "string", ";".join(t["palette"])))
        if t.get("opacity", 1) < 1:
            props += [("background-mode", "string", "TERMINAL_BACKGROUND_TRANSPARENT"),
                      ("background-darkness", "double", str(t["opacity"]))]
        props += [("misc-menubar-default", "bool", "false"), ("scrolling-bar", "string", "TERMINAL_SCROLLBAR_NONE")]
        esc = lambda s: str(s).replace("&", "&amp;").replace('"', "&quot;").replace("<", "&lt;")
        with open(os.path.join(xfdir, "xfce4-terminal.xml"), "w") as f:
            f.write('<?xml version="1.0" encoding="UTF-8"?>\n<channel name="xfce4-terminal" version="1.0">\n')
            for name, typ, val in props:
                f.write(f'  <property name="{name}" type="{typ}" value="{esc(val)}"/>\n')
            f.write("</channel>\n")


def _lua(v, ind=0):
    """Python value -> Lua literal (tables for dicts and lists)."""
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        if v.startswith("0x") and re.match(r"^0x[0-9a-fA-F]{8}$", v):
            return v
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
    pad = "    " * (ind + 1)
    if isinstance(v, list):
        return "{ " + ", ".join(_lua(x, ind + 1) for x in v) + " }"
    items = ",\n".join(f"{pad}{k} = {_lua(x, ind + 1)}" for k, x in v.items())
    return "{\n" + items + "\n" + "    " * ind + "}"


def _rgba(c):
    c = c.lstrip("#").lower()
    return f"rgba({c if len(c) == 8 else c + 'ff'})"


def _argb(c):
    c = c.lstrip("#").lower()
    return "0x" + (c[6:8] if len(c) == 8 else "ff") + c[:6]


def hypr_lua(rdir, d):
    """The rice's part of the Hyprland config (LARP Full): [hyprland] settings, then assets/hypr/rice.lua."""
    h = d.get("hyprland", {})
    general, deco, cols = {}, {}, {}
    for k in ("gaps_in", "gaps_out", "border_size", "layout"):
        if k in h:
            general[k] = h[k]
    if "active_border" in h:
        ab = h["active_border"] if isinstance(h["active_border"], list) else [h["active_border"]]
        cols["active_border"] = _rgba(ab[0]) if len(ab) == 1 else {"colors": [_rgba(c) for c in ab],
                                                                    "angle": h.get("border_angle", 45)}
    if "inactive_border" in h:
        cols["inactive_border"] = _rgba(h["inactive_border"])
    if cols:
        general["col"] = cols
    for k in ("rounding", "active_opacity", "inactive_opacity"):
        if k in h:
            deco[k] = h[k]
    if any(k in h for k in ("blur", "blur_size", "blur_passes")):
        deco["blur"] = {"enabled": h.get("blur", True)}
        for k in ("size", "passes"):
            if "blur_" + k in h:
                deco["blur"][k] = h["blur_" + k]
    if "shadow" in h or "shadow_color" in h:
        deco["shadow"] = {"enabled": h.get("shadow", True)}
        if "shadow_color" in h:
            deco["shadow"]["color"] = _argb(h["shadow_color"])
    conf = {}
    if general:
        conf["general"] = general
    if deco:
        conf["decoration"] = deco
    anim = h.get("animations")
    if anim:
        conf["animations"] = {"enabled": anim != "none"}
    out = [f"-- Generated by `rice apply` from the [hyprland] settings of the rice '{d['id']}'.",
           "-- Do not edit: change the rice (rice.toml, assets/hypr/rice.lua) instead."]
    if conf:
        out.append("hl.config(" + _lua(conf) + ")")
    if anim == "fast":
        out.append('hl.animation({ leaf = "global", enabled = true, speed = 3, bezier = "default" })')
    lua = os.path.join(os.path.abspath(rdir), "assets", "hypr", "rice.lua")
    if os.path.isfile(lua):
        # Loaded from the rice folder itself: Hyprland reloads it on every save (rice dev).
        out += ["", f"local ok, err = pcall(require, {_lua(lua)})",
                'if not ok then print("LARP: assets/hypr/rice.lua: " .. tostring(err)) end']
    return "\n".join(out) + "\n"


def kitty_conf(d):
    t = d.get("terminal", {})
    out = [f"# Generated by `rice apply` from [terminal] of the rice '{d['id']}'. Do not edit."]
    if "font" in t:
        parts = str(t["font"]).rsplit(" ", 1)
        if len(parts) == 2 and re.match(r"^\d+(\.\d+)?$", parts[1]):
            out += [f"font_family {parts[0]}", f"font_size {parts[1]}"]
        else:
            out.append(f"font_family {t['font']}")
    for k, kk in (("foreground", "foreground"), ("background", "background"), ("cursor", "cursor")):
        if k in t:
            out.append(f"{kk} {t[k]}")
    for i, c in enumerate(t.get("palette", [])):
        out.append(f"color{i} {c}")
    if "opacity" in t:
        out += [f"background_opacity {t['opacity']}"]
    return "\n".join(out) + "\n"


def ghostty_conf(d, rdir=None):
    t = d.get("terminal", {})
    out = [f"# Generated by `rice apply` from [terminal] of the rice '{d['id']}'. Do not edit."]
    if "font" in t:
        parts = str(t["font"]).rsplit(" ", 1)
        if len(parts) == 2 and re.match(r"^\d+(\.\d+)?$", parts[1]):
            out += [f"font-family = {parts[0]}", f"font-size = {parts[1]}"]
        else:
            out.append(f"font-family = {t['font']}")
    for k, kk in (("foreground", "foreground"), ("background", "background"), ("cursor", "cursor-color")):
        if k in t:
            out.append(f"{kk} = {t[k]}")
    for i, c in enumerate(t.get("palette", [])):
        out.append(f"palette = {i}={c}")
    if "opacity" in t:
        out.append(f"background-opacity = {t['opacity']}")
    extra = os.path.join(rdir, "assets", "ghostty", "config") if rdir else ""
    if extra and os.path.isfile(extra):   # the rice's own Ghostty settings (cursor, selection…)
        out.append(f"config-file = {os.path.abspath(extra)}")
    return "\n".join(out) + "\n"


def foot_conf(d, rdir=None):
    t = d.get("terminal", {})
    out = [f"# Generated by `rice apply` from [terminal] of the rice '{d['id']}'. Do not edit.", "[main]"]
    if "font" in t:
        parts = str(t["font"]).rsplit(" ", 1)
        if len(parts) == 2 and re.match(r"^\d+(\.\d+)?$", parts[1]):
            out.append(f"font={parts[0]}:size={parts[1]}")
        else:
            out.append(f"font={t['font']}")
    out.append("[colors-dark]")
    for k in ("foreground", "background"):
        if k in t:
            out.append(f"{k}={str(t[k]).lstrip('#')}")
    if "cursor" in t:
        out.append(f"cursor={str(t.get('background', '#000000')).lstrip('#')} {str(t['cursor']).lstrip('#')}")
    for i, c in enumerate(t.get("palette", [])[:16]):
        out.append(f"{'regular' if i < 8 else 'bright'}{i % 8}={str(c).lstrip('#')}")
    if "opacity" in t:
        out.append(f"alpha={t['opacity']}")
    extra = os.path.join(rdir, "assets", "foot", "foot.ini") if rdir else ""
    if extra and os.path.isfile(extra):   # the rice's own foot settings (cursor, selection, padding…)
        out += ["[main]", f"include={os.path.abspath(extra)}"]
    return "\n".join(out) + "\n"


def full_write(rdir, outdir):
    """LARP Full: the files the protected base loads (printed, one per line)."""
    d = load(rdir)
    os.makedirs(outdir, exist_ok=True)
    files = {"rice.lua": hypr_lua(rdir, d), "kitty.conf": kitty_conf(d), "ghostty.conf": ghostty_conf(d, rdir),
             "foot.ini": foot_conf(d, rdir)}
    h = d.get("hyprland", {})
    files["apps.conf"] = "".join(f"{k.upper()}={shlex.quote(h[k])}\n" for k in ("terminal", "launcher") if k in h)
    w = d.get("window", {})
    files["frame.conf"] = " ".join(w[k] for k in ("bar", "text", "accent") if k in w) + "\n" \
        if all(k in w for k in ("bar", "text", "accent")) else ""
    for name, content in files.items():
        path = os.path.join(outdir, name)
        with open(path, "w", encoding="utf-8") as f:
            f.write(content)
        print(path)


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def fetch(rdir, dest_root):
    """Downloads [[download]] files (cached by sha256), checks them, extracts archives under dest_root."""
    d = load(rdir)
    cache = os.path.expanduser("~/.cache/wsl-desktop/downloads"); os.makedirs(cache, exist_ok=True)
    for dl in d.get("download", []):
        url, want = dl["url"], dl["sha256"]
        cached = os.path.join(cache, want)
        if not (os.path.isfile(cached) and sha256(cached) == want):
            print(f"    downloading {url}")
            tmp = cached + ".part"
            req = urllib.request.Request(url, headers={"User-Agent": "wsl-desktop-rice"})
            with urllib.request.urlopen(req, timeout=120) as r, open(tmp, "wb") as f:
                shutil.copyfileobj(r, f)
            got = sha256(tmp)
            if got != want:
                os.remove(tmp)
                die(f"Checksum mismatch for {url}\n  expected {want}\n  got      {got}\nNothing was installed.")
            os.replace(tmp, cached)
        dest = os.path.join(dest_root, dl["dest"])
        name = os.path.basename(url.split("?")[0])
        if dl.get("extract") or re.search(r"\.(zip|tar\.(gz|xz|bz2)|tgz)$", name):
            os.makedirs(dest, exist_ok=True)
            safe_extract(cached, dest, name, dl.get("strip", 0))
        else:
            target = os.path.join(dest, dl.get("name", name)) if dl["dest"].endswith("/") else dest
            os.makedirs(os.path.dirname(target), exist_ok=True)
            shutil.copyfile(cached, target)


def safe_extract(archive, dest, name, strip=0):
    dest = os.path.realpath(dest)

    def target(member):
        parts = member.split("/")[strip:]
        if not parts or parts == [""]:
            return None
        t = os.path.realpath(os.path.join(dest, *parts))
        if not t.startswith(dest + os.sep):
            die(f"Unsafe path in archive: {member}")
        return t

    if name.endswith(".zip"):
        with zipfile.ZipFile(archive) as z:
            for m in z.infolist():
                t = target(m.filename)
                if t is None:
                    continue
                if m.is_dir():
                    os.makedirs(t, exist_ok=True)
                else:
                    os.makedirs(os.path.dirname(t), exist_ok=True)
                    with z.open(m) as s, open(t, "wb") as o:
                        shutil.copyfileobj(s, o)
    else:
        with tarfile.open(archive) as tf:
            for m in tf.getmembers():
                if not (m.isfile() or m.isdir()):
                    continue  # no links / devices
                t = target(m.name)
                if t is None:
                    continue
                if m.isdir():
                    os.makedirs(t, exist_ok=True)
                else:
                    os.makedirs(os.path.dirname(t), exist_ok=True)
                    with tf.extractfile(m) as s, open(t, "wb") as o:
                        shutil.copyfileobj(s, o)


# ---------------------------------------------------------------------------------------------
# info / install
# ---------------------------------------------------------------------------------------------
def info(rdir, out=sys.stdout):
    d = load(rdir)
    p = lambda s="": print(s, file=out)
    p(f"{d.get('name', d['id'])}  ({d['id']} {d.get('version', '')})  by {d.get('author', '?')}")
    p(f"  {d.get('description', '')}")
    if d.get("tags"):
        p(f"  tags: {', '.join(d['tags'])}")
    p(f"  license: {d.get('license', '?')}" + (f"  ·  {d['homepage']}" if d.get("homepage") else ""))
    p(f"  for: {'LARP Full (Hyprland, Arch)' if engine_of(d) == 'full' else 'LARP Lite (XFCE, WSL)'}")
    if d.get("eww", {}).get("open"):
        p(f"  eww windows: {', '.join(d['eww']['open'])}")
    pkgs = d.get("packages", {}).get("pacman" if engine_of(d) == "full" else "apt", [])
    p(f"  installs packages: {' '.join(pkgs) if pkgs else 'none'}")
    if d.get("requires"):
        p(f"  components: {' '.join(d['requires'])}" + (" (eww is built from source the first time, ~5 min)" if "eww" in d["requires"] else ""))
    for dl in d.get("download", []):
        p(f"  downloads: {dl['url']}  ({dl.get('license', '?')})")
    sh = os.path.join(rdir, "apply.sh")
    p(f"  extra script: {'apply.sh (' + str(sum(1 for _ in open(sh))) + ' lines)' if os.path.isfile(sh) else 'none'}")
    for c in d.get("credits", []):
        p(f"  credits: {c.get('what')} — {c.get('author', '?')} ({c.get('license')})" +
          (f" {c['source']}" if c.get("source") else ""))


# Windows' Git Credential Manager: lets git in WSL use the GitHub sign-in of Git for Windows,
# so private repositories (yours, or shared with you) install like public ones.
GCM_PATHS = ("/mnt/c/Program Files/Git/mingw64/bin/git-credential-manager.exe",
             "/mnt/c/Program Files/Git/mingw64/libexec/git-core/git-credential-manager.exe",
             "/mnt/c/Program Files/Git/mingw64/bin/git-credential-manager-core.exe",
             "/mnt/c/Program Files (x86)/Git/mingw64/bin/git-credential-manager.exe")


def git_clone(url, dest, branch=None):
    """Clone url into dest: anonymously first (public repos), then with the Windows GitHub sign-in."""
    cmd = ["clone", "-q", "--depth", "1"] + (["-b", branch] if branch else []) + [url, dest]
    quiet = dict(os.environ, GIT_TERMINAL_PROMPT="0", GCM_INTERACTIVE="never")
    r = subprocess.run(["git", "-c", "credential.helper=", "-c", "core.askPass=true"] + cmd,
                       env=quiet, stderr=subprocess.DEVNULL)
    if r.returncode == 0:
        return True
    shutil.rmtree(dest, ignore_errors=True)
    gcm = next((g for g in GCM_PATHS if os.path.isfile(g)), None)
    if not gcm:
        return False
    print("Not public: trying with your GitHub sign-in (Git for Windows)…")
    r = subprocess.run(["git", "-c", "credential.helper=", "-c", f"credential.helper={shlex.quote(gcm)}",
                        "-c", "credential.https://github.com.useHttpPath=false"] + cmd,
                       env=dict(os.environ, GIT_TERMINAL_PROMPT="0"))
    if r.returncode:
        shutil.rmtree(dest, ignore_errors=True)
    return r.returncode == 0


def resolve_source(src, work):
    """GitHub URL / owner/repo[/path] / local folder -> local folder containing rice.toml."""
    if os.path.isdir(os.path.expanduser(src)):
        base = os.path.abspath(os.path.expanduser(src)); sub = ""
    else:
        m = re.match(r"^(?:https://github\.com/)?([\w.-]+)/([\w.-]+?)(?:\.git)?(?:/tree/([^/]+)(?:/(.+))?)?/?$", src)
        if not m:
            die(f"Unknown source: {src}\nUse a folder, owner/repo, or https://github.com/owner/repo[/tree/branch/path]")
        owner, repo, branch, sub = m.group(1), m.group(2), m.group(3), m.group(4) or ""
        base = os.path.join(work, repo)
        print(f"Downloading {owner}/{repo}{'/' + sub if sub else ''}…")
        if not git_clone(f"https://github.com/{owner}/{repo}.git", base, branch):
            die(f"Download failed: {owner}/{repo}{' (branch ' + branch + ')' if branch else ''}.\n"
                "  - Check the name (it is case-sensitive) and that the repository exists.\n"
                "  - Private repository: you must have access to it, and be signed in to GitHub in\n"
                "    Git for Windows (winget install Git.Git, then: git clone <its URL> once in PowerShell).\n"
                "  - Or clone it yourself and install from the folder: rice install /mnt/c/…/<folder>")
        shutil.rmtree(os.path.join(base, ".git"), ignore_errors=True)
    cand = os.path.join(base, sub)
    if os.path.isfile(os.path.join(cand, "rice.toml")):
        return [cand]
    found = sorted(os.path.dirname(os.path.join(r, "rice.toml")) for r, _, fs in os.walk(cand) if "rice.toml" in fs)
    if not found:
        die("No rice.toml found there.")
    return found


def install(src, rices_dir, yes=False):
    work = tempfile.mkdtemp(prefix="rice-")
    try:
        found = resolve_source(src, work)
        if len(found) > 1:
            print("Several rices found:")
            for i, f in enumerate(found, 1):
                print(f"  {i}. {load(f)['id']}")
            if yes:
                die("Choose one: give its path in the source (…/tree/<branch>/<path>).")
            n = input("Which one? (number) ").strip()
            if not n.isdigit() or not 1 <= int(n) <= len(found):
                die("Cancelled.")
            found = [found[int(n) - 1]]
        rdir = found[0]
        rid = load(rdir)["id"]
        eng, here = engine_of(load(rdir)), here_engine()
        if eng != here:
            die(f"'{rid}' is a rice for LARP {eng.capitalize()}; this is LARP {here.capitalize()}: not installed.")
        print()
        if not check(rdir):
            die("\nThis rice does not pass the checks: not installed.")
        print(); info(rdir); print()
        sh = os.path.join(rdir, "apply.sh")
        code = [l for l in open(sh, encoding="utf-8", errors="replace") if l.strip() and not l.lstrip().startswith("#")] \
            if os.path.isfile(sh) else []
        if os.path.isfile(sh) and not code:
            print("apply.sh contains only comments: it runs nothing.")
        elif os.path.isfile(sh):
            print("It runs this script (with your rights, sudo may be asked):")
            print("-" * 72)
            print(open(sh, encoding="utf-8", errors="replace").read().rstrip())
            print("-" * 72)
        if not yes:
            if input(f"Install rice '{rid}'? Only install rices from people you trust. (y/N) ").strip().lower() != "y":
                die("Cancelled.", 0)
        dst = os.path.join(rices_dir, rid)
        if os.path.realpath(rdir) == os.path.realpath(dst):
            die(f"'{rid}' is already this folder: nothing to install. Apply it with: rice apply {rid}")
        os.makedirs(rices_dir, exist_ok=True)
        # Copy first, then swap: the old version is only removed once the new one is complete
        tmp = dst + ".new"
        shutil.rmtree(tmp, ignore_errors=True)
        shutil.copytree(rdir, tmp, ignore=shutil.ignore_patterns(".git"))
        if os.path.exists(dst):
            shutil.rmtree(dst)
        os.rename(tmp, dst)
        # A local folder is remembered as an absolute path, so "rice update" works from anywhere
        origin = os.path.abspath(os.path.expanduser(src)) if os.path.isdir(os.path.expanduser(src)) else src
        with open(os.path.join(dst, ".source"), "w") as f:
            f.write(origin + "\n")
        print(f"Installed: {dst}\nApply it with: rice apply {rid}")
    finally:
        shutil.rmtree(work, ignore_errors=True)


# ---------------------------------------------------------------------------------------------
# shot (preview) / gallery
# ---------------------------------------------------------------------------------------------
def github_of(folder):
    """owner/repo of a git clone's origin on GitHub, or None."""
    r = subprocess.run(["git", "-C", folder, "remote", "get-url", "origin"], capture_output=True, text=True)
    m = re.search(r"github\.com[:/]([\w.-]+)/([\w.-]+?)(?:\.git)?/?$", r.stdout.strip()) if r.returncode == 0 else None
    return f"{m.group(1)}/{m.group(2)}" if m else None


def export(rdir, dst):
    """Copy a rice into a folder of its own (typically a clone of the author's GitHub repository),
    with a README and a .gitignore: that folder becomes the working copy you share."""
    d = load(rdir)
    rid = d["id"]
    if os.path.exists(os.path.join(dst, "rice.toml")):
        die(f"{dst} already contains a rice: it is your working copy (edit it there).")
    os.makedirs(dst, exist_ok=True)
    for root, dirs, files in os.walk(rdir):
        dirs[:] = [x for x in dirs if x != ".git"]
        rel = os.path.relpath(root, rdir)
        os.makedirs(os.path.join(dst, rel), exist_ok=True)
        for f in files:
            if rel == "." and f in (".source", ".from"):
                continue
            shutil.copy2(os.path.join(root, f), os.path.join(dst, rel, f))
    gi = os.path.join(dst, ".gitignore")
    if not os.path.exists(gi):
        with open(gi, "w") as f:
            f.write("# LARP rice\n.source\n.from\n*.part\n*~\n")
    repo = github_of(dst)
    src = repo or "<your-github-name>/<this-repo>"
    readme = os.path.join(dst, "README.md")
    if not os.path.exists(readme):
        name = d.get("name", rid)
        with open(readme, "w", encoding="utf-8") as f:
            f.write(f"# {name}\n\n{d.get('description', '')}\n\n![{name}](preview.jpg)\n\n"
                    f"A rice for [LARP](https://github.com/petishorus/larp), by {d.get('author', '?')}.\n\n"
                    f"## Install\n\nIn a terminal inside LARP Lite:\n\n```bash\nrice install {src}\nrice apply {rid}\n```\n\n"
                    f"Update later with `rice update {rid}`. Private repository: you need access to it, and to be "
                    f"signed in to GitHub in Git for Windows.\n")
    print(f"Exported '{rid}' to {dst}")
    print(f"  Work there from now on, shown live with:  rice dev {rid} --from {dst}")
    if repo:
        print(f"  Share: commit and push that folder (git or GitHub Desktop). Others: rice install {repo}")
    else:
        print("  Share: make that folder a GitHub repository (public or private) and push it;")
        print("  others then run: rice install <your-github-name>/<repo>   (see docs/RICES.md)")


def shot_full(rdir):
    """LARP Full: screenshot of the Hyprland desktop (grim) as a light preview.jpg (1600 px wide)."""
    if not shutil.which("grim"):
        die("grim is missing: sudo pacman -S grim")
    width = 0
    try:
        mons = json.loads(subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True, text=True).stdout)
        width = max(m.get("width", 0) for m in mons)
    except Exception:
        pass
    scale = min(1.0, 1600 / width) if width else 1.0
    import time
    print("Screenshot in 3 seconds: arrange the desktop the way the rice should be shown…")
    time.sleep(3)
    out = os.path.join(rdir, "preview.jpg")
    r = subprocess.run(["grim", "-t", "jpeg", "-q", "85", "-s", f"{scale:.4f}", out], capture_output=True, text=True)
    if r.returncode or not os.path.isfile(out):
        die("Screenshot failed: " + r.stderr.strip())
    for p in ("preview.png", "preview.webp"):
        if os.path.isfile(os.path.join(rdir, p)):
            os.remove(os.path.join(rdir, p))
    print(f"Preview saved: {out} ({os.path.getsize(out) // 1024} KB)")


def shot(rdir):
    """Screenshot of the desktop (run inside it) saved as a light preview.jpg (1600 px wide)."""
    if here_engine() == "full":
        return shot_full(rdir)
    disp = os.environ.get("DISPLAY")
    in_desktop = (os.environ.get("XRDP_SESSION") or os.environ.get("WSLD_TRANSPORT")) and disp \
        and disp != os.environ.get("WSLD_HOST_DISPLAY")
    if not in_desktop:
        die("Run it from a terminal INSIDE the LARP Lite window (not VS Code, not Windows Terminal).")
    tmp = tempfile.mktemp(suffix=".png")
    # Hide the windows (this terminal too) so the preview shows the desktop of the rice
    hidden = bool(shutil.which("wmctrl")) and subprocess.run(["wmctrl", "-k", "on"]).returncode == 0
    if hidden:
        import time; time.sleep(1.5)
    if shutil.which("xfce4-screenshooter"):
        subprocess.run(["xfce4-screenshooter", "-f", "-d", "1", "-s", tmp])
    elif shutil.which("import"):
        subprocess.run(["import", "-window", "root", tmp])
    if hidden:
        subprocess.run(["wmctrl", "-k", "off"])
    if not os.path.isfile(tmp):
        die("Screenshot failed (xfce4-screenshooter is part of the desktop).")
    out = os.path.join(rdir, "preview.jpg")
    try:
        import gi
        gi.require_version("GdkPixbuf", "2.0")
        from gi.repository import GdkPixbuf
        pb = GdkPixbuf.Pixbuf.new_from_file(tmp)
        w, h = pb.get_width(), pb.get_height()
        if w > 1600:
            pb = pb.scale_simple(1600, int(h * 1600 / w), GdkPixbuf.InterpType.BILINEAR)
        pb.savev(out, "jpeg", ["quality"], ["85"])
    except Exception as e:
        die(f"Could not save the preview: {e}")
    finally:
        os.remove(tmp)
    for p in ("preview.png", "preview.webp"):
        if os.path.isfile(os.path.join(rdir, p)):
            os.remove(os.path.join(rdir, p))
    print(f"Preview saved: {out} ({os.path.getsize(out) // 1024} KB)")


def gallery(repo, check_only=False):
    rices_dir = os.path.join(repo, "rices")
    rows = []
    for n in sorted(os.listdir(rices_dir)):
        rdir = os.path.join(rices_dir, n)
        if n.startswith("_") or not os.path.isfile(os.path.join(rdir, "rice.toml")):
            continue
        d = load(rdir); pv = preview_of(rdir)
        img = f'<img src="rices/{n}/{pv}" width="360" alt="{d.get("name", n)}">' if pv else ""
        cmd = "default look" if n == "base" else f"<code>rice apply {n}</code>"
        if engine_of(d) == "full":
            cmd += " · <b>LARP Full</b>"
        rows.append(f"| {img} | **{d.get('name', n)}**<br>{d.get('description', '')}<br>"
                    f"<sub>by {d.get('author', '?')} · {d.get('license', '?')}</sub><br>{cmd} |")
    block = ("<!-- gallery:start (generated by: python3 extensions/ricing/ricekit.py gallery) -->\n"
             + ("| Preview | Rice |\n|---|---|\n" + "\n".join(rows) if rows else
                "_None yet: the base look \"Jade & Tide\" is built in._")
             + "\n<!-- gallery:end -->")
    readme = os.path.join(repo, "README.md")
    text = open(readme, encoding="utf-8").read()
    new = re.sub(r"<!-- gallery:start.*?<!-- gallery:end -->", lambda _: block, text, flags=re.S)
    if new == text and "<!-- gallery:start" not in text:
        die("README.md has no <!-- gallery:start --> … <!-- gallery:end --> markers")
    if check_only:
        if new != text:
            die("README gallery is out of date: run  python3 extensions/ricing/ricekit.py gallery  and commit README.md")
        print("README gallery up to date.")
        return
    open(readme, "w", encoding="utf-8").write(new)
    print(f"README gallery: {len(rows)} rice(s).")


# ---------------------------------------------------------------------------------------------
# ask / take: work with an AI in a plain chat (no file access, e.g. a free Claude account)
# ---------------------------------------------------------------------------------------------
TEXT_EXT = {".toml", ".md", ".txt", ".sh", ".py", ".css", ".conf", ".ini", ".json", ".jsonc", ".xml", ".rc",
            ".theme", ".rasi", ".yuck", ".scss", ".lua", ".desktop", ".svg", ""}
BUNDLE_BUDGET = 90 * 1024        # file contents sent by `rice ask` (the rest is listed: ask for it by name)
TAKE_MAX = 256 * 1024
# Markers survive what chat apps do to them when copied: \= escapes, **bold**, # headings, `code`,
# non-breaking spaces, any number of = signs
_M = r"^[\s>#*_`]*(?:\\?=){2,}\s*"
FILE_RE = re.compile(_M + r"FILE\s*:\s*`?(.+?)`?\s*(?:\\?=){2,}[\s*_`]*$", re.I)
DEL_RE = re.compile(_M + r"DELETE\s*:\s*`?(.+?)`?\s*(?:\\?=){2,}[\s*_`]*$", re.I)
END_RE = re.compile(_M + r"END\s+FILE\s*(?:\\?=){2,}[\s*_`]*$", re.I)

ASK_RULES = """You are helping me make a rice (a complete look) for LARP Lite: an XFCE desktop (X11) in WSL
(Ubuntu), with eww 0.6 widgets, picom, GTK themes, and optional rofi, dunst, conky, polybar, i3, bspwm.
You have NO access to my computer: everything you need is in this message (rules, full documentation,
facts about my system, recent logs, every file of my rice). You cannot see my screen: ask me to
describe it or to paste a screenshot (Win+Shift+S, then Ctrl+V in the chat).

HOW TO ANSWER — I apply your answer with a command, so follow this format exactly:
- To create or change a file, give its COMPLETE new content (never a diff, never "…rest unchanged…")
  INSIDE A CODE BLOCK (three backticks), between these two marker lines:
=== FILE: assets/eww/eww.scss ===
```
(full content of the file)
```
=== END FILE ===
  The code block is mandatory: outside of one, the chat app rewrites the text (indentation lost,
  backticks added) and the file breaks.
- To delete a file, one line:   === DELETE: assets/old.txt ===
- Paths are relative to the rice folder. Files you do not change: no block. Explanations go outside
  the blocks. You can write any text file of the rice: rice.toml, apply.sh, eww.yuck, eww.scss,
  scripts (sh/py), gtk.css, picom.conf, rofi .rasi, dunst/conky/polybar configs, README.md…
- Never write files of assets/eww/kit/ (shared kit, updated by `rice kit`).
- I copy your WHOLE answer (copy icon at the bottom of the message) and run `rice take <id>`: it
  writes the files, checks them and tells me
  what to run next. If it prints lines starting with x, I paste them to you: fix them.
- When you need something you do not have, tell me the exact command to run in the desktop terminal
  and I paste you the output, for instance:
    rice ask <id> --file <path>     the content of a file of the rice not included below
    rice sha <url>                  the sha256 of a download, for [[download]]
    apt-cache policy <package>      whether a package exists
    rice log    /    eww logs       what went wrong
    rice get <id> <https url> assets/wallpapers/   downloads an image (wallpaper, avatar, icon) or a
                                    font into the rice: you can search the web and give me direct links
                                    to image files; every such file needs [[credits]] (author, license)
  I can also add my own images: tell me the file name and folder to use.
- Sharing: when the rice is finished, give me the commands (rice shot, rice check, rice export, git).
- Work in small steps (one or two changes), then ask me what I see.
"""


ASK_RULES_FULL = ASK_RULES.replace(
    """You are helping me make a rice (a complete look) for LARP Lite: an XFCE desktop (X11) in WSL
(Ubuntu), with eww 0.6 widgets, picom, GTK themes, and optional rofi, dunst, conky, polybar, i3, bspwm.""",
    """You are helping me make a rice (a complete look) for LARP Full: Hyprland 0.57 (Lua config, Wayland)
on Arch Linux in a VMware VM shown as a Windows app, with waybar, quickshell, eww (Wayland), rofi,
fuzzel, mako, swaync… The rice has engine = "full"; LARP keeps a protected base (screen size,
clipboard, keyboard, base shortcuts) and loads the rice's [hyprland] settings and assets/hypr/rice.lua.""").replace(
    "scripts (sh/py), gtk.css, picom.conf, rofi .rasi, dunst/conky/polybar configs, README.md…",
    "assets/hypr/rice.lua, waybar config.jsonc / style.css, quickshell .qml, rofi .rasi, mako / swaync / "
    "dunst configs, scripts (sh/py), README.md…").replace(
    "- Never write files of assets/eww/kit/ (shared kit, updated by `rice kit`).\n", "").replace(
    "    apt-cache policy <package>      whether a package exists",
    "    pacman -Si <package>            whether an Arch package exists (official repositories only)").replace(
    "    rice log    /    eww logs       what went wrong",
    "    rice log  /  hyprctl configerrors  /  cat ~/.cache/wsl-desktop/full/waybar.log   what went wrong")


def _sysfacts():
    """What is installed on this system (an assistant in a chat cannot look)."""
    def ls(*dirs, want=None):
        out = set()
        for d in dirs:
            d = os.path.expanduser(d)
            if os.path.isdir(d):
                for n in os.listdir(d):
                    if want is None or os.path.exists(os.path.join(d, n, want)):
                        out.add(n)
        return sorted(out)
    facts = []
    try:
        osr = dict(l.rstrip().split("=", 1) for l in open("/etc/os-release") if "=" in l)
        facts.append("System: " + osr.get("PRETTY_NAME", "?").strip('"'))
    except OSError:
        pass
    facts.append("GTK themes: " + ", ".join(ls("/usr/share/themes", "~/.themes", "~/.local/share/themes", want="gtk-3.0")))
    icons = ls("/usr/share/icons", "~/.icons", "~/.local/share/icons", want="index.theme")
    facts.append("Icon / cursor themes: " + ", ".join(icons))
    cursors = [n for n in icons if os.path.isdir(f"/usr/share/icons/{n}/cursors") or
               os.path.isdir(os.path.expanduser(f"~/.icons/{n}/cursors"))]
    facts.append("  (with cursors: " + ", ".join(cursors) + ")")
    if shutil.which("fc-list"):
        r = subprocess.run(["fc-list", ":", "family"], capture_output=True, text=True)
        fams = sorted({f.split(",")[0].strip() for f in r.stdout.splitlines() if f.strip()})
        facts.append("Fonts: " + ", ".join(fams[:250]))
    comps = []
    tools = ("Hyprland", "waybar", "qs", "eww", "rofi", "fuzzel", "wofi", "mako", "swaync", "dunst", "kitty", "foot",
             "swaybg", "grim", "hyprlock", "fastfetch") if here_engine() == "full" else \
        ("eww", "picom", "rofi", "dunst", "conky", "polybar", "i3", "bspwm", "feh", "i3lock", "fastfetch", "wmctrl")
    for c in tools:
        if shutil.which(c) or os.path.exists(os.path.expanduser(f"~/.local/bin/{c}")):
            comps.append(c)
    facts.append("Installed tools: " + ", ".join(comps))
    return "\n".join(facts)


def _logs():
    out = []
    if here_engine() == "full" and shutil.which("hyprctl"):
        r = subprocess.run(["hyprctl", "configerrors"], capture_output=True, text=True)
        errs = r.stdout.strip()
        out.append("Hyprland config errors:\n" + (errs if errs and "no errors" not in errs.lower() else "(none)"))
        run = os.path.expanduser("~/.cache/wsl-desktop/full")
        if os.path.isdir(run):
            for f in sorted(os.listdir(run)):
                if f.endswith(".log"):
                    lines = open(os.path.join(run, f), encoding="utf-8", errors="replace").read().splitlines()
                    bad = [l for l in lines if re.search(r"error|warn|fail|cannot|not found", l, re.I)]
                    if bad:
                        out.append(f"{f[:-4]} (rice program) log, problems:\n" + "\n".join(bad[-15:]))
    lg = os.path.expanduser("~/.cache/wsl-desktop/rice.log")
    if os.path.isfile(lg):
        lines = open(lg, encoding="utf-8", errors="replace").read().splitlines()
        bad = [l for l in lines if re.search(r"\[!\]|error|fail|warn|not found", l, re.I)]
        out.append("Last `rice apply` (problems only):\n" + ("\n".join(bad[-25:]) or "(none)"))
    ew = sorted(__import__("glob").glob(os.path.expanduser("~/.cache/eww_*.log")), key=os.path.getmtime)
    if ew:
        lines = open(ew[-1], encoding="utf-8", errors="replace").read().splitlines()
        bad = [re.sub(r"\x1b\[[0-9;]*m", "", l) for l in lines if re.search(r"error|warn|panic|failed", l, re.I)]
        out.append("eww log (errors and warnings, latest):\n" + ("\n".join(bad[-30:]) or "(none)"))
    return "\n\n".join(out) or "(no logs yet)"


def _doc(name):
    for p in (os.path.join(ROOT, name),):
        if os.path.isfile(p):
            return open(p, encoding="utf-8").read()
    return ""


def bundle(rdir, mode="full", extra=()):
    d = load(rdir); rid = d["id"]
    if extra:   # rice ask <id> --file <path>…: only those files
        out = []
        for rel in extra:
            fp = os.path.join(rdir, rel)
            if os.path.isfile(fp):
                out.append(f"=== FILE: {rel} ===\n" + open(fp, encoding="utf-8", errors="replace").read().rstrip("\n")
                           + "\n=== END FILE ===")
            else:
                out.append(f"({rel}: no such file in the rice)")
        print("Here are the files you asked for (current content):\n\n" + "\n\n".join(out)); return
    out = []
    if mode == "full" and engine_of(d) == "full":
        out.append(ASK_RULES_FULL.replace("<id>", rid))
        out.append("=== DOCUMENTATION (read it once; reference for everything below) ===")
        out.append(re.split(r"\n## (?=Sharing your rice)", _doc("docs/RICES-FULL.md"))[0])
        out.append(_doc("rices/_template-full/RECIPES.md"))
        out.append("Components (requires = [...]):\n" + _doc("extensions/ricing/components/README.md"))
        for ex in ("box/desktop/base/rice.toml", "box/desktop/base/assets/hypr/rice.lua"):
            out.append(f"EXAMPLE — the default look of LARP Full, {ex}:\n" + _doc(ex))
        out.append("apply.sh helpers (from extensions/ricing/lib.sh): autostart <name> <command> (a program started "
                   "with the desktop), set_wallpaper <image|folder> [minutes], shell_rc <<'EOF' … EOF (prompt), "
                   "link_config <component> \"$HERE\", managed <path>, pacman_install <pkg…>, say, warn; "
                   "variables $HERE (rice folder), $CFG (~/.config), $BIN (~/.local/bin), $RICE_DATA, $FULL.")
        out.append("=== FACTS ABOUT MY SYSTEM ===\n" + _sysfacts())
    elif mode == "full":
        out.append(ASK_RULES.replace("<id>", rid))
        out.append("=== DOCUMENTATION (read it once; reference for everything below) ===")
        rices_md = _doc("docs/RICES.md")
        rices_md = re.split(r"\n## (?=Sharing your rice)", rices_md)[0]
        out.append(rices_md)
        out.append(_doc("rices/_template/RECIPES.md"))
        out.append(_doc("linux/eww-kit/KIT.md"))
        out.append("Components (requires = [...]):\n" + _doc("linux/components/README.md"))
        for ex in ("rices/hacker/rice.toml", "rices/hacker/apply.sh"):
            out.append(f"EXAMPLE — {ex} (a complete rice: theme build, XFCE panel layout, GTK CSS, prompt):\n"
                       + _doc(ex))
        lib = _doc("linux/lib.sh")
        internal = {"die", "stop_session", "clean_managed", "apply_base", "in_session", "base_gtk_theme",
                    "favorites_xml", "xfwm_theme_for", "rice_begin", "rice_end"}
        rows = []
        for com, name in re.findall(r"^((?:#.*\n)*)([a-z_]+)\(\)", lib, re.M):
            if name in internal or name.startswith("_"):
                continue
            c = " ".join(l.lstrip("# ").strip() for l in com.strip().splitlines() if not l.startswith("# ---"))
            rows.append(f"  {name}: {c}" if c else f"  {name}")
        out.append("apply.sh helpers (from linux/lib.sh) and variables $HERE (rice folder), $CFG (~/.config), "
                   "$XF (XFCE settings), $BIN (~/.local/bin), $STATE, $RICE_DATA, $SCALE (1 or 2):\n" + "\n".join(rows))
        out.append("=== FACTS ABOUT MY SYSTEM ===\n" + _sysfacts())
    else:
        out.append(f"Update for the rice '{rid}' (same rules and format as before: full files in "
                   "=== FILE: … === / === END FILE === blocks). Current state:")
    out.append("=== RECENT LOGS ===\n" + _logs())
    files, listed, used = [], [], 0
    for root, dirs, names in os.walk(rdir):
        dirs[:] = sorted(x for x in dirs if x not in (".git", "kit"))
        for f in sorted(names):
            fp = os.path.join(root, f); rel = os.path.relpath(fp, rdir)
            ext = os.path.splitext(f)[1].lower(); size = os.path.getsize(fp)
            if rel in ("CLAUDE.md", "RECIPES.md") or f.startswith(".") or ext not in TEXT_EXT or size > 60000 \
                    or used + size > BUNDLE_BUDGET:
                listed.append(f"  {rel}  ({size // 1024 or 1} KB{', not sent: ask for it' if ext in TEXT_EXT and rel not in ('CLAUDE.md', 'RECIPES.md') else ''})")
                continue
            used += size
            files.append(f"=== FILE: {rel} ===\n" + open(fp, encoding="utf-8", errors="replace").read().rstrip("\n")
                         + "\n=== END FILE ===")
    out.append(f"=== MY RICE '{rid}' ===\nOther files (images, fonts, big files — not shown):\n" + ("\n".join(listed) or "  (none)"))
    out += files
    import io, contextlib
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        check(rdir, draft=True)
    out.append("=== CURRENT `rice check` RESULT ===\n" + buf.getvalue().strip())
    out.append("=== WHAT I WANT NOW ===\n(write it here)")
    print("\n\n".join(out))


def _apt_missing(names):
    if not names or not shutil.which("apt-cache"):
        return []
    r = subprocess.run(["apt-cache", "policy", "coreutils", *names], capture_output=True, text=True)
    known, cur = set(), None
    for l in r.stdout.splitlines():
        if l and not l.startswith(" ") and l.endswith(":"):
            cur = l[:-1]
        elif cur and "Candidate:" in l and "(none)" not in l:
            known.add(cur)
    if "coreutils" not in known:      # no package lists (apt update never ran): cannot tell
        return []
    return [n for n in names if n not in known]


def _pacman_missing(names):
    if not names or not shutil.which("pacman"):
        return []
    return [n for n in names if subprocess.run(["pacman", "-Si", n], capture_output=True).returncode != 0]


def strict_ok(rel, lines):
    """Content given outside a code block: accept it only if the chat app cannot have damaged it."""
    text = "\n".join(lines)
    ext = os.path.splitext(rel)[1].lower()
    if re.search(r"`#[0-9a-fA-F]{3,8}`", text):            # colors turned into inline code
        return False
    if ext in (".yuck", ".scss", ".css", ".sh", ".py", ".toml", ".rasi", ".conf", ".json", ".jsonc", ".lua"):
        body = [l for l in lines if l.strip()]
        if len(body) > 8 and not any(l[:1] in (" ", "\t") for l in body):   # all indentation gone
            return False
    return True


def guess_file(text):
    t = text.lstrip()
    if re.match(r"(;;|\(def|\(include)", t): return "assets/eww/eww.yuck"
    if re.search(r"^\s*\$kit-|^\s*\*\s*\{|@import", t, re.M): return "assets/eww/eww.scss"
    if re.search(r"^schema\s*=", t, re.M): return "rice.toml"
    if t.startswith("#!") and "bash" in t.split("\n")[0]: return "apply.sh"
    return None


def take(rdir, text, backup_dir, as_path=None):
    files, dels, damaged, cur, buf = {}, [], [], None, []
    text = text.replace("\r\n", "\n").replace("\r", "\n").replace("\u00a0", " ").replace("\u202f", " ").lstrip("\ufeff")
    try:
        os.makedirs(os.path.dirname(backup_dir), exist_ok=True)
        open(backup_dir + ".last-answer.txt", "w", encoding="utf-8").write(text)
    except OSError:
        pass
    for ln in text.split("\n"):
        m = FILE_RE.match(ln.strip())
        if cur is None and DEL_RE.match(ln.strip()):
            dels.append(DEL_RE.match(ln.strip()).group(1).strip().strip("`")); continue
        if m:
            cur, buf = m.group(1).strip().strip("`"), []
        elif cur is not None and END_RE.match(ln.strip()):
            while buf and not buf[0].strip(): buf.pop(0)
            while buf and not buf[-1].strip(): buf.pop()
            fenced = bool(buf) and re.match(r"^\s*```", buf[0]) and re.match(r"^\s*```\s*$", buf[-1])
            if fenced:
                buf = buf[1:-1]
            elif not strict_ok(cur, buf):
                damaged.append(cur); cur = None; continue
            files[cur] = "\n".join(buf).rstrip("\n") + "\n"; cur = None
        elif cur is not None:
            buf.append(ln)
    if not files and not dels and not damaged and as_path:     # rice take <id> --as <path>: one bare file
        body = text.strip("\n").split("\n")
        if body and re.match(r"^\s*```", body[0]) and re.match(r"^\s*```\s*$", body[-1]):
            body = body[1:-1]
        files[as_path] = "\n".join(body).rstrip("\n") + "\n"
    for rel in damaged:
        print(f"   x {rel}: not written — it was not in a code block and the chat app changed it "
              "(indentation lost or backticks added). Tell the assistant: put every file in a ``` code block.")
    if not files and not dels:
        if damaged:
            sys.exit(1)
        g = guess_file(text)
        if text.strip() and g:
            die(f"You copied ONE code block, not the whole answer (it has no === FILE === lines).\n"
                f"  Either copy the whole answer: the copy icon at the BOTTOM of the message, not the one on a code block,\n"
                f"  or, if it is the content of {g}:  rice take {os.path.basename(os.path.normpath(rdir))} --as {g}")
        die(f"No file found (what was read: {backup_dir}.last-answer.txt). The answer must contain blocks like:\n  === FILE: assets/eww/eww.scss ===\n"
            "  …full content…\n  === END FILE ===\nCopy the WHOLE answer of the assistant, then run rice take again.")
    root = os.path.realpath(rdir)
    import time
    bdir = os.path.join(backup_dir, time.strftime("%Y%m%d-%H%M%S"))
    done = []
    for rel, content in files.items():
        rel = rel.removeprefix("./")
        dst = os.path.realpath(os.path.join(root, rel))
        ext = os.path.splitext(rel)[1].lower()
        if rel.startswith("/") or not dst.startswith(root + os.sep) or "/kit/" in "/" + rel or "/.git/" in "/" + rel:
            print(f"   ! skipped {rel}: outside the rice, or a kit / git file"); continue
        if ext not in ALLOWED_EXT or ext in (".jpg", ".jpeg", ".png", ".webp", ".gif", ".ttf", ".otf", ""):
            print(f"   ! skipped {rel}: only text files can be written this way"); continue
        if len(content.encode()) > TAKE_MAX:
            print(f"   ! skipped {rel}: too big"); continue
        if os.path.isfile(dst):
            if open(dst, encoding="utf-8", errors="replace").read() == content:
                print(f"   = {rel} (unchanged)"); continue
            os.makedirs(os.path.dirname(os.path.join(bdir, rel)), exist_ok=True)
            shutil.copy2(dst, os.path.join(bdir, rel))
        else:
            os.makedirs(os.path.join(bdir), exist_ok=True)
            open(os.path.join(bdir, ".created"), "a").write(rel + "\n")
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        open(dst, "w", encoding="utf-8").write(content)
        if ext in (".sh", ".py"):
            os.chmod(dst, 0o755)
        done.append(rel); print(f"   ✓ {rel}")
    for rel in dels:
        rel = rel.removeprefix("./")
        dst = os.path.realpath(os.path.join(root, rel))
        if not dst.startswith(root + os.sep) or "/kit/" in "/" + rel or rel in ("rice.toml",) or not os.path.isfile(dst):
            print(f"   ! not deleted {rel}: not a file of the rice (or protected)"); continue
        os.makedirs(os.path.dirname(os.path.join(bdir, rel)), exist_ok=True)
        shutil.move(dst, os.path.join(bdir, rel)); done.append(rel); print(f"   - {rel} (deleted)")
    rid = load(rdir)["id"]
    if done:
        print(f"Done: {len(done)} file(s). Undo: rice take {rid} --undo")
    try:
        d = load(rdir)
        miss = _apt_missing(d.get("packages", {}).get("apt", []))
        if miss:
            print("   x [packages] apt: no such Ubuntu package here: " + ", ".join(miss)
                  + " — tell the assistant (apt-cache search <word> finds the right name)")
        miss = _pacman_missing(d.get("packages", {}).get("pacman", []))
        if miss:
            print("   x [packages] pacman: not in Arch's official repositories: " + ", ".join(miss)
                  + " — tell the assistant (pacman -Ss <word> finds the right name)")
    except Exception:
        pass
    reapply = "apply.sh" in done
    if "rice.toml" in done:
        try:
            old = tomllib.load(open(os.path.join(bdir, "rice.toml"), "rb")) if os.path.isfile(os.path.join(bdir, "rice.toml")) else {}
            new = load(rdir)
            reapply |= any(old.get(k) != new.get(k) for k in ("packages", "download", "requires", "look")
                           if not (k == "look" and engine_of(new) == "full"))
        except Exception:
            reapply = True
    if reapply:
        print(f"Next: run  rice apply {rid}  (packages, downloads, theme or apply.sh changed), then rice dev {rid} again.")
    if not check(rdir, draft=True):
        print("Copy the lines with x above into the chat: the assistant fixes them.")


def untake(rdir, backup_dir):
    steps = sorted(n for n in os.listdir(backup_dir) if os.path.isdir(os.path.join(backup_dir, n))) \
        if os.path.isdir(backup_dir) else []
    if not steps:
        die("Nothing to undo.")
    last = os.path.join(backup_dir, steps[-1])
    created = os.path.join(last, ".created")
    if os.path.isfile(created):
        for rel in open(created).read().split():
            p = os.path.join(rdir, rel)
            if os.path.isfile(p):
                os.remove(p); print(f"   - {rel}")
        os.remove(created)
    for root, _, files in os.walk(last):
        for f in files:
            src = os.path.join(root, f); rel = os.path.relpath(src, last)
            shutil.copy2(src, os.path.join(rdir, rel)); print(f"   ↺ {rel}")
    shutil.rmtree(last)
    print("Back to the files before the last rice take.")


def get(rdir, url, dest):
    """Download one asset (image, font, config) into the rice — what a chat assistant cannot do."""
    if not url.startswith("https://"):
        die("Only https:// links.")
    dest = dest.removeprefix("./")
    if not dest.startswith("assets/") or ".." in dest.split("/"):
        die("The destination must be inside assets/, e.g. assets/wallpapers/ or assets/wallpapers/sky.jpg")
    name = os.path.basename(url.split("?")[0]) or "download"
    path = os.path.join(rdir, dest, name) if dest.endswith("/") else os.path.join(rdir, dest)
    ext = os.path.splitext(path)[1].lower()
    if ext not in ALLOWED_EXT or ext == "":
        die(f"File type '{ext or 'none'}' not allowed in a rice (archives and binaries go in [[download]]).")
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (wsl-desktop)"})
    data = b""
    with urllib.request.urlopen(req, timeout=60) as r:
        while True:
            chunk = r.read(1 << 16)
            if not chunk:
                break
            data += chunk
            if len(data) > MAX_FILE_BYTES:
                die(f"Bigger than {MAX_FILE_BYTES // 1024 // 1024} MB: use [[download]] in rice.toml "
                    f"(sha256 with: rice sha {url})")
    if ext in (".jpg", ".jpeg", ".png", ".webp") and not (data[:2] == b"\xff\xd8" or data[:8] == b"\x89PNG\r\n\x1a\n"
                                                         or data[8:12] == b"WEBP"):
        die("That link is not an image file (often a web page): open the image alone in the browser, copy its address.")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "wb").write(data)
    rel = os.path.relpath(path, rdir)
    print(f"Saved {rel} ({len(data) // 1024} KB).")
    print("Add its credits to rice.toml (who made it, its license, where it comes from):")
    print(f'  [[credits]]\n  what    = "{rel}"\n  author  = "…"\n  license = "…"\n  source  = "{url}"')


def connect(distro, user, script, *configs):
    """Add the LARP MCP server to Claude Desktop's config files (other servers kept)."""
    entry = {"command": "wsl.exe", "args": ["-d", distro, "-u", user, "--", "python3", script]}
    done = []
    for cfg in configs:
        if not os.path.isdir(os.path.dirname(cfg)):
            continue
        data = {}
        if os.path.isfile(cfg):
            raw = open(cfg, encoding="utf-8-sig").read().strip()
            try:
                data = json.loads(raw) if raw else {}
            except json.JSONDecodeError:
                print(f"   ! {cfg}: not valid JSON, left untouched — fix it or delete it, then run rice connect again")
                continue
            shutil.copy2(cfg, cfg + ".bak")
        servers = data.setdefault("mcpServers", {})
        servers.pop("wsl-desktop", None)          # name before 1.5
        servers["larp"] = entry
        with open(cfg, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=2)
        done.append(cfg)
    if not done:
        die("Claude Desktop not found (install it from https://claude.ai/download, open it once, then run rice connect again).")
    for c in done:
        print("Updated: " + c)


def main(a):
    if not a:
        die(__doc__, 0)
    cmd = a[0]
    if cmd == "check":
        draft = "--draft" in a
        ok = all([check(r, draft=draft) for r in a[1:] if r != "--draft"])
        sys.exit(0 if ok else 1)
    if cmd == "full-write":
        return full_write(a[1], a[2])
    if cmd == "info":
        return info(a[1])
    if cmd == "env":
        return env(a[1])
    if cmd == "write":
        return write(a[1], a[2], a[3])
    if cmd == "fetch":
        return fetch(a[1], a[2])
    if cmd == "install":
        return install(a[1], a[2], "--yes" in a)
    if cmd == "export":
        return export(a[1], a[2])
    if cmd == "shot":
        return shot(a[1])
    if cmd == "bundle":
        files = a[a.index("--file") + 1:] if "--file" in a else ()
        return bundle(a[1], "update" if "--update" in a else "full", files)
    if cmd == "connect":
        return connect(*a[1:])
    if cmd == "get":
        return get(a[1], a[2], a[3])
    if cmd == "sha":
        import hashlib as _h
        req = urllib.request.Request(a[1], headers={"User-Agent": "larp"})
        h = _h.sha256()
        with urllib.request.urlopen(req, timeout=60) as r:
            for chunk in iter(lambda: r.read(1 << 16), b""):
                h.update(chunk)
        print(h.hexdigest()); return
    if cmd == "take":
        if "--undo" in a:
            return untake(a[1], a[2])
        as_path = a[a.index("--as") + 1] if "--as" in a else None
        rest = [x for i, x in enumerate(a[3:], 3) if x != "--as" and a[i - 1] != "--as"]
        return take(a[1], open(rest[0], encoding="utf-8", errors="replace").read() if rest else sys.stdin.read(), a[2], as_path)
    if cmd == "gallery":
        return gallery(ROOT, "--check" in a)
    die(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
