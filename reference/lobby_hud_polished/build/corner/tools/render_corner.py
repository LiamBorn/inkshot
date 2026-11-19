"""Draws a HudCorner layout dump (tools/preview_template.lua + the dump call in CHANGES.md) with the real uploaded
pictures (lobby_hud_polished_figma_export/final/R*.png by asset id) and Roblox's font files, cropped to the corner.
  python3 render_corner.py <dump.json> <out.png> [--scale 2]
Montserrat ExtraBold isn't on this Mac (Roblox fetches it): Montserrat Black stands in (a touch heavier)."""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.abspath(os.path.join(HERE, "../../../../.."))
EXPORT = os.path.join(PROJECT, "reference/lobby_hud_polished_figma_export")
FONTS = os.path.join(PROJECT, "reference/lobby_hud_polished/kit/fonts")
uploads = json.load(open(os.path.join(EXPORT, "uploads.json")))
BYID = {v: k for k, v in uploads.items()}
FONT_FILES = {"FredokaOne.json": "FredokaOne-Regular.ttf", "Montserrat.json": "Montserrat-Black.ttf"}

args = sys.argv[1:]
scale = 2.0
if "--scale" in args:
    i = args.index("--scale"); scale = float(args[i + 1]); del args[i:i + 2]
dump = json.load(open(args[0])); out = args[1]
W, H = dump["w"], dump["h"]
x0, y0, x1, y1 = W - 520, 0, W, 300  # the top-right corner
cw, ch = int((x1 - x0) * scale), int((y1 - y0) * scale)
canvas = Image.new("RGBA", (cw, ch), (96, 102, 116, 255))
# a soft vertical gradient so white and dark parts both read
grad = Image.new("RGBA", (1, ch))
for y in range(ch):
    t = y / max(ch - 1, 1)
    grad.putpixel((0, y), (int(118 - 40 * t), int(126 - 40 * t), int(140 - 40 * t), 255))
canvas = grad.resize((cw, ch))
cache = {}

def picture(asset):
    key = BYID.get(asset)
    if key is None:
        return None
    if key not in cache:
        path = os.path.join(EXPORT, "final", key + ".png")
        cache[key] = Image.open(path).convert("RGBA") if os.path.exists(path) else None
    return cache[key]

def paste(layer, e):
    if e.get("r"):
        layer = layer.rotate(-e["r"], resample=Image.BICUBIC, expand=True)
    cx = (e["x"] + e["w"] / 2 - x0) * scale
    cy = (e["y"] + e["h"] / 2 - y0) * scale
    canvas.alpha_composite(layer, (int(round(cx - layer.width / 2)), int(round(cy - layer.height / 2))))

for e in dump["nodes"]:
    if e["c"] == "Section" or e["w"] <= 0 or e["h"] <= 0:
        continue
    if e["x"] > x1 or e["y"] > y1 or e["x"] + e["w"] < x0:
        continue
    w, h = max(1, int(round(e["w"] * scale))), max(1, int(round(e["h"] * scale)))
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    if e["bt"] < 1:
        r = (e.get("crs", 0) * min(e["w"], e["h"]) + e.get("cro", 0)) * scale
        d.rounded_rectangle([0, 0, w - 1, h - 1], radius=min(r, min(w, h) / 2), fill=tuple(e["bg"]) + (int(255 * (1 - e["bt"])),))
    if e.get("i") and e.get("it", 1) < 1:
        img = picture(e["i"])
        if img is not None:
            img = img.resize((w, h), Image.LANCZOS)
            tint = e.get("ic", [255, 255, 255])
            if tint != [255, 255, 255]:
                r_, g_, b_, a_ = img.split()
                r_ = r_.point(lambda v: v * tint[0] // 255); g_ = g_.point(lambda v: v * tint[1] // 255); b_ = b_.point(lambda v: v * tint[2] // 255)
                img = Image.merge("RGBA", (r_, g_, b_, a_))
            if e["it"] > 0:
                a_ = img.split()[3].point(lambda v: int(v * (1 - e["it"])))
                img.putalpha(a_)
            layer.alpha_composite(img)
    if e.get("t") and e.get("tt", 1) < 1:
        size = (e["tb"][1] if e.get("scaled") else e.get("ts", 14)) * scale
        size = max(size, 1)
        # Roblox's TextSize is the line height (TextBounds.Y = TextSize); PIL's size is the em: convert
        file = os.path.join(FONTS, FONT_FILES.get(e.get("font"), "FredokaOne-Regular.ttf"))
        probe = ImageFont.truetype(file, 100)
        ascent, descent = probe.getmetrics()
        font = ImageFont.truetype(file, max(1, int(round(size * 100 / (ascent + descent)))))
        ax = e.get("ax", "Center")
        x = {"Left": 0, "Center": w / 2, "Right": w}[ax]
        anchor = {"Left": "lm", "Center": "mm", "Right": "rm"}[ax]
        color = tuple(e["tc"]) + (int(255 * (1 - e["tt"])),)
        d.text((x, h / 2), e["t"], font=font, fill=color, anchor=anchor)
    paste(layer, e)

ImageDraw.Draw(canvas).text((8, ch - 22), f"{dump['state']}  ({W}x{H} viewport, corner crop, x{scale:g})", fill=(255, 255, 255, 200),
                            font=ImageFont.truetype(os.path.join(FONTS, "BuilderSans-Bold.otf"), 16))
canvas.convert("RGB").save(out)
print("wrote", out, canvas.size)
