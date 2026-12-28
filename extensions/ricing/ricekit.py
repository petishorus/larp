#!/usr/bin/env python3
"""Nakaniwa — ricekit: reads, checks, installs and presents rices (format v2, engine = "full").

Used by the `rice` command and by the CI. Standard library only (Python 3.11+).

  ricekit.py check   <rice dir>... [--draft] validate (exit 1 on errors; --draft: no preview yet is fine)
  ricekit.py info    <rice dir>             human-readable summary
  ricekit.py env     <rice dir>             shell variables for `rice apply` (sourced by bash)
  ricekit.py full-write <rice dir> <out dir>               files built from rice.toml (Hyprland
                                                           Lua, kitty, apps, window colors)
  ricekit.py fetch   <rice dir> <dest dir>  remote assets ([[download]]), checked by sha256
  ricekit.py install <source> <rices dir> [--yes] [--as <id>]   install a shared rice (--as: update that one)
  ricekit.py stage   <source> <stage dir> <rices dir> [<id>]    fetch it, say what it holds (JSON: Make a rice)
  ricekit.py install-staged <stage dir> <rices dir> [<label>]   then install it, once accepted
  ricekit.py export  <rice dir> <folder>    copy a rice to a folder of its own (e.g. a GitHub repo clone)
  ricekit.py shot    <rice dir>             screenshot of the desktop -> preview.jpg
  ricekit.py bundle  <rice dir>             context to paste in an AI chat (rice ask)
  ricekit.py take    <rice dir> <backup dir> [file|--undo]   write the files of an AI answer (rice take)
  ricekit.py gallery [--check]              README gallery from rices/*/rice.toml
  ricekit.py connect <distro> <user> <server> <config>...   add the MCP server to Claude Desktop
  ricekit.py connect --print <distro> <user> <server>       its entry for any MCP client
  ricekit.py connect --status <distro> <config>...          absent / not-connected / connected

A rice is a folder:
  rice.toml     required — description and settings (see docs/RICES.md)
  preview.jpg   required — what it looks like (or preview.png / preview.webp)
  assets/       optional — wallpapers, configs… (small files only)
  apply.sh      optional — extra steps in bash, run after the settings of rice.toml
  README.md     optional
"""
import contextlib, hashlib, io, json, os, re, shlex, shutil, subprocess, sys, tarfile, tempfile, time, unicodedata, urllib.request, zipfile

try:
    import tomllib
except ModuleNotFoundError:  # Python < 3.11
    sys.exit("ricekit needs Python 3.11 or newer (Arch has it).")

# The look engine is the Box's (box/desktop/look/lookkit.py, decision 0017 step 4): rice.toml ->
# the files the protected base loads. Shared here so a rice is read and applied the same way.
_LOOK = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "box", "desktop", "look")
sys.path.insert(0, _LOOK)
from lookkit import load, engine_of, env, full_write  # noqa: E402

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
# engine = "full" marks a Nakaniwa rice; without it, a rice is a LARP Lite one (set aside in legacy/lite,
# decision 0017): checked as an error, never applied
LITE_RICE = ("engine = \"full\" is missing: this is a LARP Lite rice (set aside, legacy/lite). "
             "A Nakaniwa rice starts from: rice new <name> --like base")
LITE_LOOK = {"title_font", "workspaces", "buttons"}
COLOR_RE = re.compile(r"^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$")
# [hyprland]: key -> (kind, bounds or choices)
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
# Components whose configuration is a folder of the rice: at least one of these files
FULL_CONF = {"waybar": ("config.jsonc", "config"), "quickshell": ("shell.qml",)}
KNOWN_LOOK = {"gtk_theme", "icon_theme", "cursor_theme", "font", "mono_font"}
KNOWN_TERM = {"font", "foreground", "background", "cursor", "palette", "opacity"}
KNOWN_WIN = {"bar", "text", "accent"}
IMAGE_EXT = (".jpg", ".jpeg", ".png", ".webp")
MEDIA_EXT = IMAGE_EXT + (".svg", ".gif", ".ttf", ".otf")     # files someone made: [[credits]]
LICENSES = {"MIT", "Apache-2.0", "GPL-2.0", "GPL-3.0", "GPL-3.0-or-later", "LGPL-3.0", "BSD-2-Clause",
            "BSD-3-Clause", "MPL-2.0", "CC0-1.0", "CC-BY-4.0", "OFL-1.1", "CC-BY-SA-4.0", "Unlicense", "ISC"}


def die(msg, code=1):
    print(msg, file=sys.stderr)
    sys.exit(code)


# This file lives in extensions/ricing/; the Nakaniwa root (repository or installed copy) is two up.
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
# The components a rice can require belong to the Box's look engine
COMPONENTS = os.path.join(_LOOK, "components")


def preview_of(rdir):
    for p in PREVIEWS:
        if os.path.isfile(os.path.join(rdir, p)):
            return p
    return None


def image_size(path):
    """(width, height) of a PNG / JPEG / WebP file, from its header; None if unknown."""
    try:
        with open(path, "rb") as f:
            head = f.read(1 << 20)       # a photo's size comes after its EXIF data and color profile
        if head[:8] == b"\x89PNG\r\n\x1a\n":
            return int.from_bytes(head[16:20], "big"), int.from_bytes(head[20:24], "big")
        if head[:4] == b"RIFF" and head[8:12] == b"WEBP":
            if head[12:16] == b"VP8X":
                return 1 + int.from_bytes(head[24:27], "little"), 1 + int.from_bytes(head[27:30], "little")
            if head[12:16] == b"VP8 ":
                return int.from_bytes(head[26:28], "little") & 0x3fff, int.from_bytes(head[28:30], "little") & 0x3fff
            if head[12:16] == b"VP8L":
                bits = int.from_bytes(head[21:25], "little")
                return 1 + (bits & 0x3fff), 1 + (bits >> 14 & 0x3fff)
        if head[:2] == b"\xff\xd8":
            k = 2
            while k + 9 < len(head):
                if head[k] != 0xFF:
                    k += 1; continue
                mk, ln = head[k + 1], int.from_bytes(head[k + 2:k + 4], "big")
                if 0xC0 <= mk <= 0xCF and mk not in (0xC4, 0xC8, 0xCC):
                    return int.from_bytes(head[k + 7:k + 9], "big"), int.from_bytes(head[k + 5:k + 7], "big")
                k += 2 + ln
    except OSError:
        pass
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
    "backdrop-filter": "remove it (blur comes from Hyprland, not CSS)", "text-transform": "write the text in capitals",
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
            E(f"eww.yuck includes {inc}, which does not exist")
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
            E(f"eww.scss imports \"{imp}\", which does not exist")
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
    """[hyprland] settings and assets/hypr/rice.lua."""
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
            E(f"[hyprland] {k}: the command to run, e.g. \"ghostty\" or \"rofi -show drun\"")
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
            E("assets/hypr/rice.lua: hl.monitor is Nakaniwa's (the screen follows the Nakaniwa window): remove it")
        if re.search(r"\bkb_layout\b", code):
            W("assets/hypr/rice.lua: the keyboard layout is the user's setting, not the rice's: remove kb_layout")
        if re.search(r"naka-(autofit|bridge|clipboard)", code):
            E("assets/hypr/rice.lua: Nakaniwa's helpers are started by Nakaniwa: do not start or stop them")
    for other in ("hyprland.lua", "hyprland.conf"):
        if os.path.isfile(os.path.join(rdir, "assets", "hypr", other)):
            W(f"assets/hypr/{other} is not loaded: Nakaniwa loads assets/hypr/rice.lua (its base keeps the "
              "window size, clipboard and shortcuts working)")


def rice_id(rdir):
    """Its id, also when its rice.toml cannot be read (the folder's name)."""
    try:
        return load(rdir)["id"]
    except (OSError, ValueError):
        return os.path.basename(os.path.abspath(rdir))


