#!/usr/bin/env python3
"""LARP — MCP server for Claude Desktop (and any MCP client): make rices with an AI.

Claude Desktop runs it on Windows through WSL, in the LARP instance (set up by `rice connect`):
    wsl.exe -d <instance> -u <user> -- python3 ~/.local/share/wsl-desktop/extensions/ricing/rice-mcp.py
It speaks MCP (JSON-RPC 2.0, one message per line on stdin / stdout). Standard library only.

The assistant can read, write and delete the files of the user's rices, check them, read the logs,
see what is installed, download assets, create rices. It cannot drive the live desktop: `rice apply`,
`rice dev` and `rice shot` are always run by the user.
"""
import contextlib, io, json, os, re, subprocess, sys, traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ricekit as rk  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))   # extensions/ricing/ -> the LARP root
USER_RICES = os.path.expanduser("~/.config/wsl-desktop/rices")
BACKUPS = os.path.expanduser("~/.cache/wsl-desktop/take-backup")
RICE_CMD = os.path.join(HERE, "rice")
VERSION = open(os.path.join(ROOT, "VERSION")).read().strip() if os.path.isfile(os.path.join(ROOT, "VERSION")) else "?"
INSTRUCTIONS = """LARP (Linux Aesthetic Rice Playground): Hyprland 0.57 (Lua config, Wayland) on Arch Linux in WSL,
shown as a Windows app. Its whole look is a "rice" folder (engine = "full").
Start every session with the `guide` tool (rules + full documentation), then `list_rices`.
Work in small steps: change files with write_file, run check after each change and fix every x line,
then look with the `screenshot` tool (the LARP desktop now) and ask the user what they think. You
cannot drive the desktop (no clicks, no keys): tell the user to run `rice apply <id>` once, keep `rice dev <id>` running (it shows every saved file at once:
Hyprland, waybar, quickshell, eww, wallpaper, terminal), and `rice shot <id>` at the end — in a
terminal of LARP (Super+Enter) or any terminal of the LARP instance."""

RULES = """HOW TO WORK
- Tools act on the user's rices (~/.config/wsl-desktop/rices/<id>/, or the Windows folder the user
  gave with --from). Paths are relative to the rice folder. write_file takes the COMPLETE content.
- After a change: run `check` (it also checks the Lua syntax of assets/hypr/rice.lua). write_file
  says when `rice apply <id>` is needed (packages, components, downloads, apply.sh).
- LARP owns the screen, the keyboard layout and the base shortcuts (listed in the guide): the rice
  never sets hl.monitor or kb_layout, and adds its shortcuts on other keys.
- Problems on screen: `logs` (rice apply, Hyprland config errors, bar / widgets logs). Installed
  themes/icons/fonts/tools: `system`. Packages: `pacman` before adding one to [packages] (official
  Arch repositories only). Images: `download` (https links to image files you found, or a file of
  the user's PC such as C:/Users/…, big ones are made smaller), each with [[credits]] (author, license,
  source: ask the user for their own images). `screenshot` after a visible change (if LARP's desktop
  is not open, ask the user to open it). `undo` reverts the last change.
- Never run rice apply/dev/shot yourself.
"""


def out_of(fn, *a, **k):
    """Run a ricekit function, return (everything it printed, ok)."""
    buf = io.StringIO(); ok = True
    with contextlib.redirect_stdout(buf), contextlib.redirect_stderr(buf):
        try:
            r = fn(*a, **k)
            if r is False:
                ok = False
        except SystemExit as e:
            ok = e.code in (0, None)
        except Exception as e:  # report, never crash the server
            ok = False; print(f"error: {e}")
    return buf.getvalue().strip(), ok


