"""White silhouettes of the WeaponSlots card layers (Figma 1098:2766), at 2x, for the live gun cards.
Every rarity colour is set in Roblox (UIGradient / ImageColor3 on these white pictures), so the five tiers share them.
Geometry: the Figma paths (design px), square card = its 100 x 100 face, held card = its 125 x 125 white frame.
Each picture covers exactly its layer's box (the box the binder / template gives the ImageLabel), listed in boxes.json.
  sq_bottom / sq_band     the square face's dark bottom and lightning band
  sq_pattern              the diamond tiles (9.50119 px) over the whole square face
  held_panel              the tilted panel (also the held face's sheen / flash mask)
  held_bottom / held_band the panel's bottom and band
  held_pattern            the tiles (8.937 px from 4.229, 3.584) clipped to the panel
  held_shine              the panel's top shine, white 0.22 -> 0 baked in
usage: python3 make_card_art.py   (reads ../../../../gameplay_hud_weaponslots_figma_export/raw/0f83ed96.png)"""
import json, math, os
import numpy as np
from PIL import Image, ImageDraw

S = 2      # output px per design px
SS = 8     # supersampling
HERE = os.path.dirname(os.path.abspath(__file__))
TILE = Image.open(os.path.join(HERE, "../../../../gameplay_hud_weaponslots_figma_export/raw/0f83ed96.png")).convert("RGBA")

def poly(d):
    """'M0 1L2 3H4V5Z' (absolute M / L / H / V / Z only) -> [(x, y)]"""
    import re
    pts, x, y = [], 0.0, 0.0
    for cmd, args in re.findall(r"([MLHVZ])([^MLHVZ]*)", d):
        nums = [float(v) for v in re.findall(r"-?\d*\.?\d+", args)]
        if cmd in "ML":
            for i in range(0, len(nums), 2):
                x, y = nums[i], nums[i + 1]
                pts.append((x, y))
        elif cmd == "H":
            for v in nums:
                x = v
                pts.append((x, y))
        elif cmd == "V":
            for v in nums:
                y = v
                pts.append((x, y))
    return pts

def bbox(pts):
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    return min(xs), min(ys), max(xs), max(ys)

def canvas(box):
    x0, y0, x1, y1 = box
    W, H = max(1, round((x1 - x0) * S)), max(1, round((y1 - y0) * S))
    return W, H, (W * SS) / (x1 - x0), (H * SS) / (y1 - y0)

def mask(pts, box):
    W, H, kx, ky = canvas(box)
    im = Image.new("L", (W * SS, H * SS), 0)
    ImageDraw.Draw(im).polygon([((x - box[0]) * kx, (y - box[1]) * ky) for x, y in pts], fill=255)
    return im

def tiles(box, origin, size):
    """the tile pattern's alpha over `box` (design px), tiles of `size` from `origin`"""
    W, H, kx, ky = canvas(box)
    big = Image.new("L", (W * SS, H * SS), 0)
    tw = size * kx
    tile = TILE.getchannel("A").resize((max(1, round(tw)), max(1, round(size * ky))), Image.LANCZOS)
    i0 = math.floor((box[0] - origin[0]) / size) - 1
    j0 = math.floor((box[1] - origin[1]) / size) - 1
    i = i0
    while origin[0] + i * size < box[2]:
        j = j0
        while origin[1] + j * size < box[3]:
            px = round((origin[0] + i * size - box[0]) * kx)
            py = round((origin[1] + j * size - box[1]) * ky)
            big.paste(tile, (px, py), None) if False else big.paste(Image.fromarray(np.maximum(np.array(big.crop((px, py, px + tile.width, py + tile.height))), np.array(tile))), (px, py))
            j += 1
        i += 1
    return big

def white(alpha_big, box, name, boxes):
    W, H, _, _ = canvas(box)
    a = alpha_big.resize((W, H), Image.BOX)
    out = Image.merge("RGBA", (Image.new("L", (W, H), 255),) * 3 + (a,))
    out.save(os.path.join(HERE, "out", name + ".png"))
    boxes[name] = {"x": round(box[0], 4), "y": round(box[1], 4), "w": round(box[2] - box[0], 4), "h": round(box[3] - box[1], 4), "px": [W, H]}

SQ_BOTTOM = poly("M0 66.84L52.083 73.444L46.354 67.577L100 74.869V100H0Z")
SQ_BAND = poly("M0 62.089L31.771 66.127L35.937 60.951L100 69.643V74.869L46.354 67.577L52.083 73.444L0 66.84Z")
HELD_PANEL = poly("M4.301 15.5925L121.046 3.7197L117.212 121.304H11.506Z")
HELD_BOTTOM = poly("M9.117 86.25L66.174 91.589L59.826 85.244L118.173 91.755L117.211 121.303H11.506Z")
HELD_BAND = poly("M8.774 81.229L43.837 84.2205L48.228 78.3564L118.374 85.6089L118.173 91.755L59.827 85.2449L66.174 91.59L9.117 86.2506Z")
HELD_SHINE = poly("M4.301 15.5925L121.046 3.7197V21.6409L4.301 33.5136Z")

boxes = {}
white(mask(SQ_BOTTOM, bbox(SQ_BOTTOM)), bbox(SQ_BOTTOM), "sq_bottom", boxes)
white(mask(SQ_BAND, bbox(SQ_BAND)), bbox(SQ_BAND), "sq_band", boxes)
white(tiles((0, 0, 100, 100), (0, 0), 100 * 0.0950119), (0, 0, 100, 100), "sq_pattern", boxes)
pb = bbox(HELD_PANEL)
white(mask(HELD_PANEL, pb), pb, "held_panel", boxes)
white(mask(HELD_BOTTOM, bbox(HELD_BOTTOM)), bbox(HELD_BOTTOM), "held_bottom", boxes)
white(mask(HELD_BAND, bbox(HELD_BAND)), bbox(HELD_BAND), "held_band", boxes)
pat = np.array(tiles(pb, (4.229, 3.584), 116.989 * 0.0763893)).astype(np.float32)
clip = np.array(mask(HELD_PANEL, pb)).astype(np.float32)
white(Image.fromarray((pat * clip / 255).astype(np.uint8)), pb, "held_pattern", boxes)
sb = bbox(HELD_SHINE)
m = np.array(mask(HELD_SHINE, sb)).astype(np.float32)
ramp = np.linspace(0.22, 0.0, m.shape[0], dtype=np.float32)[:, None]
white(Image.fromarray((m * ramp).astype(np.uint8)), sb, "held_shine", boxes)
json.dump(boxes, open(os.path.join(HERE, "boxes.json"), "w"), indent=1)
for k, v in boxes.items():
    print(k, v)
