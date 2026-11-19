"""Select A Mode import: matte the Figma pieces (black + white sheet exports, 2x) into PNGs with alpha, build the card
checkers from the raw ui-resources texture, crop the map pictures to the inner plate, and write final/*.png (<= 1024 px).
Run: python3 code/prep_pictures.py   (from build/import)"""
import json
from PIL import Image, ImageOps
import numpy as np

S = 2.0  # sheet scale
PIECES = [  # name, slot (sheet 1x px: x, y, w, h)
    ("sel_ctf", (12, 12, 408.66, 555.74)), ("sel_tdm", (435, 12, 408.66, 555.74)), ("sel_ffa", (858, 12, 408.66, 555.74)),
    ("plate", (1281, 12, 393.6, 536.16)), ("glow", (12, 582, 429.6, 572.2)), ("underline", (456, 582, 593.28, 21.12)),
    ("close", (1064, 582, 99.84, 91)), ("panel_big", (1178, 582, 135, 136.49)), ("panel_small", (1327, 582, 95, 96.63)),
    ("plus", (1436, 582, 22.33, 22.33)),
]
B = np.asarray(Image.open("figma_export/sheet/black.png").convert("RGB")).astype(np.float64)
Wt = np.asarray(Image.open("figma_export/sheet/white.png").convert("RGB")).astype(np.float64)
alpha = 1.0 - (Wt - B).mean(axis=2) / 255.0
alpha = np.clip(alpha, 0, 1)
safe = np.where(alpha > 1e-3, alpha, 1)
col = np.clip(B / safe[..., None], 0, 255)
rgba = np.dstack([col, alpha * 255]).round().astype(np.uint8)
rgba[alpha <= 1e-3] = 0
sheet = Image.fromarray(rgba, "RGBA")
info = {}
def cap(im, limit=1024):
    w, h = im.size
    k = min(1.0, limit / max(w, h))
    if k < 1:
        im = im.resize((max(1, round(w * k)), max(1, round(h * k))), Image.LANCZOS)
    return im, k
for name, (x, y, w, h) in PIECES:
    box = (round(x * S), round(y * S), round((x + w) * S), round((y + h) * S))
    im = sheet.crop(box)
    im, k = cap(im)
    im.save(f"final/{name}.png")
    a = np.asarray(im)[..., 3]
    info[name] = {"px": im.size, "scale": round(S * k, 4), "opaque%": round(float((a > 250).mean() * 100), 1), "clear%": round(float((a < 5).mean() * 100), 1)}

# the card checkers (Card Texture, 264.16 px squares at the inner plate's top-left / top-right): raw texture 280 x 240
# FILL-scaled into 264.16 x 264.16 (cover, centred), 13 % opacity; the left one also carries the "Checker Shade (light top)"
# group = black 8 % masked by the same texture; the right one is the same texture turned 180 degrees (Figma rot -180)
tex = Image.open("figma_export/raw/checker_raw.png").convert("RGBA")
side = round(264.16 * S)  # 528
k = max(side / tex.width, side / tex.height)
big = tex.resize((round(tex.width * k), round(tex.height * k)), Image.LANCZOS)
ox, oy = (big.width - side) // 2, (big.height - side) // 2
sq = np.asarray(big.crop((ox, oy, ox + side, oy + side))).astype(np.float64) / 255.0
ta = sq[..., 3]
c1 = sq[..., :3]; a1 = ta * 0.13              # the texture at 13 %
a2 = ta * 0.08                                # black 8 % masked by the texture
a_out = a1 + a2 * (1 - a1)
c_out = (c1 * a1[..., None] * (1 - a2[..., None])) / np.where(a_out > 1e-6, a_out, 1)[..., None]
left = np.dstack([np.clip(c_out, 0, 1) * 255, a_out * 255]).round().astype(np.uint8)
Image.fromarray(left, "RGBA").save("final/checker_left.png")
right = np.dstack([c1 * 255, a1 * 255]).round().astype(np.uint8)
Image.fromarray(right, "RGBA").rotate(180).save("final/checker_right.png")
info["checker_left"] = {"px": [side, side], "alpha max": int(left[..., 3].max())}
info["checker_right"] = {"px": [side, side], "alpha max": int(right[..., 3].max())}

# the map pictures, cropped to the inner plate (378.36 x 520.92) like Figma's FILL (cover, centred), 2x then capped
iw, ih = 378.36, 520.92
for name, src in (("art_ctf", "figma_export/raw/art_1.jpg"), ("art_tdm", "figma_export/raw/art_4.jpg"), ("art_ffa", "figma_export/raw/art_3.jpg")):
    im = Image.open(src).convert("RGB")
    k = max(iw / im.width, ih / im.height)
    cw, ch = iw / k, ih / k  # crop box in source px
    x0, y0 = (im.width - cw) / 2, (im.height - ch) / 2
    out = im.resize((round(iw * S), round(ih * S)), Image.LANCZOS, box=(x0, y0, x0 + cw, y0 + ch))
    out, kk = cap(out)
    out.save(f"final/{name}.png")
    info[name] = {"px": out.size, "src": im.size, "crop": [round(x0, 1), round(y0, 1), round(cw, 1), round(ch, 1)]}

# the square overlay's grid tile: the raw 900 x 900 ui-resources texture (white squares 45 px, period 90) as is
Image.open("figma_export/raw/grid_raw.png").convert("RGBA").save("final/grid.png")
info["grid"] = {"px": [900, 900], "period": 90, "tileScale": 0.44405}
json.dump(info, open("work/pictures.json", "w"), indent=1)
for k2, v in info.items():
    print(k2, v)

# (fix) the plate is a Figma boolean (outer minus inner), which takes Figma's default grey fill: recolour it to the
# frame's RaritiesBackground navy #00051A, keeping its alpha (the shape is one flat colour)
pl = np.asarray(Image.open("final/plate.png").convert("RGBA")).copy()
pl[..., 0], pl[..., 1], pl[..., 2] = 0x00, 0x05, 0x1A
Image.fromarray(pl).save("final/plate.png")
