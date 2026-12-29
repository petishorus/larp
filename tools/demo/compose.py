"""The demo of the README, from the scenes filmed by film.ps1: the window in a drawn Windows desktop, and a caption.
  python3 compose.py <work folder> <en|fr> <out.webp> [clock]
It also writes <work folder>/sheet-<lang>.png (20 frames) and compares every frame with the picture it was made from:
no crossfade between scenes, animated WebP leaves blocks behind."""
import glob, json, os, subprocess, sys, time
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
D = os.path.join(os.path.abspath(sys.argv[1]), "")
LANG, OUT = sys.argv[2], sys.argv[3]
CLOCK = sys.argv[4] if len(sys.argv) > 4 else time.strftime("%H:%M")
DATE = time.strftime("%d/%m/%Y" if LANG == "fr" else "%m/%d/%Y")
FPS = 15
K = 1.6                       # world pixels per output pixel
OW, OH, STRIP = 1280, 800, 64
WW, WH = int(OW * K), int(OH * K)
def font(style, size):
    f, i = subprocess.check_output(["fc-match", "-f", "%{file}|%{index}", "Inter:style=" + style], text=True).split("|"); return ImageFont.truetype(f, size, index=int(i) & 0xffff)
def S(v): return int(v * K)
T = {"en": ["Open Nakaniwa from Windows, like any app", "A complete Linux desktop, in a window", "Describe the look you want, and pick your AI",
            "Each change shows at once on the desktop", "The same desktop, your own look"],
     "fr": ["Ouvre Nakaniwa depuis Windows, comme une appli", "Un bureau Linux complet, dans une fenêtre", "Décris le look que tu veux, et choisis ton IA",
            "Chaque changement s'affiche aussitôt sur le bureau", "Le même bureau, avec ton look à toi"]}[LANG]
from stage import Stage
ST = Stage(OW, OH, K, CLOCK, DATE)
CUR = [(0, 0), (0, 17), (4, 13.4), (6.8, 19.6), (9.6, 18.4), (6.9, 12.4), (12.2, 12.2)]
def cursor(im, x, y, s=1.7, ring=0):
    d = ImageDraw.Draw(im, "RGBA")
    if ring: r = S(6 + 16 * ring); d.ellipse([x - r, y - r, x + r, y + r], outline=(255, 255, 255, int(230 * (1 - ring))), width=S(2))
    p = [(x + a * s * K, y + b * s * K) for a, b in CUR]; d.polygon(p, fill="white", outline="black"); d.line(p + [p[0]], fill="black", width=S(1))
BG1 = ST.draw(running=1)
crop = json.load(open(D + "crop.json"))      # the visible frame inside the window's picture
WX, WY = (WW - crop[2]) // 2, S(14)
mask = Image.new("L", (crop[2], crop[3])); ImageDraw.Draw(mask).rounded_rectangle([0, 0, crop[2] - 1, crop[3] - 1], 14, fill=255)
sh = Image.new("L", (WW, WH)); ImageDraw.Draw(sh).rounded_rectangle([WX, WY + 14, WX + crop[2], WY + crop[3] + 14], 20, fill=150); sh = sh.filter(ImageFilter.GaussianBlur(26))
BGW = BG1.copy(); BGW.paste((8, 16, 40), (0, 0), sh)
def take(name):
    fs = sorted(glob.glob(D + "take-%s-%s/*.jpg" % (LANG, name))); return [(int(os.path.basename(f)[:-4]), f) for f in fs]
def at(tk, t):
    b = tk[0][1]
    for a, f in tk:
        if a <= t: b = f
        else: break
    return b
_c = {}
def win(f, dy=0, alpha=1.0):
    if f not in _c: _c.clear(); _c[f] = Image.open(f).convert("RGB").crop((crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3]))
    im = BGW.copy(); im.paste(_c[f], (WX, WY + dy), mask); return im if alpha >= 1 else Image.blend(BG1, im, alpha)
frames, durs = [], []
STR = {}
def strip(cap):
    if cap not in STR:
        f = Image.new("RGB", (OW, STRIP), "#0b1026"); d = ImageDraw.Draw(f); n = len(T); w, g = 26, 7; x = 34
        for i in range(n): d.rounded_rectangle([x + i * (w + g), STRIP / 2 - 2, x + i * (w + g) + w, STRIP / 2 + 2], 2, fill="#d7b46a" if i <= cap else "#2a3466")
        d.text((OW / 2, STRIP / 2), T[cap], font=font("SemiBold", 25), fill="#eef3f8", anchor="mm"); d.text((OW - 34, STRIP / 2), "Nakaniwa", font=font("Bold", 19), fill="#8f9abd", anchor="rm"); STR[cap] = f
    return STR[cap]
def out(im, cam, cap, n, fade=None):
    z, cx, cy = cam; w, h = WW / z, WH / z
    x = min(max(cx - w / 2, 0), WW - w); y = min(max(cy - h / 2, 0), WH - h)
    f = Image.new("RGB", (OW, OH + STRIP)); f.paste(im.resize((OW, OH), Image.LANCZOS, box=(x, y, x + w, y + h)), (0, 0)); f.paste(strip(cap), (0, OH))
    if fade is not None: f = Image.blend(LAST, f, fade)
    ms = 1000 / FPS * n
    if frames and max(m for _, m in ImageChops.difference(f, frames[-1]).getextrema()) <= 10: durs[-1] += ms; return
    frames.append(f); durs.append(ms)
