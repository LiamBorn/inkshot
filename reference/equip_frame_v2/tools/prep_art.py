# Prepares the Equip frame v2 preview art from the Figma exports (reference/equip_frame_v2/figma/parts) and the
# v1 preview art (reference/equip_frame/preview/art).
#   - the 5 rarity tiles and the green button were exported over Figma's canvas grey (30,30,30): their corners are
#     cut back to transparent with the design's own corner radius (tile r19 inset 1, button r7 + 4 px outline);
#   - "button_gold" is the same button turned gold for the join-only Spawn button (proposal, not in the Figma yet).
# Run: python3 tools/prep_art.py
import os, shutil
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
PARTS = os.path.join(ROOT, "figma", "parts")
V1 = os.path.join(ROOT, "..", "equip_frame", "preview")
OUT = os.path.join(ROOT, "preview", "art")
SS = 4

def rounded_mask(size, box, radius):
    w, h = size
    m = Image.new("L", (w * SS, h * SS), 0)
    ImageDraw.Draw(m).rounded_rectangle([box[0] * SS, box[1] * SS, box[2] * SS - 1, box[3] * SS - 1], radius * SS, fill=255)
    return m.resize((w, h), Image.LANCZOS)

def cut(src, dst, box, radius, crop=True):
    im = Image.open(os.path.join(PARTS, src)).convert("RGBA")
    mask = rounded_mask(im.size, box, radius)
    a = Image.composite(im.getchannel("A"), Image.new("L", im.size, 0), mask)
    im.putalpha(a)
    if crop:
        im = im.crop(box)
    im.save(os.path.join(OUT, dst), optimize=True)
    return im

for r in ["common", "uncommon", "rare", "epic", "legendary"]:
    cut(f"tile_{r}.png", f"tile_{r}.png", (2, 2, 254, 254), 38, crop=False)  # 128 px tile at 2x, path inset 1, r19

# button: node 359x78 at 2x sits at (20,20) in the 758x196 export (layer blur overflow); its 4 px outside outline
# reaches 8 px further at 2x, radius 7+4 = 11 (22 at 2x)
btn = cut("button_green.png", "button_green.png", (12, 12, 746, 184), 22)

def gold(im):
    px = im.load()
    out = im.copy(); po = out.load()
    import colorsys
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if s > 0.18:  # leave the black outline and white lines alone
                h = (h - 0.205) % 1.0  # green (~0.33) -> gold (~0.12)
                s = min(1, s * 1.02)
                v = min(1, v * 1.04)
            rr, gg, bb = colorsys.hsv_to_rgb(h, s, v)
            po[x, y] = (int(rr * 255), int(gg * 255), int(bb * 255), a)
    return out

gold(btn).save(os.path.join(OUT, "button_gold.png"), optimize=True)

# v1 art reused as is: guns (rendered from the Studio meshes), ability pictograms, dice, the death screen pieces
for name in ["guns/InkAK.png", "guns/InkBurstRifle.png", "guns/InkShotgun.png", "guns/InkSniper.png", "guns/InkPistol.png",
             "guns/InkGrenade.png", "guns/InkRPG.png", "ability_tidalslam.png", "ability_inktempest.png", "dice.webp",
             "padlock.webp", "coin.webp", "border_white.png", "border_shine.png", "splat_white.png", "splat_shine.png",
             "killer_avatar.png", "bg_lobby.jpg", "bg_arena1.jpg", "bg_arena2.jpg"]:
    os.makedirs(os.path.dirname(os.path.join(OUT, name)), exist_ok=True)
    shutil.copy(os.path.join(V1, "art", name), os.path.join(OUT, name))
shutil.copy(os.path.join(V1, "fonts", "FredokaOne-Regular.ttf"), os.path.join(ROOT, "preview", "fonts", "FredokaOne-Regular.ttf"))
# the Figma frame itself, for the "your design" panel
shutil.copy(os.path.join(ROOT, "figma", "group469.png"), os.path.join(OUT, "figma_group469.png"))
print("art ready:", sorted(os.listdir(OUT)))