def uncredited(media, credits):
    """The images and fonts of a rice that no [[credits]] names: `what` holds a file's path or name, or
    its folder (assets/icons). With one file and one block, any words do ("My wallpaper")."""
    whats = [str(c.get("what", "")).lower() for c in credits if isinstance(c, dict)]
    if len(media) == 1 and whats:
        return []
    def named(rel):
        low = rel.lower(); base = os.path.basename(low); stem = os.path.splitext(base)[0]
        names = [base] + ([stem] if len(stem) > 3 else [])
        d = os.path.dirname(low)
        while "/" in d:                       # assets/icons/apps, then assets/icons (not assets alone)
            names.append(d); d = os.path.dirname(d)
        # the folder itself, not the path of another file in it (assets/icons, not assets/icons/a.svg)
        return any(re.search(r"(?<![\w-])" + re.escape(n) + r"(?!/?[\w-])", w) for n in names for w in whats)
    return [m for m in media if not named(m)]


def check(rdir, quiet=False, draft=False, share=False):
    """share: the author's last check before sharing (rice check without --draft, the CI): a file
    without credits is then an error; a rice already shared is not refused for it."""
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
        E(f"rice.toml cannot be read: {e}")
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

    if engine_of(d) != "full":
        E(LITE_RICE if "engine" not in d else f"engine = \"full\" is required, not '{engine_of(d)}'")
    look = d.get("look", {})
    for k in look:
        if k in LITE_LOOK:
            W(f"[look] {k} was a LARP Lite setting: ignored (use [hyprland] and the bar's config)")
        elif k not in KNOWN_LOOK:
            W(f"[look] unknown key '{k}'")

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

    comps = sorted(f[:-3] for f in os.listdir(COMPONENTS) if f.endswith(".sh")) if os.path.isdir(COMPONENTS) else []
    req = d.get("requires", [])
    if not isinstance(req, list) or any(r not in comps for r in req):
        E(f"requires: list of components among {', '.join(comps)} (see {os.path.relpath(COMPONENTS, ROOT)}/README.md)")
        req = [r for r in req if r in comps] if isinstance(req, list) else []
    for c, names in FULL_CONF.items():
        if c in req and not any(os.path.isfile(os.path.join(rdir, "assets", c, n)) for n in names):
            E(f"requires {c}: its configuration goes in assets/{c}/ ({' or '.join(names)})")
    notif = [c for c in ("mako", "swaync", "dunst") if c in req]
    if len(notif) > 1:
        W(f"requires: {' and '.join(notif)} are all notification daemons: keep one")
    check_hyprland(rdir, d, E, W)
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
        if k == "apt":
            E("[packages] apt was LARP Lite's (Ubuntu): Nakaniwa runs Arch Linux, use pacman = [...] (official Arch packages)")
        elif k != "pacman":
            W(f"[packages] unknown key '{k}' (pacman = [...], official Arch packages)")
    pac = pk.get("pacman", [])
    if not isinstance(pac, list) or not all(isinstance(x, str) and re.match(r"^[a-z0-9@_+][a-z0-9@._+-]*$", x) for x in pac):
        E("[packages] pacman: list of Arch package names")
    elif miss := _pacman_missing(pac):       # (a shared rice installs without them, and says so)
        (E if share or draft else W)("[packages] pacman: not in Arch's official repositories: " + ", ".join(miss)
                                     + " (pacman -Ss <word> finds the right name)")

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
    if not isinstance(credits, list) or not all(isinstance(c, dict) for c in credits):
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
    total, media = 0, []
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
            if rel.startswith("assets") and ext in MEDIA_EXT:
                media.append(rel)
    if total > MAX_RICE_BYTES:
        E(f"rice is {total // 1024 // 1024} MB, max {MAX_RICE_BYTES // 1024 // 1024} MB (use [[download]] for big files)")
    left = sorted(uncredited(media, credits))
    if left:
        shown = ", ".join(left[:5]) + (f"… ({len(left)} files)" if len(left) > 5 else "")
        (E if share or not credits else W)(f"no [[credits]] for {shown}: a block each (what = its path or its folder, "
                                           "author, license, source)")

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
            print(f"   x {visible(e)}")
        for w in warns:
            print(f"   ! {visible(w)}")
    return not errs


# ---------------------------------------------------------------------------------------------
# apply helpers
# ---------------------------------------------------------------------------------------------
def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def fetch(rdir, dest_root):
    """Downloads [[download]] files (cached by sha256), checks them, extracts archives under dest_root."""
    d = load(rdir)
    cache = os.path.expanduser("~/.cache/nakaniwa/downloads"); os.makedirs(cache, exist_ok=True)
    for dl in d.get("download", []):
        url, want = dl["url"], dl["sha256"]
        cached = os.path.join(cache, want)
        if not (os.path.isfile(cached) and sha256(cached) == want):
            print(f"    downloading {url}")
            tmp = cached + ".part"
            req = urllib.request.Request(url, headers={"User-Agent": "nakaniwa-rice"})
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
def visible(s):
    """Text of someone else's rice, safe to print: a terminal obeys escape sequences and carriage returns,
    and right-to-left marks reorder a line, so any of them can hide code from the person reading it."""
    ok = lambda c: c in "\n\t" or ((c.isprintable() or unicodedata.category(c) in ("Co", "Zs")) and not HIDDEN_RE.match(c))
    return "".join(c if ok(c) else f"\\x{ord(c):02x}" for c in str(s))


HIDDEN_RE = re.compile("[\u200b\u200c\u200e\u200f\u202a-\u202e\u2060-\u2069\ufeff]")
COMMENT = {".sh": "#", ".py": "#", "": "#", ".conf": "#", ".lua": "--", ".qml": "//"}
# Lines worth reading before installing a rice (a help for the reader, not a proof that the rest is safe)
RISKS = (
    (re.compile(r"\b(curl|wget|aria2c|nc|ncat|socat)\b|urllib|XMLHttpRequest|/dev/(tcp|udp)/"), "network"),
    (re.compile(r"\b(sudo|pkexec|doas)\b"), "administrator rights"),
    (re.compile(r"os\.execute|io\.popen|\bloadstring\b|\bhl\.[\w.]*exec\w*"), "Hyprland's Lua runs a command"),
    (re.compile(r"\brm\s+-\w*[rf]|os\.remove|shutil\.rmtree"), "deletes files"),
    (re.compile(r"\beval\b|base64\s+(-d|--decode)|xxd\s+-r"), "code made while it runs"),
    (re.compile(r"\.ssh\b|\.gnupg|\.bashrc|\.bash_profile|\.profile\b|\.zshrc|crontab|systemctl"), "personal or startup files"),
    (re.compile(r"powershell|cmd\.exe|wsl\.exe|explorer\.exe|/mnt/[a-z]/", re.I), "Windows"),
)
RUNS_RE = re.compile(r"\b(exec|exec-if|exec-once|on-click[\w-]*|on-scroll[\w-]*|command|Exec)\b")


def code_of(rdir):
    """What a rice can run: ({kind: [files]}, [(file, line number, why, line)]). The files that are
    Nakaniwa's own (same content as in the base look) are listed, their lines are not."""
    base = os.path.join(os.path.dirname(os.path.dirname(_LOOK)), "desktop", "base")
    kinds, flags = {}, []
    for root, dirs, names in os.walk(rdir):
        dirs[:] = sorted(x for x in dirs if x != ".git")
        for f in sorted(names):
            fp = os.path.join(root, f); rel = os.path.relpath(fp, rdir); ext = os.path.splitext(f)[1].lower()
            if ext in (".md", ".txt", ".ttf", ".otf", ".gif") + IMAGE_EXT or rel == "rice.toml" or os.path.getsize(fp) > MAX_FILE_BYTES:
                continue
            text = open(fp, encoding="utf-8", errors="replace", newline="").read()
            if rel == "apply.sh":
                kind = "apply.sh"
            elif rel.startswith("assets/hypr/") and ext == ".lua":
                kind = "hyprland"
            elif ext == ".qml":
                kind = "quickshell"
            elif ext in (".sh", ".py", ".lua", ".yuck") or text.startswith("#!"):
                kind = "scripts"
            elif RUNS_RE.search(text):
                kind = "configs"
            else:
                kind = None
            code = [(n, l) for n, l in enumerate(text.split("\n"), 1)
                    if l.strip() and not (ext in COMMENT and l.lstrip().startswith(COMMENT[ext]) and "\r" not in l.rstrip("\r"))]
            if kind == "apply.sh" and not code:
                continue          # only comments: it runs nothing
            if kind:
                kinds.setdefault(kind, []).append(rel)
            own = os.path.join(base, rel)
            if os.path.isfile(own) and open(own, encoding="utf-8", errors="replace", newline="").read() == text:
                continue
            for n, l in code:
                why = [w for r, w in RISKS if r.search(l)] if kind else []
                if visible(l.rstrip("\r")) != l.rstrip("\r"):
                    why.append("hidden characters")
                if why:
                    flags.append((rel, n, ", ".join(why), visible(l.strip())[:160]))
    return kinds, flags