def rice_dir(rid, edit=True):
    rid = str(rid or "").strip()
    if not rk.ID_RE.match(rid):
        raise ValueError(f"'{rid}' is not a rice id (lowercase letters, digits, '-')")
    for d in (os.path.join(USER_RICES, rid), os.path.join(ROOT, "rices", rid)):
        if os.path.isfile(os.path.join(d, "rice.toml")) or os.path.isfile(os.path.join(d, "apply.sh")):
            if edit:
                f = os.path.join(d, ".from")
                if os.path.isfile(f) and os.path.isdir(open(f).read().strip()):
                    return open(f).read().strip()
            return d
    raise ValueError(f"no rice '{rid}' (list_rices shows them; new_rice creates one)")


def builtin(d):
    return os.path.realpath(d).startswith(os.path.realpath(os.path.join(ROOT, "rices")) + os.sep)


# ---- tools ---------------------------------------------------------------------------------
def t_guide(a):
    doc = re.split(r"\n## (?=Sharing your rice)", rk._doc("docs/RICES-FULL.md"))[0]
    parts = [INSTRUCTIONS, RULES, "=== DOCUMENTATION ===", doc, rk._doc("rices/_template-full/RECIPES.md"),
             "Components (requires = [...]):\n" + rk._doc("box/desktop/look/components/README.md"),
             "The protected base (LARP's, never edited by a rice):\n" + rk._doc("box/desktop/hyprland.lua")]
    for ex in ("box/desktop/base/rice.toml", "box/desktop/base/assets/hypr/rice.lua",
               "box/desktop/base/assets/waybar/config.jsonc", "box/desktop/base/assets/waybar/style.css"):
        parts.append(f"EXAMPLE (the default look of LARP) — {ex}:\n" + rk._doc(ex))
    return "\n\n".join(parts)


def t_list(a):
    rows = []
    for base, kind in ((USER_RICES, "yours"), (os.path.join(ROOT, "rices"), "built-in")):
        if not os.path.isdir(base):
            continue
        for n in sorted(os.listdir(base)):
            d = os.path.join(base, n)
            if n.startswith("_") or not os.path.isfile(os.path.join(d, "rice.toml")):
                continue
            try:
                m = rk.load(d)
            except Exception:
                m = {}
            if rk.engine_of(m) != "full":     # LARP Lite rices (set aside) are not listed
                continue
            frm = os.path.join(d, ".from")
            where = f" — edited in {open(frm).read().strip()}" if os.path.isfile(frm) else ""
            rows.append(f"{n} ({kind}): {m.get('name', n)} — {m.get('description', '')}{where}")
    cur = os.path.expanduser("~/.config/wsl-desktop/current")
    rows.append("Active rice: " + (open(cur).read().strip() if os.path.isfile(cur) else "base"))
    return "\n".join(rows) or "No rice yet: use new_rice."


def t_new(a):
    rid = a.get("id", "")
    args = [RICE_CMD, "new", rid]
    if a.get("like"):
        args += ["--like", a["like"]]
    r =subprocess.run(["bash", *args], capture_output=True, text=True)
    return (r.stdout + r.stderr).strip(), r.returncode == 0


def t_files(a):
    d = rice_dir(a.get("rice"))
    rows = [f"Folder: {d}"]
    for root, dirs, files in os.walk(d):
        dirs[:] = sorted(x for x in dirs if x != ".git")
        for f in sorted(files):
            p = os.path.join(root, f)
            rows.append(f"  {os.path.relpath(p, d)}  ({os.path.getsize(p)} bytes)")
    return "\n".join(rows)


def t_read(a):
    d = rice_dir(a.get("rice"))
    p = os.path.realpath(os.path.join(d, a.get("path", "")))
    if not p.startswith(os.path.realpath(d) + os.sep) or not os.path.isfile(p):
        raise ValueError("no such file in the rice (list_files shows them)")
    if os.path.splitext(p)[1].lower() not in rk.TEXT_EXT:
        return f"{a['path']}: binary file ({os.path.getsize(p)} bytes), not shown"
    return open(p, encoding="utf-8", errors="replace").read()


