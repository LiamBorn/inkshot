"""Inventory v2 faces: the Figma button face (Glow, InnerLine, Shine) baked for each colour the screen needs.
- Thumb faces (80x43, the Your Odds rows): one per rarity (Rarity.lua colours; Mythic = InventoryModel.MythicColor),
  Main gradient top = colour lightened 35 %, bottom = darkened 35 % (the preview's look).
- Grey face (120x60): every Use button while an opening runs.
InnerLine + Shine are Figma OVERLAY layers: baked over that colour's Main (sRGB overlay maths, as the import skill's
prepare.py), same alpha. Glow: the Figma glow's alpha, recoloured along the new top -> bottom.
Sources: ../../../inventory_figma_export (sheet.png + rects.txt raw crops at 2x; final/ for the glows).
Writes final/<Name>.png and faces.json {name: {top, bottom, size}}."""
import json
import numpy as np
from PIL import Image

E = "../../../inventory_figma_export/"
S = 2
sheet = Image.open(E + "sheet.png").convert("RGBA")
rects = dict((e.split()[0], tuple(float(v) for v in e.split()[1:])) for e in open(E + "rects.txt").read().strip().split(";"))
def crop(k):
    x, y, w, h = rects[k]
    return np.asarray(sheet.crop(tuple(round(v * S) for v in (x, y, x + w, y + h))), dtype=np.float64) / 255

def lighten(c, a): return [v + (255 - v) * a for v in c]
def darken(c, a): return [v * (1 - a) for v in c]

def bake(raw, top, bottom, w, h, under=None):
    """raw: (H, W, 4) piece over a (w x h) Main with a 1 px margin; returns baked (H, W, 4)."""
    H, W = raw.shape[:2]
    ys = -1 + (np.arange(H) + 0.5) / S                     # piece rows in Main's space (1 px margin)
    t = np.clip(ys / h, 0, 1)
    base = (np.array(top)[None, :] * (1 - t)[:, None] + np.array(bottom)[None, :] * t[:, None]) / 255
    base = np.repeat(base[:, None, :], W, axis=1)
    if under is not None:
        base = base + under[..., 3:4] * (under[..., :3] - base)
    s, a = raw[..., :3], raw[..., 3]
    ov = np.where(base <= 0.5, 2 * base * s, 1 - 2 * (1 - base) * (1 - s))
    return np.dstack([np.clip(ov, 0, 1), a])

def recolour_glow(glow, otop, obottom, top, bottom):
    rgb, a = glow[..., :3], glow[..., 3]
    lum = lambda c: 0.299 * c[..., 0] + 0.587 * c[..., 1] + 0.114 * c[..., 2]
    lt = lum(np.array(otop) / 255); lb = lum(np.array(obottom) / 255)
    t = np.clip((lum(rgb) - lb) / ((lt - lb) or 1), 0, 1)[..., None]
    col = (np.array(bottom) * (1 - t) + np.array(top) * t) / 255
    return np.dstack([col, a])

def save(arr, name):
    Image.fromarray(np.round(np.clip(arr, 0, 1) * 255).astype(np.uint8)).save("final/" + name + ".png")

faces = {}
RARITY = {"Common": (180, 186, 196), "Uncommon": (112, 214, 120), "Rare": (90, 160, 255), "Epic": (184, 110, 255),
          "Legendary": (232, 96, 104), "Mythic": (255, 201, 61)}
inner80, shine80 = crop("R56"), crop("R57")
glow80 = np.asarray(Image.open(E + "final/R55.png").convert("RGBA"), dtype=np.float64) / 255
for tier, c in RARITY.items():
    top, bottom = lighten(c, 0.35), darken(c, 0.35)
    il = bake(inner80, top, bottom, 80, 43)
    sh = bake(shine80, top, bottom, 80, 43, il)
    save(il, f"Thumb{tier}Inner"); save(sh, f"Thumb{tier}Shine")
    save(recolour_glow(glow80, (124, 251, 255), (0, 72, 255), top, bottom), f"Thumb{tier}Glow")
    faces["Thumb" + tier] = {"top": [round(v) for v in top], "bottom": [round(v) for v in bottom], "size": [80, 43]}
inner120, shine120 = crop("R4"), crop("R5")
glow120 = np.asarray(Image.open(E + "final/R3.png").convert("RGBA"), dtype=np.float64) / 255
top, bottom = (196, 196, 208), (92, 92, 112)
il = bake(inner120, top, bottom, 120, 60)
save(il, "GreyInner"); save(bake(shine120, top, bottom, 120, 60, il), "GreyShine")
save(recolour_glow(glow120, (255, 124, 131), (217, 0, 12), top, bottom), "GreyGlow")
faces["Grey"] = {"top": list(top), "bottom": list(bottom), "size": [120, 60]}
# crate icons (the three crates without Figma art): the preview's rendered crate stickers
for cid in ("StreetPaint", "NeonArcade", "CosmicVault"):
    im = Image.open(f"../../../inventory/preview/assets/crate_{cid}.webp").convert("RGBA")
    f = min(1.0, 512 / max(im.size))
    im.resize((round(im.size[0] * f), round(im.size[1] * f)), Image.LANCZOS).save(f"final/Crate{cid}.png")
    faces["Crate" + cid] = {"size": list(im.size)}
json.dump(faces, open("faces.json", "w"), indent=1)
import os
print(len(os.listdir("final")), "pictures:", " ".join(sorted(os.listdir("final"))))
