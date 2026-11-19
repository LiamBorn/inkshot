"""Redraw Drafts.InventoryScreen_Final from its Studio layout dump (check/template_dump.json: a non-saved copy of `Final`
laid out in a 1920 x 1080 box in Edit mode, dressed like the Figma frame: the seven cards cloned from Templates.Card at the
Figma slots, the Koi Crate's pop-up open, the Koi card's halftone at 25 %) with the real uploaded pictures, because the
Mac's screen was locked on 2026-11-04 (Studio not drawing: no Edit capture, no image fetches). Draw order = the dump's
order (Sibling ZIndex, parents before children); rotation about each box's centre (Roblox Rotation is clockwise);
ScaleType Crop / Fit / Stretch; UIGradient transparency (Rotation 90 = top to bottom); TextScaled FredokaOne at the box
height / 1.155 (the Figma size), shrunk to the width (Studio's bundled FredokaOne-Regular.ttf).
Writes check/studio_redraw.png (2x) and ../compare.jpg (Figma render above, the redraw below) + a diff number.
Run: python3 check/redraw.py   (from build/import)"""
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
EXP = "/Users/liamsantos/Roblox Splatoon/reference/final_inventory_figma_export"
K = 2
FONT = "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/FredokaOne-Regular.ttf"
dump = json.load(open(os.path.join(HERE, "template_dump.json")))
W, H = dump["size"]

# asset id -> local picture
file_of = {}
up = json.load(open(os.path.join(EXP, "uploads.json")))
for key, asset in up.items():
    f = os.path.join(EXP, "final", key + ".png")
    if os.path.exists(f) and asset not in file_of:
        file_of[asset] = f
art = json.load(open(os.path.join(HERE, "..", "art", "uploads.json")))
for name, asset in art.items():
    file_of[asset] = os.path.join(HERE, "..", "art", name + ".png")
file_of["rbxassetid://130896131250780"] = "/Users/liamsantos/Roblox Splatoon/reference/final_settings/build/import/final/R3.png"

canvas = Image.new("RGBA", (W * K, H * K), (0, 0, 0, 255))
missing = set()


def paste(layer, x, y):
    global canvas
    full = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    full.paste(layer, (int(round(x)), int(round(y))))
    canvas = Image.alpha_composite(canvas, full)


def place(layer, e):
    cx, cy = (e["x"] + e["w"] / 2) * K, (e["y"] + e["h"] / 2) * K
    if e.get("r"):
        layer = layer.rotate(-e["r"], resample=Image.BICUBIC, expand=True)
    paste(layer, cx - layer.size[0] / 2, cy - layer.size[1] / 2)


def fit_image(pic, w, h, mode):
    pw, ph = pic.size
    if mode == "Crop":
        s = max(w / pw, h / ph)
        big = pic.resize((max(1, round(pw * s)), max(1, round(ph * s))), Image.LANCZOS)
        ox, oy = (big.size[0] - w) // 2, (big.size[1] - h) // 2
        return big.crop((ox, oy, ox + w, oy + h))
    if mode == "Fit":
        s = min(w / pw, h / ph)
        small = pic.resize((max(1, round(pw * s)), max(1, round(ph * s))), Image.LANCZOS)
        out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        out.paste(small, ((w - small.size[0]) // 2, (h - small.size[1]) // 2))
        return out
    return pic.resize((w, h), Image.LANCZOS)


for e in dump["items"]:
    w, h = max(1, round(e["w"] * K)), max(1, round(e["h"] * K))
    if e.get("bg") is not None and e["c"] != "TextLabel":
        m = Image.new("L", (w, h), 0)
        rad = 0
        if e.get("cr"):
            rad = e["cr"][0] * min(w, h) + e["cr"][1] * K
        ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), radius=rad, fill=int(255 * (1 - e["bgT"])))
        layer = Image.new("RGBA", (w, h), tuple(e["bg"]) + (0,))
        layer.putalpha(m)
        place(layer, e)
    if e.get("img") and e.get("imgT", 0) < 0.999:
        f = file_of.get(e["img"])
        if not f:
            missing.add(e["img"])
        else:
            pic = fit_image(Image.open(f).convert("RGBA"), w, h, e.get("st", "Stretch"))
            arr = np.asarray(pic).astype(float)
            arr[..., :3] *= np.array(e["tint"]) / 255
            arr[..., 3] *= 1 - e["imgT"]
            if e.get("gt"):
                t = (np.arange(h) + 0.5) / h if e.get("gr", 0) % 180 == 90 else (np.arange(w) + 0.5) / w
                tr = np.interp(t, [k[0] for k in e["gt"]], [k[1] for k in e["gt"]])
                if e.get("gr", 0) % 180 == 90:
                    arr[..., 3] *= (1 - tr)[:, None]
                else:
                    arr[..., 3] *= (1 - tr)[None, :]
            place(Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)), e)
    if e["c"] == "TextLabel" and e.get("t"):
        size = h / 1.155
        font = ImageFont.truetype(FONT, max(4, round(size)))
        while font.getlength(e["t"]) > w and size > 4:
            size *= 0.97
            font = ImageFont.truetype(FONT, max(4, round(size)))
        pad = 6
        layer = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
        anchor, tx = {"Left": ("lm", pad), "Right": ("rm", w + pad), "Center": ("mm", w / 2 + pad)}[e["ax"]]
        ImageDraw.Draw(layer).text((tx, h / 2 + pad), e["t"], font=font, anchor=anchor,
                                   fill=tuple(e["tc"]) + (int(255 * (1 - e.get("tT", 0))),))
        place(layer, dict(e, x=e["x"] - pad / K, y=e["y"] - pad / K, w=e["w"] + 2 * pad / K, h=e["h"] + 2 * pad / K))

canvas.save(os.path.join(HERE, "studio_redraw.png"))
fig = Image.open(os.path.join(EXP, "figma_group.png")).convert("RGBA")
# the Figma render has Roblox's top bar mock (skipped by the import): paint the redraw's view of that corner from Figma
red = canvas.convert("RGBA").resize((W, H), Image.LANCZOS)
red_tb = red.copy()
red_tb.paste(fig.crop((0, 0, 240, 70)), (0, 0))
A = np.asarray(fig.convert("RGB")).astype(float)
B = np.asarray(red_tb.convert("RGB")).astype(float)
diff = np.abs(A - B).mean()
out = Image.new("RGB", (W, 2 * H + 16), (255, 255, 255))
out.paste(fig.convert("RGB"), (0, 0))
out.paste(red.convert("RGB"), (0, H + 16))
out.save(os.path.join(HERE, "..", "compare.jpg"), quality=88)
dmap = Image.fromarray(np.clip(np.abs(A - B).mean(axis=2) * 4, 0, 255).astype(np.uint8))
dmap.save(os.path.join(HERE, "diff_x4.png"))
print("redraw", canvas.size, "| compare.jpg", out.size, "| mean |Figma - redraw| %.2f / 255 (top bar corner excluded)" % diff,
      "| pictures from", len(set(file_of.values())), "files | missing:", sorted(missing) or "none")
