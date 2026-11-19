# Two layout mocks of the INKSHOT loading screen at 1920x1080 (positions measured from the reference video).
import math, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops
REF = "/Users/liamsantos/Roblox Splatoon/reference"
OUT = REF + "/loading_screen"
W, H = 1920, 1080
FONT = "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/FredokaOne-Regular.ttf"
BLUE, PURPLE = (44, 123, 255), (168, 60, 255)
logo = Image.open(OUT + "/logo_source.webp").convert("RGBA")
LW, LH = logo.size
O_CENTER = (1500, 405)  # the crosshair O in source pixels

def tint(img, rgb, alpha):
    a = img.split()[3].point(lambda v: int(v * alpha))
    solid = Image.new("RGBA", img.size, rgb + (0,)); solid.putalpha(a); return solid

def background():
    y = np.linspace(0, 1, H)[:, None]
    top, bot = np.array([10, 12, 24]), np.array([18, 20, 42])
    g = (top + (bot - top) * y[..., None]) * np.ones((H, W, 1))
    bg = Image.fromarray(g.astype(np.uint8), "RGB").convert("RGBA")
    s2 = Image.open(REF + "/group324_export/pieces/Splat2.png").convert("RGBA").resize((1150, 1150)).rotate(18, expand=True)
    s4 = Image.open(REF + "/group324_export/pieces/Splat4.png").convert("RGBA").resize((1050, 1050)).rotate(-25, expand=True)
    bg.alpha_composite(tint(s2, BLUE, 0.13), (-420, 380))
    bg.alpha_composite(tint(s4, PURPLE, 0.13), (1240, -430))
    # vignette
    yy, xx = np.mgrid[0:H, 0:W]
    d = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2)
    v = (np.clip((d - 0.55) / 0.85, 0, 1) ** 1.6 * 200).astype(np.uint8)
    vig = Image.new("RGBA", (W, H), (0, 0, 0, 0)); vig.putalpha(Image.fromarray(v))
    bg.alpha_composite(vig)
    return bg

def text(draw, cx, cy, s, size, fill, stroke=(0, 0, 0), sw=3):
    f = ImageFont.truetype(FONT, size)
    draw.text((cx, cy), s, font=f, fill=fill, anchor="mm", stroke_width=sw, stroke_fill=stroke)

def place_logo(canvas, cx, cy, width, brighten=0.0):
    s = width / LW
    L = logo.resize((int(LW * s), int(LH * s)), Image.LANCZOS)
    x, y = int(cx - L.width / 2), int(cy - L.height / 2)
    canvas.alpha_composite(L, (x, y))
    if brighten > 0:
        canvas.alpha_composite(tint(L, (255, 255, 255), brighten), (x, y))
    return s, x, y, L

