"""Redraw check/draw_1080.txt (the draft laid out at 1920x1080 in Studio, in draw order) with the uploaded pictures
(final/<key>.png by asset id) and FredokaOne, then compare it with Figma's render of the group (board part).
Used because screen_capture timed out in the shared Studio (2026-11-04). Approximations: text = FredokaOne at
TextBounds.Y / 1.155 with its outline; ImageColor3 multiplies; Rotation about the centre.
usage: python3 check/render_dump.py  -> check/studio_redraw.png, compare.jpg, check/compare_crops.jpg"""
import json, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONT = "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/FredokaOne-Regular.ttf"
ids = {v.replace("rbxassetid://", ""): k for k, v in json.load(open("uploads.json")).items()}
cache = {}


def pic(asset):
    k = ids.get(asset)
    if k is None:
        return None
    if k not in cache:
        cache[k] = Image.open("final/%s.png" % k).convert("RGBA")
    return cache[k]


canvas = Image.new("RGBA", (1920, 1080), (0, 0, 0, 255))
missing = []
for line in open("check/draw_1080.txt", encoding="utf-8"):
    f = line.rstrip("\n").split("|")
    name, x, y, w, h, rot, vis, kind = f[0], *map(float, f[1:6]), f[6], f[7]
    if vis != "1" or kind == "F":
        continue
    W, H = max(1, int(round(w))), max(1, int(round(h)))
    layer = None
    if kind == "I":
        asset, col, tr, scale = f[8], tuple(int(v) for v in f[9].split(",")), float(f[10]), f[11]
        if not asset:
            continue
        src = pic(asset)
        if src is None:
            missing.append(name)
            continue
        if scale == "Crop":
            k = max(W / src.width, H / src.height)
            s = src.resize((max(W, round(src.width * k)), max(H, round(src.height * k))), Image.LANCZOS)
            l, t = (s.width - W) // 2, (s.height - H) // 2
            layer = s.crop((l, t, l + W, t + H))
        else:
            layer = src.resize((W, H), Image.LANCZOS)
        a = np.asarray(layer).astype(np.float32)
        a[..., :3] *= np.array(col, np.float32) / 255.0
        a[..., 3] *= (1 - tr)
        layer = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
    elif kind == "T":
        text, col, align, tb, stroke = f[8], tuple(int(v) for v in f[9].split(",")), f[10], float(f[11]), f[12]
        size = max(4, int(round(tb / 1.155)))
        font = ImageFont.truetype(FONT, size)
        pad = 6
        layer = Image.new("RGBA", (W + 2 * pad, H + 2 * pad), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        sw, sfill = 0, None
        if stroke:
            c, th = stroke.split("/")
            sw = max(1, int(round(float(th))))
            sfill = tuple(int(v) for v in c.split(",")) + (255,)
        if align == "Left":
            d.text((pad, layer.height / 2), text, font=font, anchor="lm", fill=col + (255,), stroke_width=sw, stroke_fill=sfill)
        else:
            d.text((layer.width / 2, layer.height / 2), text, font=font, anchor="mm", fill=col + (255,), stroke_width=sw, stroke_fill=sfill)
    if layer is None:
        continue
    if abs(rot) > 0.01:
        layer = layer.rotate(-rot, resample=Image.BICUBIC, expand=True)
    cx, cy = x + w / 2, y + h / 2
    canvas.alpha_composite(layer, (int(round(cx - layer.width / 2)), int(round(cy - layer.height / 2))))
canvas = canvas.convert("RGB")
canvas.save("check/studio_redraw.png")
figma = Image.open("figma/figma_group.png").convert("RGB").crop((59, 0, 1979, 1080))
pair = Image.new("RGB", (1920, 1080 * 2 + 12), (255, 255, 255))
pair.paste(figma, (0, 0))
pair.paste(canvas, (0, 1092))
pair.resize((960, (1080 * 2 + 12) // 2), Image.LANCZOS).save("compare.jpg", quality=88)
a, b = np.asarray(figma).astype(np.float32), np.asarray(canvas).astype(np.float32)
d = np.abs(a - b).max(-1)
mask = np.ones_like(d, bool)
mask[20:82, 40:275] = False          # Roblox's own top bar: drawn by Figma as a mock-up, by Roblox's CoreGui in the game
print("pictures not found locally:", missing or "none")
for nm, (x0, y0, x1, y1) in {"whole (minus top bar)": (0, 0, 1920, 1080), "grid": (0, 200, 760, 800), "centre": (780, 40, 1420, 940), "stats": (1340, 590, 1920, 1060), "top right": (1400, 15, 1880, 95)}.items():
    r = d[y0:y1, x0:x1][mask[y0:y1, x0:x1]]
    print("%-22s mean %.2f  px>32 %.2f%%  px>64 %.2f%%" % (nm, r.mean(), (r > 32).mean() * 100, (r > 64).mean() * 100))
crops = [(40, 130, 760, 800), (780, 40, 1420, 940), (1340, 590, 1920, 1060)]
rows = []
for c in crops:
    fa, sb = figma.crop(c), canvas.crop(c)
    row = Image.new("RGB", (fa.width * 2 + 8, fa.height), (255, 255, 255))
    row.paste(fa, (0, 0)); row.paste(sb, (fa.width + 8, 0))
    rows.append(row)
H = sum(r.height for r in rows) + 8 * (len(rows) - 1)
Wd = max(r.width for r in rows)
out = Image.new("RGB", (Wd, H), (255, 255, 255))
yy = 0
for r in rows:
    out.paste(r, (0, yy)); yy += r.height + 8
out.save("check/compare_crops.jpg", quality=88)