KINDS = {"apply.sh": "apply.sh, each time the rice is applied (sudo may be asked)",
         "hyprland": "Lua inside Hyprland, while the rice is on", "quickshell": "Quickshell (the desktop's panels)",
         "scripts": "scripts", "configs": "settings that start commands"}


def show_code(rdir, limit=40):
    kinds, flags = code_of(rdir)
    if not kinds:
        print("It runs no code of its own.")
        return
    print("It runs code, with your rights:")
    for k, label in KINDS.items():
        if k in kinds:
            fs = kinds[k]
            print(f"  {label}: " + visible(", ".join(fs[:6])) + (f"… ({len(fs)} files)" if len(fs) > 6 else ""))
    if flags:
        print("Lines to read before you accept:")
        for rel, n, why, line in flags[:limit]:
            print(f"  {visible(rel)}:{n}  [{why}]\n      {line}")
        if len(flags) > limit:
            print(f"  … and {len(flags) - limit} more")
    print("This list helps, it does not prove the rest is safe: only install rices from people you trust.")


def info(rdir, out=sys.stdout):
    d = load(rdir)
    p = lambda s="": print(visible(s), file=out)
    p(f"{d.get('name', d['id'])}  ({d['id']} {d.get('version', '')})  by {d.get('author', '?')}")
    p(f"  {d.get('description', '')}")
    if d.get("tags"):
        p(f"  tags: {', '.join(d['tags'])}")
    p(f"  license: {d.get('license', '?')}" + (f"  ·  {d['homepage']}" if d.get("homepage") else ""))
    if engine_of(d) != "full":
        p("  for: LARP Lite (set aside, legacy/lite): the rice command does not apply it")
    if d.get("eww", {}).get("open"):
        p(f"  eww windows: {', '.join(d['eww']['open'])}")
    pkgs = d.get("packages", {}).get("pacman", [])
    p(f"  installs packages: {' '.join(pkgs) if pkgs else 'none'}")
    if d.get("requires"):
        p(f"  components: {' '.join(d['requires'])}" + (" (eww is built from source the first time, ~5 min)" if "eww" in d["requires"] else ""))
    for dl in d.get("download", []):
        p(f"  downloads: {dl['url']}  ({dl.get('license', '?')})")
    kinds = code_of(rdir)[0]
    n = sum(len(v) for v in kinds.values())
    p(f"  runs code: {str(n) + ' file' + ('s' if n > 1 else '') + ' (' + ', '.join(k for k in KINDS if k in kinds) + ')' if n else 'none'}")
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
    r = subprocess.run(["git", "-c", "credential.helper=", "-c", f"credential.helper=!{shlex.quote(gcm)}",
                        "-c", "credential.https://github.com.useHttpPath=false"] + cmd,
                       env=dict(os.environ, GIT_TERMINAL_PROMPT="0"))
    if r.returncode:
        shutil.rmtree(dest, ignore_errors=True)
    return r.returncode == 0


def local_path(src):
    """C:\\Users\\me\\rice (as Windows copies it, quotes included) -> /mnt/c/Users/me/rice; ~ expanded."""
    src = src.strip().strip('"')
    m = re.match(r"^([A-Za-z]):[\\/](.*)$", src)
    return f"/mnt/{m.group(1).lower()}/" + m.group(2).replace("\\", "/") if m else os.path.expanduser(src)


def resolve_source(src, work):
    """GitHub URL / owner/repo[/path] / local folder (Linux or C:\\…) -> folders containing rice.toml."""
    if os.path.isdir(local_path(src)):
        base = os.path.abspath(local_path(src)); sub = ""
    elif re.match(r"^([A-Za-z]:|[/~.\\])", src):
        die(f"No such folder: {src}")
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
    if len(found) > 1:      # a repository of rices: not its templates, nor what is not a Nakaniwa rice
        def usable(f):
            try:
                d = tomllib.load(open(os.path.join(f, "rice.toml"), "rb"))
            except (OSError, ValueError):
                return False
            return engine_of(d) == "full" and bool(ID_RE.match(str(d.get("id", ""))))
        found = [f for f in found if usable(f)] or found
    return found


VERSIONS = "~/.local/share/nakaniwa-rices/versions"     # the copies Make a rice keeps, and restores


def same_source(a, b):
    """owner/repo, its https link and its .git link are one source; folders are compared as paths."""
    def key(x):
        x = x.strip()
        if os.path.isdir(local_path(x)):
            return os.path.realpath(local_path(x))
        return re.sub(r"(\.git)?/?$", "", re.sub(r"^https://github\.com/", "", x)).lower()
    return key(a) == key(b)


def place(rices_dir, rid, origin, name=None):
    """Where an installed rice goes: (id, replaces). Only a rice installed from the same source is
    replaced (an update); any other one of that name is the user's, so the new one gets a free name."""
    def installed_from_there(i):
        try:
            return same_source(open(os.path.join(rices_dir, i, ".source")).read(), origin) \
                and not os.path.exists(os.path.join(rices_dir, i, ".git"))
        except OSError:
            return False
    if name:          # rice update <name>
        return name, True
    if not os.path.exists(os.path.join(rices_dir, rid)):
        return rid, False
    ids = [rid] + [f"{rid[:28]}-{n}" for n in range(2, 100)]
    for i in ids:
        if installed_from_there(i):
            return i, True
    return next(i for i in ids if not os.path.exists(os.path.join(rices_dir, i))), False


def keep_version(dst, label):
    """A copy of a rice before it is replaced, among its versions in Make a rice."""
    d = os.path.join(os.path.expanduser(VERSIONS), os.path.basename(dst)); os.makedirs(d, exist_ok=True)
    f = os.path.join(d, time.strftime("%Y%m%d-%H%M%S") + ".tar.gz")
    with tarfile.open(f, "w:gz") as t:
        for n in sorted(os.listdir(dst)):
            if n not in (".git", ".source", ".from"):
                t.add(os.path.join(dst, n), arcname="./" + n)
    with open(f + ".label", "w", encoding="utf-8") as o:
        o.write(label + "\n")


def put(rdir, rices_dir, origin, name=None, label="Before the update"):
    """Copy a checked rice into the user's rices. Returns (id, replaced)."""
    rid = load(rdir)["id"]
    new, replaces = place(rices_dir, rid, origin, name)
    dst = os.path.join(rices_dir, new)
    if os.path.realpath(rdir) == os.path.realpath(dst):
        die(f"'{rid}' is already this folder: nothing to install. Apply it with: rice apply {rid}")
    if replaces and os.path.exists(os.path.join(dst, ".git")):
        die(f"'{new}' has its own git repository: not replaced (move that folder first).")
    os.makedirs(rices_dir, exist_ok=True)
    # Copy first, then swap: the old version is only removed once the new one is complete
    tmp = dst + ".new"
    shutil.rmtree(tmp, ignore_errors=True)
    # .from / .source are this PC's own notes: never the ones of the author
    shutil.copytree(rdir, tmp, ignore=lambda d, names: [n for n in names if n == ".git" or (d == rdir and n in (".from", ".source"))])
    if new != rid:
        t = os.path.join(tmp, "rice.toml")
        text = open(t, encoding="utf-8").read()
        open(t, "w", encoding="utf-8").write(re.sub(r"(?m)^(\s*id\s*=\s*)([\"']).*?\2", lambda m: f'{m.group(1)}"{new}"', text, count=1))
        if load(tmp)["id"] != new:
            shutil.rmtree(tmp); die(f"The id of '{rid}' could not be changed to '{new}': not installed.")
    with open(os.path.join(tmp, ".source"), "w") as f:
        f.write(origin + "\n")
    if replaces and os.path.exists(dst):
        keep_version(dst, label)
        shutil.rmtree(dst)
    os.rename(tmp, dst)
    return new, replaces