def _take(rid, text):
    d = rice_dir(rid)
    if builtin(d):
        raise ValueError(f"'{rid}' is a built-in rice: make your own copy first: new_rice(id, like='{rid}')")
    return out_of(rk.take, d, text, os.path.join(BACKUPS, os.path.basename(d)))


def t_write(a):
    content = a.get("content", "")
    if re.search(r"(?m)^=== END FILE ===\s*$", content):
        raise ValueError("the content contains a line '=== END FILE ===': remove it")
    text, ok = _take(a.get("rice"), f"=== FILE: {a.get('path', '')} ===\n{content}\n=== END FILE ===\n")
    return text, ok and ("✓" in text or "unchanged" in text)


def t_delete(a):
    return _take(a.get("rice"), f"=== DELETE: {a.get('path', '')} ===\n")


def t_undo(a):
    d = rice_dir(a.get("rice"))
    return out_of(rk.untake, d, os.path.join(BACKUPS, os.path.basename(d)))


def t_check(a):
    text, ok = out_of(rk.check, rice_dir(a.get("rice")), draft=True)
    return text, True


def t_system(a):
    return rk._sysfacts()


def t_logs(a):
    return rk._logs()


def t_pacman(a):
    q = str(a.get("query", "")).strip()
    if not re.match(r"^[a-z0-9@_+][a-z0-9@._+-]*$", q):
        raise ValueError("a package name or one search word (lowercase)")
    info = subprocess.run(["pacman", "-Si", q], capture_output=True, text=True)
    ver = re.search(r"^Version\s*:\s*(\S+)", info.stdout, re.M)
    repo = re.search(r"^Repository\s*:\s*(\S+)", info.stdout, re.M)
    srch = subprocess.run(["pacman", "-Ss", q], capture_output=True, text=True).stdout.splitlines()
    names = [l.split()[0] for l in srch if l and not l.startswith(" ")][:25]
    return (f"{q}: exists ({repo.group(1)}/{ver.group(1)})" if ver else f"{q}: no official Arch package with exactly this name") + \
        ("\nPackages matching: " + ", ".join(names) if names else "")


def t_download(a):
    d = rice_dir(a.get("rice"))
    if builtin(d):
        raise ValueError("built-in rice: make your own copy first (new_rice with like)")
    return out_of(rk.get, d, a.get("url", ""), a.get("dest", "assets/wallpapers/"))


def t_screenshot(a):
    """The LARP desktop as the user sees it now (a JPEG, half size), so the model can look itself."""
    look = os.path.join(ROOT, "box", "desktop", "look", "look.sh")
    r = subprocess.run(["bash", "-c", f'. "{look}" >/dev/null 2>&1; hypr_env || exit 3; '
                        'grim -t jpeg -q 80 -s 0.5 - 2>/dev/null'], capture_output=True, timeout=30)
    if r.returncode == 3:
        raise ValueError("LARP's desktop is not running: ask the user to open LARP")
    if r.returncode != 0 or not r.stdout:
        raise ValueError("grim could not take the screenshot")
    import base64
    return {"content": [{"type": "image", "data": base64.b64encode(r.stdout).decode(), "mimeType": "image/jpeg"},
                        {"type": "text", "text": "The LARP desktop now (half size)."}], "isError": False}


def t_sha(a):
    return out_of(rk.main, ["sha", a.get("url", "")])


