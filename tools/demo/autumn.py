"""The autumn look of the demo, made from a copy of the base rice (linux.sh runs this):
  autumn.py wallpaper <repository> <out.jpg>       the wallpaper, painted by tools/make-wallpaper.py in other colors
  autumn.py steps <rice> <wallpaper.jpg> <pause>   one saved file at a time, as an AI or a person would
  autumn.py all <rice> <wallpaper.jpg>             every file at once, for the finished look"""
import importlib.util, os, re, shutil, sys, time

M = dict(zip("d7b46a 5dbba6 0b1230 0d1330 1a2350 141c45 3a4677 d9dee9 eef3f8 8f9abd 5b6890 a6dcbc f2dca0 4cc6ee 4a8fe7 8cc4ff e8788a 0f1638 c9a456 1f2a5a 56aef0 55c0c4 3f72d0 2b5f57 7a1f2e 9b93e8 a9f0f4 c2bcf5 f29ba8 05081a".split(),
             "e8893a c8553d 1e120d 21140e 3a2318 2c1a12 5c3a28 f0dfc8 fbf0df b89a80 80624d e9c46a ffd08a f2a65a b5532d f4b183 d9594c 26170f d4752a 452a1c f2a65a e08a3c a3442a 6b2c20 7a1f2e b98a9a ffd9a0 d8b0bc ee8a7a 120a06".split()))
RGB = {(215, 180, 106): (232, 137, 58), (93, 187, 166): (200, 85, 61), (8, 13, 34): (30, 18, 13), (26, 35, 80): (58, 35, 24),
       (232, 120, 138): (217, 89, 76), (143, 154, 189): (184, 154, 128)}
SIZES = (("gaps_in", 9), ("gaps_out", 20), ("border_size", 3), ("rounding", 24))


def rgba(m):
    v = [x.strip() for x in m.group(2).split(",")]
    f = [float(x) for x in v[:3]]
    unit = max(f) <= 1 and f != [1, 1, 1]
    t = tuple(round(x * 255) if unit else int(x) for x in f)
    for k, n in RGB.items():
        if all(abs(a - b) <= 3 for a, b in zip(k, t)):
            return m.group(1) + "(" + ", ".join([("%.2f" % (x / 255) if unit else str(x)) for x in n] + v[3:]) + ")"
    return m.group(0)


def hexa(m):
    h = m.group(1)
    if len(h) == 6:
        return "#" + M.get(h.lower(), h)
    if h[:6].lower() in M:
        return "#" + M[h[:6].lower()] + h[6:]
    return "#" + h[:2] + M.get(h[2:].lower(), h[2:])


def recolor(s):
    s = re.sub(r"#([0-9a-fA-F]{8}|[0-9a-fA-F]{6})\b", hexa, s)
    return re.sub(r"(rgba?)\(([^()]+)\)", rgba, s)


def sizes(s):
    for k, v in SIZES:
        s = re.sub(r"(?m)^(%s\s*=).*" % k, r"\g<1> %s" % v, s)
    return s


def wallpaper(repo, out):
    spec = importlib.util.spec_from_file_location("mw", os.path.join(repo, "tools", "make-wallpaper.py"))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    waves = [list(zip((0, 0.35, 0.62, 0.84, 1), c)) for c in (
        ("2a0f10", "5a2019", "a8432a", "dd7a40", "f8c386"), ("331310", "6e2a1c", "b9552e", "e8934a", "fbd49a"),
        ("2c140c", "6b3318", "b06a2a", "dfa04a", "f7dc9c"), ("3a1a0c", "84461a", "c68434", "ecbb62", "fbe8b4"))]
    m.SCENES["autumn"] = dict(
        sky=[(0, "1c0d10"), (0.30, "4a1c1c"), (0.55, "96402a"), (0.76, "d97a42"), (0.92, "f2ae6a"), (1, "fbd9a2")],
        sea=[(0, "d9905a"), (0.10, "a04f32"), (0.35, "5a2520"), (1, "1f0e0e")],
        far="c07a52", near="2a110d", haze="f0b47c", rim="ffe3b8", moon="fff1cf", halo="ffc788", peaks=m.PEAKS, waves=waves)
    m.paint("autumn").save(out, quality=91)