def origin_of(src):
    # A local folder is remembered as an absolute path, so "rice update" works from anywhere
    return os.path.abspath(local_path(src)) if os.path.isdir(local_path(src)) else src.strip()


def install(src, rices_dir, yes=False, name=None):
    work = tempfile.mkdtemp(prefix="rice-")
    try:
        found = resolve_source(src, work)
        if name and len(found) > 1:      # an update: the rice it was, in a repository of several
            found = [f for f in found if load(f)["id"] == name] or found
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
        if engine_of(load(rdir)) != "full":
            die(f"'{rid}' is a LARP Lite rice (set aside, legacy/lite): not installed.")
        print()
        if not check(rdir):
            die("\nThis rice does not pass the checks: not installed.")
        print(); info(rdir); print()
        show_code(rdir)
        new, replaces = place(rices_dir, rid, origin_of(src), name)
        if new != rid and not replaces:
            print(f"\nYou already have a rice called '{rid}': it stays as it is, this one is installed as '{new}'.")
        elif replaces:
            print(f"\nIt replaces '{new}', installed from the same place (your copy is kept in its versions, in Make a rice).")
        if not yes:
            if input(f"Install rice '{new}'? Only install rices from people you trust. (y/N) ").strip().lower() != "y":
                die("Cancelled.", 0)
        new, _ = put(rdir, rices_dir, origin_of(src), name)
        print(f"Installed: {os.path.join(rices_dir, new)}\nApply it with: rice apply {new}")
    finally:
        shutil.rmtree(work, ignore_errors=True)


def stage(src, stage_dir, rices_dir, pick=None):
    """The first half of an install in Make a rice, which has no terminal to ask in: fetch and check
    the rice in stage_dir, and print as JSON what the window shows before the user accepts."""
    shutil.rmtree(stage_dir, ignore_errors=True); os.makedirs(stage_dir)
    buf, out = io.StringIO(), {}
    try:
        with contextlib.redirect_stdout(buf), contextlib.redirect_stderr(buf):
            work = os.path.join(stage_dir, "src"); os.makedirs(work)
            found = resolve_source(src, work)
            if pick:
                found = [f for f in found if load(f)["id"] == pick] or found
            if len(found) > 1:
                out = {"choices": [{"id": load(f)["id"], "name": visible(load(f).get("name", ""))} for f in found]}
            else:
                rdir = found[0]; d = load(rdir); rid = d["id"]
                if engine_of(d) != "full":
                    die(f"'{rid}' is a LARP Lite rice (set aside): not installed.")
                if not check(rdir, quiet=True):
                    die("This rice does not pass the checks: not installed.")
                keep = os.path.join(stage_dir, "rice")      # what is accepted is what is installed
                shutil.copytree(rdir, keep, ignore=shutil.ignore_patterns(".git", ".source", ".from"))
                with open(os.path.join(stage_dir, "origin"), "w") as f:
                    f.write(origin_of(src))
                kinds, flags = code_of(keep)
                new, replaces = place(rices_dir, rid, origin_of(src))
                out = {"id": rid, "as": new, "replaces": replaces, "folder": keep,
                       "packages": [visible(x) for x in d.get("packages", {}).get("pacman", [])],
                       "requires": d.get("requires", []), "downloads": [visible(x["url"]) for x in d.get("download", [])],
                       "code": [{"kind": k, "files": [visible(x) for x in kinds[k]]} for k in KINDS if k in kinds],
                       "flags": [{"file": visible(a), "line": n, "why": w, "text": t} for a, n, w, t in flags],
                       **{k: visible(d.get(k, "")) for k in ("name", "author", "version", "license", "description")}}
    except SystemExit:
        out = {"error": visible(buf.getvalue()).strip() or "It could not be read."}
    except Exception as e:      # an unreadable rice.toml, a disk error…: said in the window, not a traceback
        out = {"error": visible(f"{buf.getvalue()}\n{e}").strip()}
    print(json.dumps(out))


def install_staged(stage_dir, rices_dir, label="Before the update"):
    """The second half: the user accepted. Prints the id it got."""
    rdir = os.path.join(stage_dir, "rice")
    if not os.path.isfile(os.path.join(rdir, "rice.toml")):
        die("Nothing to install.")
    new, _ = put(rdir, rices_dir, open(os.path.join(stage_dir, "origin")).read(), label=label)
    shutil.rmtree(stage_dir, ignore_errors=True)
    print(new)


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
            f.write("# Nakaniwa rice\n.source\n.from\n*.part\n*~\n")
    repo = github_of(dst)
    src = repo or "<your-github-name>/<this-repo>"
    readme = os.path.join(dst, "README.md")
    if not os.path.exists(readme):
        name = d.get("name", rid)
        with open(readme, "w", encoding="utf-8") as f:
            f.write(f"# {name}\n\n{d.get('description', '')}\n\n![{name}](preview.jpg)\n\n"
                    f"A rice for [Nakaniwa](https://github.com/petishorus/nakaniwa), by {d.get('author', '?')}.\n\n"
                    f"## Install\n\nIn a terminal of Nakaniwa:\n\n```bash\nrice install {src}\nrice apply {rid}\n```\n\n"
                    f"Update later with `rice update {rid}`. Private repository: you need access to it, and to be "
                    f"signed in to GitHub in Git for Windows.\n")
    print(f"Exported '{rid}' to {dst}")
    print(f"  Work there from now on, shown live with:  rice dev {rid} --from {dst}")
    if repo:
        print(f"  Share: commit and push that folder (git or GitHub Desktop). Others: rice install {repo}")
    else:
        print("  Share: make that folder a GitHub repository (public or private) and push it;")
        print("  others then run: rice install <your-github-name>/<repo>   (see docs/RICES.md)")


def shot(rdir):
    """Screenshot of the Hyprland desktop (grim) as a light preview.jpg (1600 px wide)."""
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


def gallery(repo, check_only=False):
    rices_dir = os.path.join(repo, "rices")
    rows = []
    for n in sorted(os.listdir(rices_dir)):
        rdir = os.path.join(rices_dir, n)
        if n.startswith("_") or not os.path.isfile(os.path.join(rdir, "rice.toml")):
            continue
        d = load(rdir); pv = preview_of(rdir)
        if engine_of(d) != "full":      # a LARP Lite rice (set aside): not in the gallery
            continue
        img = f'<img src="rices/{n}/{pv}" width="360" alt="{d.get("name", n)}">' if pv else ""
        cmd = "default look" if n == "base" else f"<code>rice apply {n}</code>"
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
# Text too, but long (Quickshell's panels, shaders): a chat's first message names them, it asks for the ones it needs
SOURCE_EXT = {".qml", ".glsl", ".frag"}
TEXT_EXT = {".toml", ".md", ".txt", ".sh", ".py", ".css", ".conf", ".ini", ".json", ".jsonc", ".xml", ".rc",
            ".theme", ".rasi", ".yuck", ".scss", ".lua", ".desktop", ".svg", ".yml", ".yaml", ".kdl", ""} | SOURCE_EXT
