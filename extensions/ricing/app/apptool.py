#!/usr/bin/env python3
"""Make a rice — the Python side of app.sh (stdlib only).
  apptool.py get <root> <user rices> <versions> <current> <live ids> <ai> <nakaniwa> <lang> <session> <chat 0|1> <chat dir>
  apptool.py pictures <Windows home>           the 60 newest images of Pictures, Downloads, Desktop…
  apptool.py credit <rice.toml> <what> <author> <license> [source]   its [[credits]] block (replaced)
  apptool.py uncredit <rice.toml> <what>       remove that [[credits]] block
  apptool.py wallpaper <rice.toml> <path>      [wallpaper] path = <path>
  apptool.py describe <rice.toml> <text> [<name>]   its description and its name (empty: kept)
"""
import json
import os
import re
import sys
import tomllib

IMG = (".jpg", ".jpeg", ".png", ".webp")
FILES = IMG + (".gif", ".svg", ".ttf", ".otf")


def first_image(d, rel):
    p = os.path.join(d, rel or "")
    if os.path.isfile(p) and p.lower().endswith(IMG):
        return p
    if os.path.isdir(p):
        for f in sorted(os.listdir(p)):
            if f.lower().endswith(IMG):
                return os.path.join(p, f)
    return ""


def rice(d, kind, root, versions, current, live):
    name = os.path.basename(d.rstrip("/"))
    try:
        t = tomllib.load(open(os.path.join(d, "rice.toml"), "rb"))
    except Exception as e:
        return {"id": name, "name": name, "kind": kind, "dir": d, "edit": d, "assets": [], "versions": [],
                "colors": [], "broken": str(e)[:200], "description": "rice.toml cannot be read: " + str(e)[:120]}
    if t.get("engine", "lite") != "full":
        return None
    rid = name if kind != "base" else "base"
    e = d
    try:
        f = open(os.path.join(d, ".from")).read().strip()
        if os.path.isdir(f):
            e = f
    except OSError:
        pass
    preview = next((os.path.join(e, "preview" + x) for x in IMG if os.path.isfile(os.path.join(e, "preview" + x))), "")
    wpath = str(t.get("wallpaper", {}).get("path", ""))
    wp = first_image(e, wpath)
    if not wp and kind == "base":
        wp = os.path.join(root, "assets/wallpapers/naka-jade-tide.jpg")
    border = t.get("hyprland", {}).get("active_border", [])
    colors = border if isinstance(border, list) else [border]
    vers, assets = [], []
    if kind == "yours":
        vd = os.path.join(versions, rid)
        if os.path.isdir(vd):
            for f in sorted((x for x in os.listdir(vd) if x.endswith(".tar.gz")), reverse=True):
                try:
                    label = open(os.path.join(vd, f + ".label")).read().strip()
                except OSError:
                    label = ""
                s = f[:-7]
                when = f"{s[6:8]}/{s[4:6]} {s[9:11]}:{s[11:13]}" if len(s) == 15 else s
                vers.append({"file": f, "label": label or "Saved", "when": when})
        credits = {}
        for c in t.get("credits", []):
            if isinstance(c, dict) and c.get("what"):
                credits[str(c["what"]).strip().rstrip("/")] = c
        for top, ds, fs in os.walk(os.path.join(e, "assets")):
            ds.sort()
            for f in sorted(fs):
                if not f.lower().endswith(FILES):
                    continue
                fp = os.path.join(top, f)
                rel = os.path.relpath(fp, e)
                folder = os.path.dirname(rel)
                c = credits.get(rel) or credits.get(folder)
                assets.append({"rel": rel, "path": fp, "name": f, "folder": folder, "kb": os.path.getsize(fp) // 1024,
                               "image": f.lower().endswith(IMG), "mtime": int(os.path.getmtime(fp)),
                               "credited": bool(c), "author": str(c.get("author", "")) if c else "",
                               "license": str(c.get("license", "")) if c else "",
                               "wallpaper": wpath.rstrip("/") in (rel, folder)})
    src = os.path.join(d, ".source")
    return {
        "id": rid, "name": t.get("name") or rid, "description": t.get("description", ""),
        "author": t.get("author", ""), "version": t.get("version", ""), "kind": kind, "dir": d, "edit": e,
        "preview": preview, "mtime": int(os.path.getmtime(preview)) if preview else 0, "wallpaper": wp,
        "colors": [c for c in colors if isinstance(c, str)][:4], "active": rid == current,
        "live": name in live and kind == "yours", "versions": vers, "assets": assets,
        "from": e if e != d else "", "source": open(src).read().strip() if os.path.isfile(src) else "",
    }


