"""Redraw a built draft from its plan (the element list the builder used) with the uploaded pictures, for compare.jpg when
Studio isn't drawing (screen_capture timed out on 2026-11-04). The inner check proves every built box equals its plan
box (0.00 px, rotation-aware) and the Studio layout dump confirmed the pictures / tints / ScaleType, so this redraw shows
what Studio draws at 1920 x 1080. Text: Studio's bundled FredokaOne / Montserrat Black at box height / 1.22, shrunk
to fit the width (TextScaled). usage: python3 check/redraw_plan.py <plan.lua> <out.png> [--crop K_SPLAT,...]"""
import json, math, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

plan_path, out_path = sys.argv[1], sys.argv[2]
CROP = set(sys.argv[sys.argv.index("--crop") + 1].split(",")) if "--crop" in sys.argv else {"K_SPLAT"}
K = 2
FONT = {"FredokaOne": "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/FredokaOne-Regular.ttf",
        "Montserrat:Black": "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/Montserrat-Black.ttf"}
owner = json.load(open("pieces.json"))["owner"]
TOKEN = re.compile(r'(\w+)=("(?:[^"\\]|\\.)*"|\{[^{}]*\}|[-\d.]+)')
def parse(line):
    e = {}
    for k, v in TOKEN.findall(line):
        if v.startswith('"'): e[k] = json.loads(v)
        elif v.startswith("{"): e[k] = [json.loads(x) if x.startswith(chr(34)) else float(x) for x in v[1:-1].split(",")]
        else: e[k] = float(v)
    return e
els = [parse(l) for l in open(plan_path, encoding="utf-8") if l.strip().startswith("{i=")]
W, H = 1920, 1080
canvas = Image.new("RGBA", (W * K, H * K), (0, 0, 0, 255))
def paste(layer, cx, cy, rot):
    global canvas
    if abs(rot) > 0.01:
        layer = layer.rotate(-rot, resample=Image.BICUBIC, expand=True)
    full = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    full.paste(layer, (int(round(cx * K - layer.size[0] / 2)), int(round(cy * K - layer.size[1] / 2))))
    canvas = Image.alpha_composite(canvas, full)
made = {0: dict(cx=W / 2, cy=H / 2, w=W, h=H, rot=0.0, vis=True)}
for e in els:
    p = made[int(e["p"])]
    ox, oy = e["cx"] - p["w"] / 2, e["cy"] - p["h"] / 2
    th = math.radians(p["rot"])
    cx, cy = p["cx"] + ox * math.cos(th) - oy * math.sin(th), p["cy"] + ox * math.sin(th) + oy * math.cos(th)
    rot = p["rot"] + e.get("r", 0.0)
    vis = p["vis"] and e.get("v", 1) != 0
    made[int(e["i"])] = dict(cx=cx, cy=cy, w=e["w"], h=e["h"], rot=rot, vis=vis)
    if not vis:
        continue
    w, h = max(1, round(e["w"] * K)), max(1, round(e["h"] * K))
    if "bg" in e and e["k"] != "T":
        bg = e["bg"]; m = Image.new("L", (w, h), 0)
        rad = min(e.get("corner", 0) * K, min(w, h) / 2)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), radius=rad, fill=int(255 * (1 - bg[3])))
        layer = Image.new("RGBA", (w, h), tuple(int(c) for c in bg[:3]) + (0,)); layer.putalpha(m)
        paste(layer, cx, cy, rot)
    if "img" in e:
        pic = Image.open("final/%s.png" % owner[e["img"]]).convert("RGBA")
        if owner[e["img"]] in CROP:     # ScaleType Crop: cover the box, centred
            s = max(w / pic.size[0], h / pic.size[1])
            pic = pic.resize((max(w, round(pic.size[0] * s)), max(h, round(pic.size[1] * s))), Image.LANCZOS)
            l, t = (pic.size[0] - w) // 2, (pic.size[1] - h) // 2
            pic = pic.crop((l, t, l + w, t + h))
        else:
            pic = pic.resize((w, h), Image.LANCZOS)
        a = np.asarray(pic).astype(float)
        if "tint" in e: a[..., :3] *= np.array(e["tint"][:3]) / 255
        a[..., 3] *= 1 - e.get("imgT", 0)
        paste(Image.fromarray(a.astype(np.uint8)), cx, cy, rot)
    if e["k"] == "T" and e.get("t"):
        fpath = FONT.get(e.get("font", "FredokaOne"), FONT["FredokaOne"])
        size = h / 1.22
        font = ImageFont.truetype(fpath, max(4, round(size)))
        while font.getlength(e["t"]) > w and size > 4:
            size *= 0.97; font = ImageFont.truetype(fpath, round(size))
        col = tuple(int(c) for c in e.get("color", [255, 255, 255, 0])[:3]) + (int(255 * (1 - e.get("color", [0, 0, 0, 0])[3])),)
        pad = 6; layer = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
        ax = e.get("ax", "C"); anchor, tx = {"L": ("lm", pad), "R": ("rm", w + pad), "C": ("mm", w / 2 + pad)}[ax]
        ImageDraw.Draw(layer).text((tx, h / 2 + pad), e["t"], font=font, anchor=anchor, fill=col)
        paste(layer, cx, cy, rot)
canvas.save(out_path)
print(out_path, canvas.size, len(els), "elements")