BUNDLE_BUDGET = 90 * 1024        # file contents sent by `rice ask` (the rest is listed: ask for it by name)
TAKE_MAX = 256 * 1024
# Markers survive what chat apps do to them when copied: \= escapes, **bold**, # headings, `code`,
# non-breaking spaces, any number of = signs
_M = r"^[\s>#*_`]*(?:\\?=){2,}\s*"
FILE_RE = re.compile(_M + r"FILE\s*:\s*`?(.+?)`?\s*(?:\\?=){2,}[\s*_`]*$", re.I)
DEL_RE = re.compile(_M + r"DELETE\s*:\s*`?(.+?)`?\s*(?:\\?=){2,}[\s*_`]*$", re.I)
END_RE = re.compile(_M + r"END\s+(?:FILE|EDIT)\s*(?:\\?=){2,}[\s*_`]*$", re.I)
EDIT_RE = re.compile(_M + r"EDIT\s*:\s*`?(.+?)`?\s*(?:\\?=){2,}[\s*_`]*$", re.I)
GET_RE = re.compile(_M + r"GET\s*:\s*`?(https://\S+?)`?\s*->\s*`?(assets/\S*?)`?\s*(?:\\?=){2,}[\s*_`]*$", re.I)
NEED_RE = re.compile(_M + r"NEED\s*:\s*`?(.+?)`?\s*(?:\\?=){2,}[\s*_`]*$", re.I)
SEARCH_RE = re.compile(r"^\s*<{5,}\s*SEARCH\s*$")
SPLIT_RE = re.compile(r"^\s*={5,}\s*$")
REPLACE_RE = re.compile(r"^\s*>{5,}\s*REPLACE\s*$")

ASK_RULES = """You are helping me make a rice (a complete look) for Nakaniwa: Hyprland 0.57 (Lua config, Wayland)
on Arch Linux in WSL, shown as a Windows app, with waybar, quickshell, eww (Wayland), rofi, fuzzel,
mako, swaync… The rice has engine = "full"; Nakaniwa keeps a protected base (screen size, clipboard,
keyboard, base shortcuts) and loads the rice's [hyprland] settings and assets/hypr/rice.lua.
You have NO access to my computer: what you need is in this message (rules, documentation, facts
about my system, recent logs, my rice's files) or one request away (below). You cannot see my
screen: ask me for a screenshot, I paste it.

HOW TO ANSWER — a Nakaniwa tool applies your answer as soon as I copy it, so follow this format exactly.
Put every block INSIDE A CODE BLOCK (three backticks) IN THE MESSAGE ITSELF: outside of one, the chat
app rewrites the text (indentation lost, backticks added) and the file breaks. Do NOT use artifacts,
canvas or any side panel (I copy the message, not the panel); if your app puts code there anyway,
keep the === lines inside it too.
- A new file, or a short one rewritten: its COMPLETE content (never "…rest unchanged…"):
=== FILE: assets/waybar/style.css ===
```
(full content of the file)
```
=== END FILE ===
- A change in an existing file (best for big files, and to keep your answer short): one or more
  SEARCH/REPLACE pairs. SEARCH is copied EXACTLY from the current file (a few whole lines, enough to
  be unique), REPLACE is what goes instead:
=== EDIT: assets/waybar/style.css ===
```
<<<<<<< SEARCH
    font-size: 13px;
=======
    font-size: 15px;
>>>>>>> REPLACE
```
=== END EDIT ===
- Delete a file, one line:  === DELETE: assets/old.txt ===
- You need something you do not have: one line each, then stop and wait (the tool copies the
  answer and I paste it to you):
    === NEED: assets/quickshell/Bar.qml ===   a file of my rice listed as "not sent"
    === NEED: guide ===                       the full Nakaniwa documentation
    === NEED: screenshot ===                  a screenshot of my desktop now
    === NEED: logs ===                        `rice check`, Hyprland errors, the bar's / widgets' logs
    === NEED: pacman papirus ===              official Arch packages matching words (no AUR)
    === NEED: sha https://… ===               the sha256 of a download, for [[download]]
- An image or a font from the web (a wallpaper, an avatar, an icon): give a DIRECT link to the file
  (not a web page) and where it goes; the tool downloads it (https, ≤ 4 MB) and checks it is one:
    === GET: https://example.org/sky.jpg -> assets/wallpapers/ ===
  Every such file needs [[credits]] in rice.toml (author, license, source). I can add my own images
  too: tell me the file name and folder to use.
- Paths are relative to the rice folder. Files you do not change: no block. Explanations go outside
  the blocks, short. You can write any text file of the rice: rice.toml, apply.sh,
  assets/hypr/rice.lua, waybar config.jsonc / style.css, quickshell .qml, rofi .rasi, mako / swaync /
  dunst configs, scripts (sh/py), README.md…
- When the tool finds a problem (lines starting with x: check errors, a SEARCH not found, an answer
  cut off), I paste its report to you: fix it. If your answer may be long, split it: a few files per
  answer, and say "(continued)" — I ask for the rest.
- The tool runs `rice check` after each answer and shows the change at once: do not ask me to run
  rice check, rice apply or rice dev. Ask me what I see, or for a screenshot.
- Sharing: when the rice is finished, give me the commands (rice shot, rice check, rice export, git).
- Work in small steps (one or two changes), then ask me what I see.
"""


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
    for c in ("Hyprland", "waybar", "qs", "eww", "rofi", "fuzzel", "wofi", "mako", "swaync", "dunst", "kitty", "foot",
              "ghostty", "swaybg", "grim", "hyprlock", "fastfetch"):
        if shutil.which(c) or os.path.exists(os.path.expanduser(f"~/.local/bin/{c}")):
            comps.append(c)
    facts.append("Installed tools: " + ", ".join(comps))
    return "\n".join(facts)


def _logs():
    out = []
    if shutil.which("hyprctl"):
        r = subprocess.run(["hyprctl", "configerrors"], capture_output=True, text=True)
        errs = r.stdout.strip()
        out.append("Hyprland config errors:\n" + (errs if errs and "no errors" not in errs.lower() else "(none)"))
        run = os.path.expanduser("~/.cache/nakaniwa/full")
        if os.path.isdir(run):
            for f in sorted(os.listdir(run)):
                if f.endswith(".log"):
                    lines = open(os.path.join(run, f), encoding="utf-8", errors="replace").read().splitlines()
                    bad = [l for l in lines if re.search(r"error|warn|fail|cannot|not found", l, re.I)]
                    if bad:
                        out.append(f"{f[:-4]} (rice program) log, problems:\n" + "\n".join(bad[-15:]))
    lg = os.path.expanduser("~/.cache/nakaniwa/rice.log")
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


def _guide():
    """The full Nakaniwa documentation for a chat (what `=== NEED: guide ===` sends)."""
    out = [re.split(r"\n## (?=Sharing your rice)", _doc("docs/RICES.md"))[0],
           "Components (requires = [...]):\n" + _doc("box/desktop/look/components/README.md")]
    for ex in ("box/desktop/base/rice.toml", "box/desktop/base/assets/hypr/rice.lua"):
        out.append(f"EXAMPLE — the default look of Nakaniwa, {ex}:\n" + _doc(ex))
    out.append("apply.sh helpers (from extensions/ricing/lib.sh): autostart <name> <command> (a program started "
               "with the desktop), set_wallpaper <image|folder> [minutes], shell_rc <<'EOF' … EOF (prompt), "
               "link_config <component> \"$HERE\", managed <path>, pacman_install <pkg…>, say, warn; "
               "variables $HERE (rice folder), $CFG (~/.config), $BIN (~/.local/bin), $RICE_DATA, $FULL.")
    return "\n\n".join(out)


def _short_guide():
    """What a chat needs to start (the rest: === NEED: guide ===): the notes for AI assistants
    without their agent-only parts, the recipes and the components."""
    notes = _doc("rices/_template-full/AGENTS.md")
    notes = notes[notes.find("## Files"):] if "## Files" in notes else notes
    return ("=== SHORT GUIDE (the full documentation: === NEED: guide ===) ===\n" + notes.strip() + "\n\n"
            + _doc("rices/_template-full/RECIPES.md").strip() + "\n\nComponents (requires = [...]):\n"
            + _doc("box/desktop/look/components/README.md").strip())


