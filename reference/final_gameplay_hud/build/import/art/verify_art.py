"""Checks for the template art (run after make_art.py):
1. each <Name>Panel tinted #08080B at the Figma fill opacity vs the import's picture of the same layer (Figma's render),
   composited over grey; each <Name>Gloss at ImageTransparency 0.9 vs the import's gloss picture;
2. Roblox-style 9-slice rendering (corners at SliceScale, edges and centre stretched) at 1.0x and 1.7x the width,
   saved to check/nineslice.png for a look at the ends."""
import json
import numpy as np
from PIL import Image

EXP = "/Users/liamsantos/Roblox Splatoon/reference/final_gameplay_hud_figma_export/final/"
out = json.load(open("out.json"))


def load(p):
    return np.asarray(Image.open(p).convert("RGBA")).astype(float)


def over(a, bg=(128, 128, 128)):
    k = a[..., 3:4] / 255.0
    return a[..., :3] * k + np.array(bg, float) * (1 - k)


def tint(a, rgb, transp):
    t = a.copy()
    t[..., :3] = a[..., :3] * np.array(rgb, float) / 255.0
    t[..., 3] = a[..., 3] * (1 - transp)
    return t


def nineslice(a, sc, W, H, scale=1.0):
    """Roblox ScaleType.Slice: SliceCenter rect (image px); fixed corners drawn at `scale`."""
    x0, y0, x1, y1 = sc
    h, w = a.shape[:2]
    cols = [(0, x0), (x0, x1), (x1, w)]
    rows = [(0, y0), (y0, y1), (y1, h)]
    fw = [int(round(x0 * scale)), None, int(round((w - x1) * scale))]
    fh = [int(round(y0 * scale)), None, int(round((h - y1) * scale))]
    fw[1] = W - fw[0] - fw[2]
    fh[1] = H - fh[0] - fh[2]
    img = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    yy = 0
    for r, (ra, rb) in enumerate(rows):
        xx = 0
        for c, (ca, cb) in enumerate(cols):
            if cb > ca and rb > ra and fw[c] > 0 and fh[r] > 0:
                canvas.paste(img.crop((ca, ra, cb, rb)).resize((fw[c], fh[r]), Image.BILINEAR), (xx, yy))
            xx += fw[c]
        yy += fh[r]
    return np.asarray(canvas).astype(float)


PAIRS = [("TimerPanel", "R3", 0.06), ("TagPanel", "R5", 0.06), ("CurrencyPanel", "R66", 0.06), ("KillStrip", "R60", 0.12), ("MapPanel", "R1", 0.06),
         ("TagGloss", "R6", 0.9), ("CurrencyGloss", "R67", 0.9), ("KillStripGloss", "R55", 0.9), ("MapGloss", "R2", 0.9)]
for name, key, tr in PAIRS:
    a = load(out[name]["file"])
    ref = load(EXP + key + ".png")
    col = (8, 8, 11) if "Gloss" not in name else (255, 255, 255)
    t = tint(a, col, tr)
    h, w = min(t.shape[0], ref.shape[0]), min(t.shape[1], ref.shape[1])
    d = np.abs(over(t[:h, :w]) - over(ref[:h, :w]))
    m = (t[:h, :w, 3] > 0) | (ref[:h, :w, 3] > 0)
    print("%-15s vs import %-4s size %s/%s  mean %.2f  max %.0f (of 255, over grey)" % (name, key, list(a.shape[1::-1]), list(ref.shape[1::-1]), d[m].mean(), d[m].max()))
# 9-slice stretch sheet
tiles = []
for name in ["TimerPanel", "TimerGloss", "TagPanel", "TagGloss", "CurrencyPanel", "CurrencyGloss", "KillStrip", "KillStripFill", "KillStripGloss", "KillStripGlow", "MapPanel", "MapGloss", "GooPlate"]:
    rec = out[name]
    a = load(rec["file"])
    if "Gloss" in name:
        a = tint(a, (255, 255, 255), 0.5)
    elif name not in ("GooPlate", "KillStripGlow", "KillStripFill"):
        a = tint(a, (8, 8, 11), 0.06)
    h, w = a.shape[:2]
    same = nineslice(a, rec["slice_center"], w, h)
    err = np.abs(same - a).mean()
    wide = nineslice(a, rec["slice_center"], int(w * 1.7), h)
    print("%-15s 9-slice at its own size vs the PNG: %.3f" % (name, err))
    tiles.append(wide)
W = max(t.shape[1] for t in tiles) + 20
H = sum(t.shape[0] + 14 for t in tiles) + 10
sheet = Image.new("RGBA", (W, H), (60, 120, 70, 255))
y = 10
for t in tiles:
    sheet.alpha_composite(Image.fromarray(t.clip(0, 255).astype(np.uint8)), (10, y))
    y += t.shape[0] + 14
sheet.convert("RGB").save("check/nineslice.png")
print("check/nineslice.png", sheet.size)