def steps(rice, picture, pause):
    def read(p):
        return open(os.path.join(rice, p)).read()

    def save(p, s):
        open(os.path.join(rice, p), "w").write(s)

    def section(name, fn):
        s = read("rice.toml")
        m = re.search(r"(?ms)^\[%s\].*?(?=^\[|\Z)" % name, s)
        return s[:m.start()] + fn(m.group(0)) + s[m.end():]

    def background():
        os.makedirs(os.path.join(rice, "assets/wallpapers"), exist_ok=True)
        shutil.copy(picture, os.path.join(rice, "assets/wallpapers/autumn.jpg"))
        save("rice.toml", section("wallpaper", lambda s: re.sub(r"(?m)^path\s*=.*", 'path = "assets/wallpapers/autumn.jpg"', s)))

    def windows():
        s = section("window", recolor)
        m = re.search(r"(?ms)^\[hyprland\].*?(?=^\[|\Z)", s)
        save("rice.toml", s[:m.start()] + sizes(recolor(m.group(0))) + s[m.end():])

    def terminal():
        for p in ("assets/ghostty/tabs.css", "assets/ghostty/config"):
            save(p, recolor(read(p)))
        save("rice.toml", section("terminal", recolor))

    def bar():
        save("assets/waybar/style.css", recolor(read("assets/waybar/style.css")))

    def dock():
        save("assets/quickshell/Theme.qml", recolor(read("assets/quickshell/Theme.qml")))

    time.sleep(1.5)
    for name, f in (("wallpaper", background), ("windows", windows), ("terminal", terminal), ("bar", bar), ("dock", dock)):
        f()
        print(name, int(time.time() * 1000), flush=True)
        time.sleep(pause)


def everything(rice, picture):
    def ansi(m):
        n = M.get("%02x%02x%02x" % tuple(int(x) for x in m.group(2, 3, 4)))
        return m.group(0) if not n else m.group(1) + ";".join(str(int(n[i:i + 2], 16)) for i in (0, 2, 4))

    for d, _, fs in os.walk(rice):
        for f in fs:
            p = os.path.join(d, f)
            if f.rsplit(".", 1)[-1] in ("jpg", "png", "webp", "md"):
                continue
            try:
                s = open(p).read()
            except UnicodeDecodeError:
                continue
            n = re.sub(r"([34]8;2;)(\d+);(\d+);(\d+)", ansi, recolor(s))
            if f == "apply.sh":
                n = re.sub(r"(?m)^set_wallpaper .*", 'set_wallpaper "$HERE/assets/wallpapers/autumn.jpg"', n)
                n = n.replace("(folder|user)-teal(", "(folder|user)-orange(")
            if n != s:
                open(p, "w").write(n)
    os.makedirs(rice + "/assets/wallpapers", exist_ok=True)
    shutil.copy(picture, rice + "/assets/wallpapers/autumn.jpg")
    s = open(rice + "/rice.toml").read()
    s = re.sub(r"(?ms)(^\[wallpaper\].*?^path\s*=)[^\n]*", r'\1 "assets/wallpapers/autumn.jpg"', s)
    open(rice + "/rice.toml", "w").write(sizes(s))
    open(rice + "/assets/hypr/rice.lua", "a").write('\npcall(hl.config, { plugin = { hyprbars = { inactive_button_color = "rgba(5c3a28ff)" } } })\n')


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["wallpaper"]:
        wallpaper(a[1], a[2])
    elif a[:1] == ["steps"]:
        steps(a[1], a[2], float(a[3]))
    elif a[:1] == ["all"]:
        everything(a[1], a[2])
    else:
        sys.exit(__doc__)