def bundle(rdir, mode="full", extra=(), idea="", history=""):
    """The message for a chat. mode: full (everything), compact (short guide, rice.toml and the
    Hyprland file; other files listed, sent on request), update (the current state, same chat)."""
    rid = rice_id(rdir)      # also when rice.toml is broken: that is when the AI must see it
    if extra:   # rice ask <id> --file <path>…, or === NEED: … ===: only those
        out = []
        for rel in extra:
            fp = os.path.join(rdir, rel)
            low = rel.lower()
            if low in ("guide", "documentation", "docs"):
                out.append("=== FULL Nakaniwa DOCUMENTATION ===\n" + _guide())
            elif low in ("logs", "log", "errors", "check"):
                buf = __import__("io").StringIO()
                with __import__("contextlib").redirect_stdout(buf):
                    check(rdir, draft=True)
                out.append("=== `rice check` ===\n" + buf.getvalue().strip() + "\n\n=== RECENT LOGS ===\n" + _logs())
            elif low.startswith("pacman "):
                words = rel.split()[1:][:4]
                r = subprocess.run(["pacman", "-Ss", *words], capture_output=True, text=True) if shutil.which("pacman") else None
                found = "\n".join((r.stdout if r else "").splitlines()[:60]) or "(nothing found)"
                out.append(f"=== pacman -Ss {' '.join(words)} (official Arch packages) ===\n" + found)
            elif low.startswith("sha "):
                url = rel.split(None, 1)[1].strip()
                try:
                    import hashlib as _h
                    h = _h.sha256()
                    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "nakaniwa"}), timeout=60) as r:
                        for chunk in iter(lambda: r.read(1 << 16), b""):
                            h.update(chunk)
                    out.append(f"=== sha256 of {url} ===\n{h.hexdigest()}")
                except Exception as e:
                    out.append(f"=== sha256 of {url} ===\ncould not download it: {e}")
            elif os.path.isfile(fp):
                out.append(f"=== FILE: {rel} ===\n" + open(fp, encoding="utf-8", errors="replace").read().rstrip("\n")
                           + "\n=== END FILE ===")
            else:
                out.append(f"({rel}: no such file in the rice)")
        print("Here are the files you asked for (current content):\n\n" + "\n\n".join(out)); return
    out = []
    if mode in ("full", "compact"):
        out.append(ASK_RULES.replace("<id>", rid))
        if mode == "full":
            out.append("=== DOCUMENTATION (read it once; reference for everything below) ===")
            out.append(_guide())
            out.append(_doc("rices/_template-full/RECIPES.md"))
        else:
            out.append(_short_guide())
        out.append("=== FACTS ABOUT MY SYSTEM ===\n" + _sysfacts())
    else:
        out.append(f"Update for the rice '{rid}' (same rules and format as before: FILE, EDIT, DELETE and "
                   "NEED blocks inside code blocks). Current state:")
    out.append("=== RECENT LOGS ===\n" + _logs())
    files, listed, used = [], [], 0
    budget = BUNDLE_BUDGET if mode != "compact" else 12 * 1024
    for root, dirs, names in os.walk(rdir):
        dirs[:] = sorted(x for x in dirs if x != ".git")
        for f in sorted(names):
            fp = os.path.join(root, f); rel = os.path.relpath(fp, rdir)
            ext = os.path.splitext(f)[1].lower(); size = os.path.getsize(fp)
            first = rel in ("rice.toml", "assets/hypr/rice.lua", "apply.sh")   # always sent
            if rel in ("AGENTS.md", "CLAUDE.md", "RECIPES.md") or f.startswith(".") or ext not in TEXT_EXT - SOURCE_EXT or size > 60000 \
                    or (not first and used + size > budget):
                note = ", not sent: === NEED: " + rel + " ===" if ext in TEXT_EXT and rel not in ('AGENTS.md', 'CLAUDE.md', 'RECIPES.md') else ""
                wh = image_size(fp) if ext in IMAGE_EXT else None
                fam = font_family(fp)
                listed.append(f"  {rel}  ({size // 1024 or 1} KB{f', {wh[0]}×{wh[1]}' if wh else ''}{f', font family: {fam}' if fam else ''}{note})")
                continue
            used += size
            files.append(f"=== FILE: {rel} ===\n" + open(fp, encoding="utf-8", errors="replace").read().rstrip("\n")
                         + "\n=== END FILE ===")
    out.append(f"=== MY RICE '{rid}' ===\nOther files (not shown here; ask for the text ones you need):\n" + ("\n".join(listed) or "  (none)"))
    out += files
    import io, contextlib
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        check(rdir, draft=True)
    out.append("=== CURRENT `rice check` RESULT ===\n" + buf.getvalue().strip())
    if history.strip():   # rice chat, key n: the new chat goes on from an earlier one
        out.append("=== WHAT WE DID SO FAR (in an earlier chat; the files above are the result) ===\n"
                   + history.strip())
    out.append("=== WHAT I WANT NOW ===\n" + (idea.strip() or
               ("Ask me, in one short question, what to change next." if history.strip() else
                "Ask me, in one short question, what I want (a feeling, colors, an image I like).")))
    if os.environ.get("RICE_LANG", "").lower().startswith("fr"):    # rice chat --fr, or Windows in French
        out.append("Talk to me in French, short and simple (I am new to Linux): one thing to do at a time. "
                   "Keep the === lines, file contents and code in English.")
    print("\n\n".join(out))


def _pacman_missing(names):
    """The names pacman does not know (packages, groups, what a package provides); [] without pacman."""
    if not names or not shutil.which("pacman"):
        return []
    known = lambda *n: subprocess.run(["pacman", "-Spdd", "--print-format", "%n", "--", *n], capture_output=True).returncode == 0
    return [] if known(*names) else [n for n in names if not known(n)]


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
    if re.search(r"^\s*\^\s*\*\s*\{|@import", t, re.M): return "assets/eww/eww.scss"
    if re.search(r"^schema\s*=", t, re.M): return "rice.toml"
    if t.startswith("#!") and "bash" in t.split("\n")[0]: return "apply.sh"
    return None


def parse_edits(lines):
    """SEARCH/REPLACE pairs of an EDIT block -> [(search, replace)], or None if malformed."""
    pairs, state, se, re_ = [], None, [], []
    for ln in lines:
        if SEARCH_RE.match(ln) and state is None:
            state, se, re_ = "s", [], []
        elif SPLIT_RE.match(ln) and state == "s":
            state = "r"
        elif REPLACE_RE.match(ln) and state == "r":
            pairs.append(("\n".join(se), "\n".join(re_))); state = None
        elif state == "s":
            se.append(ln)
        elif state == "r":
            re_.append(ln)
    return pairs if pairs and state is None else None


def apply_edits(content, pairs):
    """Apply SEARCH/REPLACE pairs; exact first, then ignoring trailing spaces and indentation.
    Returns (new content, None) or (None, the SEARCH text that was not found exactly once)."""
    for se, rp in pairs:
        if se and content.count(se) == 1:
            content = content.replace(se, rp, 1); continue
        norm = lambda l: " ".join(l.split())          # spaces and indentation do not count
        lines, want = content.split("\n"), [norm(l) for l in se.split("\n")]
        while want and not want[0]: want.pop(0)
        while want and not want[-1]: want.pop()
        hits = [i for i in range(len(lines) - len(want) + 1)
                if want and [norm(l) for l in lines[i:i + len(want)]] == want]
        if len(hits) != 1:
            return None, se
        i = hits[0]
        lines[i:i + len(want)] = rp.split("\n")
        content = "\n".join(lines)
    return content, None


