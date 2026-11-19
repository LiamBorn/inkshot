"""LobbyHUDNew build art (2026-10-19):
  * ShineMask silhouettes: white RGB, the part's own alpha, same framing as the uploaded Body pictures
    (UiFx.Shine draws its light band through them; coloured art can't brighten itself).
  * Goo trail (plan M5): a 9-slice puddle capsule (white, tinted with the hovered button's ink at runtime,
    soft 4 px edge at design size) and its gloss highlight.
"""
import os
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
FINAL = os.path.join(HERE, "..", "..", "lobby_hud_new_figma_export", "final")
OUT = os.path.join(HERE, "art")
MASKS = {"R53": "mask_spawn", "R6": "mask_loadout", "R15": "mask_inventory", "R24": "mask_shop",
         "R33": "mask_gamemodes", "R42": "mask_pass"}

for key, name in MASKS.items():
    im = Image.open(os.path.join(FINAL, key + ".png")).convert("RGBA")
    a = im.split()[3]
    white = Image.new("RGBA", im.size, (255, 255, 255, 0))
    white.putalpha(a)
    white.save(os.path.join(OUT, name + ".png"))
    print(name, im.size, "opaque px", sum(1 for v in a.getdata() if v > 8))

# puddle: 2x of a 66 px tall capsule, room for the soft edge
S = 2
H = 66 * S
PAD = 6 * S
W = 256
img = Image.new("L", (W + PAD * 2, H + PAD * 2), 0)
d = ImageDraw.Draw(img)
d.rounded_rectangle([PAD, PAD, PAD + W - 1, PAD + H - 1], radius=H // 2, fill=int(255 * 0.9))
img = img.filter(ImageFilter.GaussianBlur(4 * S / 2))
puddle = Image.new("RGBA", img.size, (255, 255, 255, 0))
puddle.putalpha(img)
puddle.save(os.path.join(OUT, "goo_puddle.png"))
print("goo_puddle", puddle.size)

# gloss: a thin highlight along the top third, fading downwards
gh = int(H * 0.34)
g = Image.new("L", (W + PAD * 2, H + PAD * 2), 0)
gd = ImageDraw.Draw(g)
inset = int(H * 0.22)
gd.rounded_rectangle([PAD + inset, PAD + int(H * 0.12), PAD + W - 1 - inset, PAD + int(H * 0.12) + gh], radius=gh // 2, fill=255)
g = g.filter(ImageFilter.GaussianBlur(2 * S))
# vertical fade
fade = Image.linear_gradient("L").resize(g.size).point(lambda v: 255 - v)
g = Image.composite(g, Image.new("L", g.size, 0), fade)
gloss = Image.new("RGBA", g.size, (255, 255, 255, 0))
gloss.putalpha(g)
gloss.save(os.path.join(OUT, "goo_gloss.png"))
print("goo_gloss", gloss.size)