def ease(t): t = min(max(t, 0), 1); return t * t * (3 - 2 * t)
def lerp(a, b, t): return tuple(p + (q - p) * t for p, q in zip(a, b))
FULL = (1.0, WW / 2, WH / 2)
def log(name): return {k: int(float(v) * (1000 if "." in v else 1)) for k, v in (l.split() for l in open(D + "take-%s-%s.log" % (LANG, name)) if len(l.split()) == 2 and l.split()[1].replace(".", "").isdigit())}
def appear(tk):
    r = Image.open(tk[0][1]).convert("L").resize((60, 38))
    for t, f in tk:
        if sum(ImageChops.difference(r, Image.open(f).convert("L").resize((60, 38))).tobytes()) / 2280 > 25: return t
def play(tk, a, e, cap, speed=1.0, cam=None, fade=0, capat=None):
    global LAST
    LAST = frames[-1]; n = int((e - a) / 1000 / speed * FPS)
    for i in range(n):
        t = a + i * 1000 / FPS * speed
        out(win(at(tk, t)), cam(t) if cam else FULL, cap, 1, (i + 1) / fade if i + 1 < fade else None)
# 1. Windows: a click on Nakaniwa in the taskbar
n = int(FPS * 1.5); lx, ly = (S(v) for v in ST.spot("nakaniwa"))
for i in range(n):
    t = ease(i / (n - 7)); x, y = lerp((S(980), S(430)), (lx, ly), t); c = max(0, i - (n - 6))
    im = ST.draw(hover=ease((t - .9) * 10), press=[0, .6, 1, 1, .6, .2][c] if c else 0); cursor(im, x, y, ring=c / 6 if c else 0); out(im, FULL, 0, 1)
# 2. the window opens: its start screen (the wait is shortened), then the desktop
tk = take("open"); q = appear(tk); a = tk[0][0]
for i in range(6):
    k = 1 - (1 - (i + 1) / 6) ** 3; w0 = win(at(tk, a)); z = .90 + .10 * k; cx, cy = WX + crop[2] / 2, WY + crop[3] / 2
    big = w0.transform((WW, WH), Image.AFFINE, (1 / z, 0, cx - cx / z, 0, 1 / z, cy - cy / z), Image.BICUBIC); m = Image.new("L", (WW, WH))
    ImageDraw.Draw(m).rounded_rectangle([cx - crop[2] / 2 * z, cy - crop[3] / 2 * z, cx + crop[2] / 2 * z - 1, cy + crop[3] / 2 * z - 1], 14, fill=int(255 * k)); im = BG1.copy(); im.paste(big, (0, 0), m); out(im, FULL, 0, 1)
play(tk, a, a + 900, 0); play(tk, q - 150, q + 1900, 1)
# 3. the idea, typed in Make a rice (sped up, its start is cut); the camera goes closer, then back
tk = take("idea"); L = log("idea"); ZOOM = (1.42, WX + 1040, WY + 470); f0 = L["shown"] - 850
play(tk, L["start"] + 250, L["click"] + 300, 2, 1.2)
play(tk, f0, L["end"] - 100, 2, 1.45, lambda t: lerp(FULL, ZOOM, min(ease((t - L["shown"]) / 1000), 1 - ease((t - L["end"] + 1100) / 1000))))
# 4. the changes, one by one
tk = take("live"); L = log("live"); play(tk, L["start"] + 300, L["dock"] + 1900, 3)
# 5. the finished look
tk = take("result"); L = log("result"); play(tk, L["start"], L["end"], 4); durs[-1] += 2200
frames[0].save(OUT, save_all=True, append_images=frames[1:], duration=[round(x) for x in durs], loop=0, quality=80, method=4, kmin=3, kmax=8, minimize_size=False)
print(len(frames), "frames", sum(durs) / 1000, "s", os.path.getsize(OUT))
r = Image.open(OUT); pick = [int(i * (r.n_frames - 1) / 19) for i in range(20)]; sheet = Image.new("RGB", (4 * 640, 5 * 432))
for j, i in enumerate(pick): r.seek(i); r.load(); sheet.paste(r.convert("RGB").resize((640, 432)), (j % 4 * 640, j // 4 * 432))
sheet.save(D + "sheet-%s.png" % LANG)
# every frame as a browser shows it, against the picture it was made from: blocks that stayed behind?
r = Image.open(OUT); worst = []
if r.n_frames == len(frames):
    for i, f in enumerate(frames):
        r.seek(i); d = ImageChops.difference(r.convert("RGB"), f).convert("L").resize((80, 54), Image.BOX); worst.append((d.getextrema()[1], i))
print(r.n_frames, "worst blocks", sorted(worst)[-6:])
for j, (_, i) in enumerate(sorted(worst)[-2:]): r.seek(i); r.convert("RGB").save(D + "worst-%s-%d.png" % (LANG, j))
at_ = [0]; [at_.append(at_[-1] + x) for x in durs]
print("result part", round((sum(durs) - at_[next(i for i, x in enumerate(at_) if x >= sum(durs) - 15500)]) / 1000, 1))