def take(rdir, text, backup_dir, as_path=None):
    files, dels, damaged, cur, buf, kind = {}, [], [], None, [], None
    edits, needs, problems, gets = {}, [], [], []
    text = text.replace("\r\n", "\n").replace("\r", "\n").replace("\u00a0", " ").replace("\u202f", " ").lstrip("\ufeff")
    try:
        os.makedirs(os.path.dirname(backup_dir), exist_ok=True)
        open(backup_dir + ".last-answer.txt", "w", encoding="utf-8").write(text)
    except OSError:
        pass
    for ln in text.split("\n"):
        m = FILE_RE.match(ln.strip()) or EDIT_RE.match(ln.strip())
        if cur is None and DEL_RE.match(ln.strip()):
            dels.append(DEL_RE.match(ln.strip()).group(1).strip().strip("`")); continue
        if cur is None and GET_RE.match(ln.strip()):
            g = GET_RE.match(ln.strip()); gets.append((g.group(1).strip(), g.group(2).strip())); continue
        if cur is None and NEED_RE.match(ln.strip()):
            for n in re.findall(r"NEED\s*:\s*`?([^=`]+?)`?\s*(?:\\?=){2,}", ln, re.I):
                needs.append(n.strip())
            continue
        if m:
            if cur is not None:     # a block opened before the last one was closed: cut or malformed
                problems.append(f"{cur}: its block has no end line (=== END ... ===): not written")
            cur, buf, kind = m.group(1).strip().strip("`"), [], ("edit" if EDIT_RE.match(ln.strip()) else "file")
        elif cur is not None and END_RE.match(ln.strip()):
            while buf and not buf[0].strip(): buf.pop(0)
            while buf and not buf[-1].strip(): buf.pop()
            fenced = bool(buf) and re.match(r"^\s*```", buf[0]) and re.match(r"^\s*```\s*$", buf[-1])
            if fenced:
                buf = buf[1:-1]
            elif kind == "file" and not strict_ok(cur, buf):
                damaged.append(cur); cur = None; continue
            if kind == "edit":
                pairs = parse_edits(buf)
                if pairs is None:
                    problems.append(f"{cur}: the EDIT block has no complete <<<<<<< SEARCH / ======= / >>>>>>> REPLACE pair: not changed")
                else:
                    edits.setdefault(cur, []).extend(pairs)
            else:
                files[cur] = "\n".join(buf).rstrip("\n") + "\n"
            cur = None
        elif cur is not None:
            buf.append(ln)
    if cur is not None:
        problems.append(f"{cur}: the answer was cut off in the middle of this file (no === END ... === line): not written. "
                        "Ask the assistant to send it again, alone")
    for rel, pairs in edits.items():
        rel2 = rel.removeprefix("./")
        dst = os.path.realpath(os.path.join(rdir, rel2))
        base = files.get(rel) if rel in files else (open(dst, encoding="utf-8", errors="replace").read()
                                                      if os.path.isfile(dst) else None)
        if base is None:
            problems.append(f"{rel}: EDIT of a file that does not exist: send it whole with === FILE: {rel} ===")
            continue
        new, missing = apply_edits(base, pairs)
        if new is None:
            first = (missing.strip().split("\n") or [""])[0][:70]
            problems.append(f"{rel}: a SEARCH text was not found exactly once (it starts with: {first!r}): file not changed. "
                            "Copy SEARCH exactly from the current file, or send the file whole")
            continue
        files[rel] = new if new.endswith("\n") else new + "\n"
    try:
        open(backup_dir + ".needs", "w", encoding="utf-8").write("\n".join(dict.fromkeys(needs)))
    except OSError:
        pass
    for url, dest in gets:          # === GET: <url> -> assets/… === : downloads, as rice get does
        buf = __import__("io").StringIO()
        with __import__("contextlib").redirect_stdout(buf):
            try:
                get(rdir, url, dest); ok = True
            except SystemExit:
                ok = False
        msg = buf.getvalue().strip().split("\n")[0] if buf.getvalue().strip() else ""
        if ok:
            print(f"   ✓ {msg} (from {url})")
        else:
            problems.append(f"download {url}: {msg or 'failed'} — give a direct link to the image file, or another one")
    for pb in problems:
        print("   x " + pb)
    if needs:
        print("   ? the assistant asks for: " + ", ".join(dict.fromkeys(needs)))
    if not files and not dels and not damaged and as_path:     # rice take <id> --as <path>: one bare file
        body = text.strip("\n").split("\n")
        if body and re.match(r"^\s*```", body[0]) and re.match(r"^\s*```\s*$", body[-1]):
            body = body[1:-1]
        files[as_path] = "\n".join(body).rstrip("\n") + "\n"
    for rel in damaged:
        print(f"   x {rel}: not written — it was not in a code block and the chat app changed it "
              "(indentation lost or backticks added). Tell the assistant: put every file in a ``` code block.")
    if not files and not dels:
        if damaged or (problems and not gets):
            sys.exit(1)
        if needs or gets:
            return
        g = guess_file(text)
        if text.strip() and g:
            die(f"You copied ONE code block, not the whole answer (it has no === FILE === lines).\n"
                f"  Either copy the whole answer: the copy icon at the BOTTOM of the message, not the one on a code block,\n"
                f"  or, if it is the content of {g}:  rice take {os.path.basename(os.path.normpath(rdir))} --as {g}")
        die(f"No file found (what was read: {backup_dir}.last-answer.txt). The answer must contain blocks like:\n  === FILE: assets/eww/eww.scss ===\n"
            "  …full content…\n  === END FILE ===\nCopy the WHOLE answer of the assistant, then run rice take again.")
    root = os.path.realpath(rdir)
    import time
    bdir = os.path.join(backup_dir, time.strftime("%Y%m%d-%H%M%S") + f"-{time.time_ns() // 1000 % 1000000:06d}")   # one per take, even within a second
    done = []
    for rel, content in files.items():
        rel = rel.removeprefix("./")
        dst = os.path.realpath(os.path.join(root, rel))
        ext = os.path.splitext(rel)[1].lower()
        if rel.startswith("/") or not dst.startswith(root + os.sep) or "/.git/" in "/" + rel:
            print(f"   ! skipped {rel}: outside the rice, or a git file"); continue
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
            open(os.path.join(bdir, ".created"), "a", encoding="utf-8").write(rel + "\n")
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        open(dst, "w", encoding="utf-8").write(content)
        if ext in (".sh", ".py"):
            os.chmod(dst, 0o755)
        done.append(rel); print(f"   ✓ {rel}")
    for rel in dels:
        rel = rel.removeprefix("./")
        dst = os.path.realpath(os.path.join(root, rel))
        if not dst.startswith(root + os.sep) or rel in ("rice.toml",) or not os.path.isfile(dst):
            print(f"   ! not deleted {rel}: not a file of the rice (or protected)"); continue
        os.makedirs(os.path.dirname(os.path.join(bdir, rel)), exist_ok=True)
        shutil.move(dst, os.path.join(bdir, rel)); done.append(rel); print(f"   - {rel} (deleted)")
    rid = rice_id(rdir)
    if done:
        print(f"Done: {len(done)} file(s). Undo: rice take {rid} --undo")
    reapply = "apply.sh" in done
    if "rice.toml" in done:
        try:
            old = tomllib.load(open(os.path.join(bdir, "rice.toml"), "rb")) if os.path.isfile(os.path.join(bdir, "rice.toml")) else {}
            new = load(rdir)
            reapply |= any(old.get(k) != new.get(k) for k in ("packages", "download", "requires"))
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
        for rel in open(created, encoding="utf-8").read().splitlines():      # a name may hold spaces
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


def font_family(path):
    """The name programs know a font file by ("Fira Code"), or None."""
    if not path.lower().endswith((".ttf", ".otf")) or not shutil.which("fc-scan"):
        return None
    r = subprocess.run(["fc-scan", "--format", "%{family[0]}\n", path], capture_output=True, text=True)
    return visible(r.stdout.split("\n")[0]).strip() or None


def _shrink(data, name):
    """An image bigger than a rice allows -> a JPEG at most 2560 px wide (ffmpeg). (data, name) or None."""
    if not shutil.which("ffmpeg"):
        return None
    with tempfile.TemporaryDirectory() as t:
        src, out = os.path.join(t, "in" + os.path.splitext(name)[1]), os.path.join(t, "out.jpg")
        open(src, "wb").write(data)
        for q in (3, 6, 10):
            r = subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", src, "-vf", "scale='min(2560,iw)':-2",
                                "-q:v", str(q), out], capture_output=True)
            if r.returncode == 0 and os.path.isfile(out) and os.path.getsize(out) <= MAX_FILE_BYTES:
                return open(out, "rb").read(), os.path.splitext(name)[0] + ".jpg"
    return None