def get(root, user, versions, current, live, ai, nakaniwa, lang, session, chat, chatdir, prev=""):
    live = live.split()
    out = []
    b = rice(os.path.join(root, "box/desktop/base"), "base", root, versions, current, live)
    if b:
        b["name"] = "Jade & Tide"
        b["description"] = b["description"] or "The default look of Nakaniwa"
        out.append(b)
    seen = {"base"}
    for base, kind in ((user, "yours"), (os.path.join(root, "rices"), "bundled")):
        if not os.path.isdir(base):
            continue
        for n in sorted(os.listdir(base)):
            d = os.path.join(base, n)
            if n.startswith("_") or n in seen or not os.path.isfile(os.path.join(d, "rice.toml")):
                continue
            r = rice(d, kind, root, versions, current, live)
            if r:
                seen.add(n)
                out.append(r)

    def lines(f):
        try:
            return [x for x in open(os.path.join(chatdir, f), encoding="utf-8").read().split("\n") if x.strip()]
        except OSError:
            return []
    sid, _, sai = session.strip().partition(" ")
    path = os.environ.get("PATH", "").split(":")
    has = lambda c: any(os.access(os.path.join(p, c), os.X_OK) for p in path)
    print(json.dumps({
        "rices": out, "current": current, "ai": ai, "nakaniwa": nakaniwa, "lang": lang,
        "session": {"id": sid, "ai": sai.strip(), "chat": chat == "1",
                    "todo": lines("todo") if chat == "1" else [], "images": lines("images") if chat == "1" else [],
                    "prev": prev.strip()} if sid else None,
        "code": has("code"), "claude": has("claude"),
        # a wallpaper chosen in Settings › Appearance: it wins over every rice's own
        "userWallpaper": os.path.isfile(os.path.expanduser("~/.config/nakaniwa/full/user-wallpaper.conf"))}))


def pictures(home):
    dirs = ["Pictures", "Downloads", "Desktop", "Images", "Bureau", "Téléchargements",
            "OneDrive/Pictures", "OneDrive/Images", "OneDrive/Desktop", "OneDrive/Bureau"]
    found, seen = [], set()
    for d in dirs:
        p = os.path.join(home, d)
        if not os.path.isdir(p):
            continue
        base = p.count(os.sep)
        for top, ds, fs in os.walk(p):
            ds[:] = [x for x in ds if not x.startswith(".")] if top.count(os.sep) - base < 2 else []
            for f in fs:
                if not f.lower().endswith(IMG):
                    continue
                fp = os.path.join(top, f)
                real = os.path.realpath(fp)
                if real in seen:
                    continue
                try:
                    st = os.stat(fp)
                except OSError:
                    continue
                if st.st_size < 20000:          # icons, thumbnails
                    continue
                seen.add(real)
                found.append({"path": fp, "name": f, "where": os.path.relpath(top, home).replace("/", "\\"),
                              "kb": st.st_size // 1024, "mtime": int(st.st_mtime)})
    found.sort(key=lambda x: -x["mtime"])
    print(json.dumps(found[:60]))


def blocks(t):
    return re.split(r"(?m)^(?=\[)", t)


def is_credit_of(b, what):
    if not b.startswith("[[credits]]"):
        return False
    m = re.search(r'(?m)^what\s*=\s*"([^"]*)"', b)
    return bool(m) and m.group(1).strip().rstrip("/") == what.rstrip("/")


def credit(toml, what, author, lic, source=""):
    t = open(toml, encoding="utf-8").read()
    t = "".join(b for b in blocks(t) if not is_credit_of(b, what)).rstrip("\n")
    q = lambda s: json.dumps(s, ensure_ascii=False)
    t += f"\n\n[[credits]]\nwhat    = {q(what)}\nauthor  = {q(author or 'unknown')}\nlicense = {q(lic or 'unknown')}\n"
    if source:
        t += f"source  = {q(source)}\n"
    tomllib.loads(t)                         # never write a broken rice.toml
    open(toml, "w", encoding="utf-8").write(t)


def uncredit(toml, what):
    t = open(toml, encoding="utf-8").read()
    t = "".join(b for b in blocks(t) if not is_credit_of(b, what))
    tomllib.loads(t)
    open(toml, "w", encoding="utf-8").write(t)


def wallpaper(toml, rel):
    t = open(toml, encoding="utf-8").read()
    line = "path = " + json.dumps(rel, ensure_ascii=False)
    bs = blocks(t)
    for i, b in enumerate(bs):
        if re.match(r"\[wallpaper\]\s*(#.*)?$", b.split("\n", 1)[0].strip()):
            if re.search(r"(?m)^path\s*=", b):
                bs[i] = re.sub(r"(?m)^path\s*=.*$", lambda _: line, b, count=1)
            else:
                head, _, rest = b.partition("\n")
                bs[i] = head + "\n" + line + "\n" + rest
            break
    else:
        bs.append(("\n" if not bs[-1].endswith("\n\n") else "") + "[wallpaper]\n" + line + "\n")
    t = "".join(bs)
    tomllib.loads(t)
    open(toml, "w", encoding="utf-8").write(t)


def describe(toml, text, name=""):
    t = open(toml, encoding="utf-8").read().split("\n")
    for i, l in enumerate(t):
        if l.startswith("["):
            break
        for key, value in (("name", name.strip()), ("description", text)):
            if value and re.match(rf"^{key}\s*=", l):
                t[i] = f"{key:<11} = " + json.dumps(value, ensure_ascii=False)
    t = "\n".join(t)
    tomllib.loads(t)
    open(toml, "w", encoding="utf-8").write(t)


if __name__ == "__main__":
    cmd, a = sys.argv[1], sys.argv[2:]
    {"get": get, "pictures": pictures, "credit": credit, "uncredit": uncredit, "wallpaper": wallpaper, "describe": describe}[cmd](*a)