S =lambda **p: {"type": "object", "properties": p, "required": [k for k in p if not p[k].pop("_opt", False)]}
STR = lambda desc, opt=False: {"type": "string", "description": desc, **({"_opt": True} if opt else {})}
RICE = lambda: STR("rice id, e.g. my-rice")
TOOLS = {
    "guide": (t_guide, "Rules and FULL documentation of LARP rices (Hyprland, rice.toml, components, "
              "the protected base, recipes, example). Call it first.", S()),
    "list_rices": (t_list, "The user's rices and the built-in ones, and the active rice.", S()),
    "new_rice": (t_new, "Create a rice for the user (from the LARP template, or like = a copy of an "
                 "existing rice, e.g. base).",
                 S(id=STR("new id: lowercase letters, digits, '-'"),
                   like=STR("optional: id of a rice to copy (e.g. base)", True))),
    "list_files": (t_files, "Every file of a rice, with sizes.", S(rice=RICE())),
    "read_file": (t_read, "Content of a text file of a rice.", S(rice=RICE(), path=STR("path in the rice, e.g. assets/hypr/rice.lua"))),
    "write_file": (t_write, "Create or replace a text file of a rice with its COMPLETE content (backup kept; "
                   "checks the rice and says what the user must run next).",
                   S(rice=RICE(), path=STR("path in the rice"), content=STR("complete new content"))),
    "delete_file": (t_delete, "Delete a file of a rice (backup kept).", S(rice=RICE(), path=STR("path in the rice"))),
    "undo": (t_undo, "Revert the last write_file / delete_file of a rice.", S(rice=RICE())),
    "check": (t_check, "Check a rice: rice.toml, [hyprland], Lua syntax of assets/hypr/rice.lua, components, "
              "eww (GTK3 CSS), files.", S(rice=RICE())),
    "logs": (t_logs, "Recent errors: rice apply, Hyprland config errors, logs of the rice's programs.", S()),
    "system": (t_system, "What is installed: system, GTK themes, icon and cursor themes, fonts, tools.", S()),
    "pacman": (t_pacman, "Whether an official Arch package exists, and packages matching a word.",
               S(query=STR("package name or a word"))),
    "screenshot": (t_screenshot, "See the LARP desktop now (an image): check your change yourself after "
                   "rice dev showed it, before asking the user.", S()),
    "download": (t_download, "Put an image / config into the rice's assets: an https link, or a file of "
                 "the user's PC (C:\\Users\\…\\image.jpg) — big images are made smaller.",
                 S(rice=RICE(), url=STR("https link to the file itself, or a Windows path of the user's PC"),
                   dest=STR("folder (ending with /) or file under assets/, e.g. assets/wallpapers/"))),
    "sha256": (t_sha, "sha256 of a file to download, for a [[download]] block.", S(url=STR("https link"))),
}


def call(name, args):
    if name not in TOOLS:
        return {"content": [{"type": "text", "text": f"unknown tool {name}"}], "isError": True}
    try:
        r = TOOLS[name][0](args or {})
        if isinstance(r, dict):          # a tool that returns its own MCP content (an image)
            return r
        text, ok = (r if isinstance(r, tuple) else (r, True))
    except ValueError as e:
        text, ok = str(e), False
    except Exception:
        text, ok = "internal error:\n" + traceback.format_exc(limit=3), False
    return {"content": [{"type": "text", "text": text or "(done)"}], "isError": not ok}


def main():
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            msg = json.loads(line)
        except json.JSONDecodeError:
            continue
        mid, method, params = msg.get("id"), msg.get("method", ""), msg.get("params") or {}
        if mid is None:          # notification
            continue
        if method == "initialize":
            res = {"protocolVersion": params.get("protocolVersion", "2025-06-18"),
                   "capabilities": {"tools": {}},
                   "serverInfo": {"name": "larp", "version": VERSION},
                   "instructions": INSTRUCTIONS}
        elif method == "tools/list":
            res = {"tools": [{"name": n, "description": d, "inputSchema": s} for n, (_, d, s) in TOOLS.items()]}
        elif method == "tools/call":
            res = call(params.get("name"), params.get("arguments"))
        elif method == "ping":
            res = {}
        else:
            sys.stdout.write(json.dumps({"jsonrpc": "2.0", "id": mid,
                                         "error": {"code": -32601, "message": f"unknown method {method}"}}) + "\n")
            sys.stdout.flush(); continue
        sys.stdout.write(json.dumps({"jsonrpc": "2.0", "id": mid, "result": res}, ensure_ascii=False) + "\n")
        sys.stdout.flush()


if __name__ == "__main__":
    main()