def get(rdir, url, dest):
    """Put one asset (image, config) into the rice — what a chat assistant cannot do: an https link,
    or a file of this PC (C:/Users/me/Pictures/sky.jpg, /mnt/c/…). Images too big are made smaller."""
    m = re.match(r"^([A-Za-z]):[\\/](.*)$", url.strip().strip('"'))
    local = f"/mnt/{m.group(1).lower()}/" + m.group(2).replace("\\", "/") if m else url.strip().strip('"')
    web = url.startswith("https://")
    if not web and not os.path.isfile(local):
        die(r"Give an https:// link, or a file of this PC (C:\Users\you\Pictures\image.jpg).")
    dest = (dest or "assets/wallpapers/").removeprefix("./")
    if not dest.startswith("assets/") or ".." in dest.split("/"):
        die("The destination must be inside assets/, e.g. assets/wallpapers/ or assets/wallpapers/sky.jpg")
    name = re.sub(r"[^\w.-]+", "-", os.path.basename(local.split("?")[0])).strip("-") or "download"
    name = re.sub(r"-+(\.\w+)$", r"\1", name)          # "photo (2).jpg": photo-2.jpg
    if not dest.endswith("/"):
        dest, name = os.path.dirname(dest) + "/", os.path.basename(dest)
    ext = os.path.splitext(name)[1].lower()
    if ext not in ALLOWED_EXT or ext == "":
        die(f"File type '{ext or 'none'}' not allowed in a rice (archives and binaries go in [[download]]).")
    limit = 30 * 1024 * 1024 if ext in IMAGE_EXT else MAX_FILE_BYTES     # images are made smaller below
    data = b""
    if not web:
        if os.path.getsize(local) > limit:
            die(f"Bigger than {limit // 1024 // 1024} MB.")
        data = open(local, "rb").read()
    else:
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (nakaniwa)"})
        with urllib.request.urlopen(req, timeout=60) as r:
            for chunk in iter(lambda: r.read(1 << 16), b""):
                data += chunk
                if len(data) > limit:
                    die(f"Bigger than {limit // 1024 // 1024} MB: use [[download]] in rice.toml "
                        f"(sha256 with: rice sha {url})")
    if ext in IMAGE_EXT and not (data[:2] == b"\xff\xd8" or data[:8] == b"\x89PNG\r\n\x1a\n" or data[8:12] == b"WEBP"):
        die("That link is not an image file (often a web page): open the image alone in the browser, copy its address.")
    note = ""
    if len(data) > MAX_FILE_BYTES:
        small = _shrink(data, name) if ext in IMAGE_EXT else None
        if not small:
            die(f"Bigger than {MAX_FILE_BYTES // 1024 // 1024} MB, and it could not be made smaller.")
        data, name = small; note = ", made smaller"
    path = os.path.join(rdir, dest, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "wb").write(data)
    rel = os.path.relpath(path, rdir)
    wh = image_size(path)
    fam = font_family(path)
    print(f"Saved {rel} ({len(data) // 1024} KB{f', {wh[0]}×{wh[1]}' if wh else ''}{f', font family: {fam}' if fam else ''}{note}).")
    print("Add its credits to rice.toml (who made it, its license, where it comes from):")
    print(f'  [[credits]]\n  what    = "{rel}"\n  author  = "…"\n  license = "…"\n  source  = "{url if web else "the user\'s own file"}"')


def mcp_entry(distro, user, script):
    """How a Windows MCP client starts the Nakaniwa server: through wsl.exe, in this instance."""
    return {"command": "wsl.exe", "args": ["-d", distro, "-u", user, "--", "python3", script]}


def connect_print(distro, user, script):
    """rice connect --print: the server entry for any MCP client (LM Studio, Cursor, VS Code…)."""
    e = mcp_entry(distro, user, script)
    print("Most MCP apps (LM Studio: Program > Install > Edit mcp.json · Cursor: Settings > MCP · Windsurf,")
    print("Cline, Continue, Claude Desktop…) take this in their mcpServers (keep the servers already there):\n")
    print(json.dumps({"mcpServers": {"nakaniwa": e}}, indent=2))
    print("\nVS Code (Copilot agent mode: Ctrl+Shift+P > MCP: Open User Configuration) uses \"servers\":\n")
    print(json.dumps({"servers": {"nakaniwa": dict(type="stdio", **e)}}, indent=2))
    print("\nClaude Code on Windows (in a Windows terminal, not in Nakaniwa):\n")
    print("  claude mcp add --scope user nakaniwa -- " + " ".join([e["command"]] + e["args"]))
    print("\nThen tell the AI: \"Use the nakaniwa tools: start with guide, then make me a rice …\".")
    print("Small local models (7-14B) often break files with these tools: prefer a big model, or rice ask.")


def connect_status(distro, *configs):
    """rice ai: is Claude Desktop there, and is its nakaniwa entry this instance? Prints one word."""
    found = False
    for cfg in configs:
        if not os.path.isdir(os.path.dirname(cfg)):
            continue
        found = True
        try:
            servers = json.load(open(cfg, encoding="utf-8-sig")).get("mcpServers", {})
            args = (servers.get("nakaniwa") or servers.get("larp") or {}).get("args", [])   # larp: before 3.0.0
        except (OSError, ValueError, AttributeError):
            continue
        if args[:2] == ["-d", distro]:
            print("connected"); return
    print("not-connected" if found else "absent")


def connect(distro, user, script, *configs):
    """Add the Nakaniwa MCP server to Claude Desktop's config files (other servers kept)."""
    entry = mcp_entry(distro, user, script)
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
        servers.pop("larp", None)                 # name before 3.0.0
        servers["nakaniwa"] = entry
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
        ok = all([check(r, draft=draft, share=not draft) for r in a[1:] if r != "--draft"])
        sys.exit(0 if ok else 1)
    if cmd == "full-write":
        return full_write(a[1], a[2])
    if cmd == "info":
        return info(a[1])
    if cmd == "env":
        return env(a[1])
    if cmd == "fetch":
        return fetch(a[1], a[2])
    if cmd == "install":
        return install(a[1], a[2], "--yes" in a, a[a.index("--as") + 1] if "--as" in a else None)
    if cmd == "stage":
        return stage(a[1], a[2], a[3], a[4] if len(a) > 4 else None)
    if cmd == "install-staged":
        return install_staged(*a[1:4])
    if cmd == "export":
        return export(a[1], a[2])
    if cmd == "shot":
        return shot(a[1])
    if cmd == "bundle":
        files = a[a.index("--file") + 1:] if "--file" in a else ()
        idea = os.environ.get("RICE_IDEA", "")
        mode = "update" if "--update" in a else "compact" if "--compact" in a else "full"
        return bundle(a[1], mode, files, idea, os.environ.get("RICE_HISTORY", ""))
    if cmd == "connect":
        if a[1:2] == ["--print"]:
            return connect_print(*a[2:5])
        if a[1:2] == ["--status"]:
            return connect_status(*a[2:])
        return connect(*a[1:])
    if cmd == "get":
        return get(a[1], a[2], a[3])
    if cmd == "sha":
        import hashlib as _h
        req = urllib.request.Request(a[1], headers={"User-Agent": "nakaniwa"})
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
    if cmd == "report":       # rice chat: what Nakaniwa says now (check, logs), for the chat
        import io, contextlib
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            check(a[1], draft=True)
        print("\n=== `rice check` ===\n" + buf.getvalue().strip() + "\n\n=== RECENT LOGS ===\n" + _logs())
        return
    if cmd == "gallery":
        return gallery(ROOT, "--check" in a)
    die(__doc__)


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except tomllib.TOMLDecodeError as e:      # its line and column, not a traceback
        die(f"rice.toml cannot be read: {e}")
