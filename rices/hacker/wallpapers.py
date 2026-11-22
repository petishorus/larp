import sys, random, math, glob
from PIL import Image, ImageDraw, ImageFont, ImageFilter
out = sys.argv[1]; W, H = 2400, 1440; random.seed(1337)
def font(sz):
    for p in glob.glob('/home/*/.local/share/fonts/**/JetBrainsMonoNerdFontMono-Regular.ttf', recursive=True) + \
             ['/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf']:
        try: return ImageFont.truetype(p, sz)
        except Exception: pass
    return ImageFont.load_default()
def vignette(img):
    m = Image.radial_gradient('L').resize((W, H))
    m = m.point(lambda v: int(255 * (1 - min(1.0, (v / 255) ** 2.4) * 0.92)))
    return Image.composite(img, Image.new('RGB', (W, H), (0, 0, 0)), m)
def scanlines(img):
    d = ImageDraw.Draw(img, 'RGBA')
    for y in range(0, H, 4): d.line([(0, y), (W, y)], fill=(0, 0, 0, 40))
    return img

# 1 — pluie matrix
img = Image.new('RGB', (W, H), (4, 8, 6)); d = ImageDraw.Draw(img); f = font(22)
chars = '0123456789ABCDEF$#%&*<>/\\|{}[]=+-'
for x in range(0, W, 26):
    head = random.randint(-H, H); length = random.randint(10, 45)
    for k in range(length):
        y = head - k * 26
        if 0 <= y < H:
            a = max(0, 255 - k * 255 // length)
            col = (200, 255, 200) if k == 0 else (57, int(120 + a * 0.5), 20)
            d.text((x, y), random.choice(chars), font=f, fill=tuple(int(c * a / 255) for c in col))
img = img.filter(ImageFilter.GaussianBlur(0.6))
d = ImageDraw.Draw(img); big = font(64)
t = 'root@wsl:~# _'; tw = d.textlength(t, font=big)
d.rectangle([W/2-tw/2-40, H/2-70, W/2+tw/2+40, H/2+70], fill=(0, 0, 0))
d.text((W/2-tw/2, H/2-40), t, font=big, fill=(57, 255, 20))
scanlines(vignette(img)).save(f'{out}/01-matrix.png')

# 2 — grille néon synthwave
img = Image.new('RGB', (W, H), (3, 5, 10)); d = ImageDraw.Draw(img, 'RGBA')
hz = int(H * 0.58)
for r in range(420, 0, -6):
    d.ellipse([W/2-r*2.2, hz-r, W/2+r*2.2, hz+r], fill=(0, 229, 255, 3))
for i in range(-30, 31):
    d.line([(W/2 + i*12, hz), (W/2 + i*260, H)], fill=(0, 229, 255, 150), width=2)
y, step = hz, 6
while y < H:
    d.line([(0, y), (W, y)], fill=(0, 229, 255, 150), width=2); step *= 1.22; y += step
for _ in range(220):
    x, yy = random.randint(0, W), random.randint(0, hz-40)
    d.point((x, yy), fill=(180, 255, 255, random.randint(60, 220)))
d.line([(0, hz), (W, hz)], fill=(57, 255, 20, 255), width=3)
img = img.filter(ImageFilter.GaussianBlur(0.8))
scanlines(vignette(img)).save(f'{out}/02-grid.png')

# 3 — hexdump terminal
img = Image.new('RGB', (W, H), (2, 6, 4)); d = ImageDraw.Draw(img); f = font(20)
for row, y in enumerate(range(20, H, 30)):
    line = f'{row*16:08x}  ' + ' '.join(f'{random.randint(0,255):02x}' for _ in range(16)) + '   ' + \
           ''.join(random.choice('.:-=+*#%@abcdefghijklmnopqrstuvwxyz') for _ in range(16))
    d.text((40, y), (line + '    ') * 2, font=f, fill=(20, 70, 30))
big = font(110); t = 'ACCESS GRANTED'; tw = d.textlength(t, font=big)
glow = Image.new('RGB', (W, H), (0, 0, 0)); g = ImageDraw.Draw(glow)
g.text((W/2-tw/2, H/2-70), t, font=big, fill=(57, 255, 20)); glow = glow.filter(ImageFilter.GaussianBlur(18))
img = Image.blend(img, Image.composite(glow, img, glow.convert('L')), 0.9)
d = ImageDraw.Draw(img); d.text((W/2-tw/2, H/2-70), t, font=big, fill=(200, 255, 200))
sm = font(30); s = '[ uid=0(root) gid=0(root) groups=0(root) ]'; sw = d.textlength(s, font=sm)
d.text((W/2-sw/2, H/2+70), s, font=sm, fill=(0, 229, 255))
scanlines(vignette(img)).save(f'{out}/03-access.png')
