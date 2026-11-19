# Sample update pictures for the preview (PLAN §4b): each is what a developer would upload as an update's Image —
# 700 x 672 (2x the card's 350 x 336 art box), a dark square from y 106 down, and the game object popping out above it,
# like the four pictures in the Figma frame. Built from the game's own renders (final_weapons / final_inventory_v2).
import sys, os, random
from PIL import Image, ImageDraw, ImageFilter, ImageChops
REF = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(REF, "update_list", "preview", "art", "sample")
W, H, TOP = 700, 672, 106
SPLATS = [os.path.join(REF, "update_list", "preview", "art", "ink", f"splat{i}.webp") for i in range(1, 6)]
G = os.path.join(REF, "final_weapons", "preview", "art")
S = os.path.join(REF, "final_inventory_v2", "preview", "art", "skins")
ENTRIES = [  # key, picture, top colour, bottom colour, glow, width (fraction of 700), rotation, centre y, seed
    ("inspect",  f"{S}/InkAK_KoiPond.png",            "#3a2a72", "#140f2b", "#ff7a3d", 0.98, 18, 300, 1),
    ("parties",  f"{S}/InkBurstRifle_DragonGate.png", "#1d5a63", "#0b1f24", "#ffd21f", 0.96, -16, 300, 2),
    ("sniper",   f"{G}/guns_fit/InkSniper.png",       "#22305c", "#0c1226", "#5fd4ff", 0.98, 0, 290, 3),
    ("thirdp",   f"{S}/InkPistol_PaperLantern.png",   "#5c1f33", "#1f0b12", "#ff5a7a", 0.74, -12, 300, 4),
    ("ffa",      f"{G}/guns_fit/InkShotgun.png",      "#5b3a12", "#1f1306", "#ffb02e", 0.98, 14, 300, 5),
    ("specials", f"{G}/guns/ability_splash.png",      "#14476b", "#081a29", "#3fd2ff", 0.80, 0, 330, 6),
    ("grenade",  f"{G}/guns_fit/InkGrenade.png",      "#2f4d1a", "#0f1a08", "#b2f02c", 0.70, -8, 300, 7),
    ("arsenal",  f"{G}/guns/InkRPG.png",              "#3d1f5c", "#140a22", "#c77dff", 1.00, -20, 300, 8),
    ("skins",    f"{S}/InkAK_DripStripes.png",        "#5c1450", "#1e0619", "#4ff0ff", 0.98, 16, 300, 9),
    ("raincloud",f"{G}/guns/ability_raincloud.png",   "#1f3550", "#0a121c", "#9fd3ff", 0.80, 0, 330, 10),
    ("tidepool", f"{S}/InkAK_TidePool.png",           "#0f4b5c", "#06191f", "#49f365", 0.98, -14, 300, 11),
]
def hexc(h): h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
def make(key, pic, c0, c1, glow, wf, rot, cy, seed):
    rnd = random.Random(seed)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # the dark square: vertical gradient
    sq = Image.new("RGBA", (W, H - TOP))
    a, b = hexc(c0), hexc(c1)
    d = ImageDraw.Draw(sq)
    for y in range(H - TOP):
        p = y / (H - TOP - 1)
        d.line([(0, y), (W, y)], fill=tuple(round(a[i] + (b[i] - a[i]) * p) for i in range(3)) + (255,))
    # decals: two soft white ink splats (like the grey stickers in the frame's pictures)
    for (sx, sy, ss, al) in [(-60, 150, 300, 34), (470, 330, 300, 30)]:
        sp = Image.open(rnd.choice(SPLATS)).convert("RGBA").resize((ss, ss)).rotate(rnd.randint(0, 359))
        mask = sp.split()[3].point(lambda v: v * al // 255)
        white = Image.new("RGBA", sp.size, (255, 255, 255, 255)); white.putalpha(mask)
        sq.alpha_composite(white, (sx, sy))
    # a coloured glow behind the object
    gl = Image.new("RGBA", (W, H - TOP), (0, 0, 0, 0)); gd = ImageDraw.Draw(gl)
    gd.ellipse([W * 0.12, (cy - TOP) - 170, W * 0.88, (cy - TOP) + 190], fill=hexc(glow) + (110,))
    gl = gl.filter(ImageFilter.GaussianBlur(70))
    sq.alpha_composite(gl)
    im.alpha_composite(sq, (0, TOP))
    # the object, rotated, popping out above the square's top
    ob = Image.open(pic).convert("RGBA")
    ob = ob.crop(ob.getbbox())
    tw = int(W * wf); th = int(ob.height * tw / ob.width)
    ob = ob.resize((tw, th), Image.LANCZOS).rotate(rot, expand=True, resample=Image.BICUBIC)
    ob = ob.crop(ob.getbbox())
    if ob.height > 560: ob = ob.resize((int(ob.width * 560 / ob.height), 560), Image.LANCZOS)
    if ob.width > 690: ob = ob.resize((690, int(ob.height * 690 / ob.width)), Image.LANCZOS)
    x = (W - ob.width) // 2; y = max(4, cy - ob.height // 2 - 40)
    sh = Image.new("RGBA", ob.size, (0, 0, 0, 0)); sh.putalpha(ob.split()[3].point(lambda v: v * 120 // 255))
    sh = sh.filter(ImageFilter.GaussianBlur(10))
    im.alpha_composite(sh, (x + 10, y + 16))
    im.alpha_composite(ob, (x, y))
    im.save(os.path.join(OUT, key + ".png"))
    return key, ob.size, (x, y)
for e in ENTRIES: print(make(*e))