# ---- mock 1: loading ----
c = background()
place_logo(c, 960, 389, 960)
d = ImageDraw.Draw(c)
text(d, 960, 757, "Cheating = permanent ban on all accounts, no second chances.", 30, (255, 43, 43), (40, 0, 0), 3)
text(d, 960, 812, "Hold [Shift] to swim as a squid through your own ink and refill it.", 33, (255, 255, 255), (10, 10, 20), 3)
bx0, bx1, by, bh = 650, 1270, 944, 38
bar = Image.new("RGBA", (W, H), (0, 0, 0, 0)); bd = ImageDraw.Draw(bar)
bd.rounded_rectangle((bx0, by - bh // 2, bx1, by + bh // 2), radius=bh // 2, fill=(8, 9, 18, 255), outline=(255, 255, 255, 255), width=4)
fillw = int((bx1 - bx0 - 12) * 0.56)
grad = Image.new("RGBA", (fillw, bh - 12))
ga = np.zeros((bh - 12, fillw, 4), np.uint8)
u = np.linspace(0, 1, fillw)[None, :, None]
ga[..., :3] = (np.array(BLUE) + (np.array(PURPLE) - np.array(BLUE)) * u).astype(np.uint8)
ga[..., 3] = 255
grad = Image.fromarray(ga, "RGBA")
m = Image.new("L", grad.size, 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, fillw - 1, bh - 13), radius=(bh - 12) // 2, fill=255)
grad.putalpha(m)
bar.alpha_composite(grad, (bx0 + 6, by - bh // 2 + 6))
bd.rounded_rectangle((bx0 + 14, by - bh // 2 + 9, bx0 + 6 + fillw - 10, by - bh // 2 + 15), radius=3, fill=(255, 255, 255, 90))
dot = Image.open(REF + "/group324_export/pieces/Splat1.png").convert("RGBA").resize((54, 54))
bar.alpha_composite(tint(dot, PURPLE, 1.0), (bx0 + 6 + fillw - 30, by - 27))
c.alpha_composite(bar)
d = ImageDraw.Draw(c)
text(d, 960, 986, "Fetching your save...", 36, (255, 255, 255), (10, 10, 20), 4)
c.convert("RGB").save(OUT + "/mock_loading.jpg", quality=90)

# ---- mock 2: the power-up (0.3 s after the burst) ----
c = background()
cx, cy, wid = 960, 400, 1296
s = wid / LW
lx, ly = cx - LW * s / 2, cy - LH * s / 2
# chevrons: three nested V's behind the logo, blue left / purple right, white core + glow
chev = Image.new("RGBA", (W, H), (0, 0, 0, 0)); cd = ImageDraw.Draw(chev)
for k in range(3):
    top_y, tip_y, half = 300 - k * 10, 700 + k * 34, 690 + k * 70
    left, tip, right = (cx - half, top_y), (cx, tip_y), (cx + half, top_y)
    cd.line([left, tip], fill=BLUE + (255,), width=14 - 3 * k)
    cd.line([tip, right], fill=PURPLE + (255,), width=14 - 3 * k)
glow = chev.filter(ImageFilter.GaussianBlur(14))
core = Image.new("RGBA", (W, H), (0, 0, 0, 0)); kd = ImageDraw.Draw(core)
for k in range(3):
    top_y, tip_y, half = 300 - k * 10, 700 + k * 34, 690 + k * 70
    kd.line([(cx - half, top_y), (cx, tip_y), (cx + half, top_y)], fill=(255, 255, 255, 230), width=3)
c.alpha_composite(glow); c.alpha_composite(glow); c.alpha_composite(chev); c.alpha_composite(core)
# logo glow aura
L = logo.resize((int(LW * s), int(LH * s)), Image.LANCZOS)
PAD = 120
padded = Image.new("L", (L.width + 2 * PAD, L.height + 2 * PAD), 0); padded.paste(L.split()[3], (PAD, PAD))
aura = padded.filter(ImageFilter.GaussianBlur(34))
ag = np.zeros((padded.height, padded.width, 4), np.uint8)
uu = np.linspace(0, 1, padded.width)[None, :, None]
ag[..., :3] = (np.array(BLUE) + (np.array(PURPLE) - np.array(BLUE)) * uu).astype(np.uint8)
ag[..., 3] = (np.asarray(aura) * 0.8).astype(np.uint8)
c.alpha_composite(Image.fromarray(ag), (int(lx) - PAD, int(ly) - PAD))
place_logo(c, cx, cy, wid, brighten=0.18)
# the ink shot through the O: tapered trail to the right edge + a glossy head + droplets
ox, oy = lx + O_CENTER[0] * s, ly + O_CENTER[1] * s
trail = Image.new("RGBA", (W, H), (0, 0, 0, 0)); td = ImageDraw.Draw(trail)
hx, hy = 1835, oy - 34
for i in range(60):
    u0, u1 = i / 60, (i + 1) / 60
    x0, x1 = ox + (hx - ox) * u0, ox + (hx - ox) * u1
    y0, y1 = oy + (hy - oy) * u0, oy + (hy - oy) * u1
    w0, w1 = 3 + 34 * u0 ** 1.4, 3 + 34 * u1 ** 1.4
    col = tuple(int(PURPLE[j] + (255 - PURPLE[j]) * u0 * 0.35) for j in range(3))
    td.polygon([(x0, y0 - w0 / 2), (x1, y1 - w1 / 2), (x1, y1 + w1 / 2), (x0, y0 + w0 / 2)], fill=col + (int(90 + 150 * u0),))
td.ellipse((hx - 40, hy - 24, hx + 34, hy + 24), fill=PURPLE + (255,))
td.ellipse((hx - 14, hy - 16, hx + 16, hy - 3), fill=(255, 255, 255, 230))
td.line([(ox, oy), (hx - 30, hy)], fill=(255, 255, 255, 200), width=3)
rnd = random.Random(7)
for i in range(16):
    u = rnd.uniform(0.15, 0.95)
    px, py = ox + (hx - ox) * u + rnd.uniform(-10, 10), oy + (hy - oy) * u + rnd.uniform(-34, 34)
    r = rnd.uniform(3, 8)
    td.ellipse((px - r, py - r, px + r, py + r), fill=(BLUE if rnd.random() < 0.4 else PURPLE) + (220,))
c.alpha_composite(trail.filter(ImageFilter.GaussianBlur(1)))
# lock-on ring on the O
ring = Image.new("RGBA", (W, H), (0, 0, 0, 0)); rd = ImageDraw.Draw(ring)
R = 152 * s * 1.25
rd.ellipse((ox - R, oy - R, ox + R, oy + R), outline=(255, 255, 255, 170), width=5)
c.alpha_composite(ring.filter(ImageFilter.GaussianBlur(1.5)))
# sparkles
sp = Image.new("RGBA", (W, H), (0, 0, 0, 0)); sd = ImageDraw.Draw(sp)
for i in range(18):
    a = rnd.uniform(0, 2 * math.pi); rr = rnd.uniform(420, 760)
    px, py = cx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.45
    k = rnd.uniform(5, 13)
    col = rnd.choice([(255, 255, 255), (150, 210, 255), (230, 160, 255)])
    sd.polygon([(px, py - k), (px + k * 0.25, py - k * 0.25), (px + k, py), (px + k * 0.25, py + k * 0.25), (px, py + k), (px - k * 0.25, py + k * 0.25), (px - k, py), (px - k * 0.25, py - k * 0.25)], fill=col + (235,))
c.alpha_composite(sp.filter(ImageFilter.GaussianBlur(0.6)))
c.convert("RGB").save(OUT + "/mock_powerup.jpg", quality=90)
print("ok")
