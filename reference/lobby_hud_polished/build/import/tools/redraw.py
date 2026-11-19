"""Redraw a Studio layout dump (tools/dump.lua at 1920 x 1080) with the uploaded pictures and Studio's own font files,
over Figma's Background render, and compare it with Figma's renders of the frame and the two page-level overlays.
usage (plain python3): python3 tools/redraw.py dumps/<name>_1920x1080.json <out prefix>
Writes <prefix>_redraw.png, <prefix>_compare.jpg (Figma | Studio redraw | 4x difference) and prints the mean
difference per section (the Matching Bar region is masked: it is not part of this import)."""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
EXPORT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "..", "lobby_hud_polished_figma_export"))
FONTDIR = "/Applications/RobloxStudio.app/Contents/Resources/content/fonts"
FONTS = {"FredokaOne": (os.path.join(FONTDIR, "FredokaOne-Regular.ttf"), 1.21, 0),
         "Montserrat": (os.path.join(FONTDIR, "Montserrat-Bold.ttf"), 1.219, 1)}  # ExtraBold is downloaded at runtime: Bold + 1 px

dump = json.load(open(sys.argv[1]))
prefix = sys.argv[2]
W, H = dump["w"], dump["h"]
ids = json.load(open(os.path.join(EXPORT, "uploads.json")))
file_of = {v: os.path.join(EXPORT, "final", k + ".png") for k, v in ids.items()}

items = dump["items"]
kids = {}
for n, e in enumerate(items):
    parent = e["p"].rsplit(".", 1)[0] if "." in e["p"] else ""
    e["_n"] = n
    kids.setdefault(parent, []).append(e)

canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))


def comp(layer, x, y):
    global canvas
    full = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    full.paste(layer, (int(round(x)), int(round(y))))  # straight copy: a mask would square the alpha
    canvas = Image.alpha_composite(canvas, full)


def place(layer, e, pad=0):
    cx, cy = e["x"] + e["w"] / 2, e["y"] + e["h"] / 2
    if abs(e.get("r", 0)) > 0.01:
        layer = layer.rotate(-e["r"], resample=Image.BICUBIC, expand=True)
    comp(layer, cx - layer.size[0] / 2, cy - layer.size[1] / 2)


def radius(e, w, h):
    if "cr" not in e:
        return 0
    s, o = e["cr"]
    return min(s * min(w, h) + o, min(w, h) / 2)


def alpha_mul(img, a):
    arr = np.asarray(img).astype(float)
    arr[..., 3] *= a
    return Image.fromarray(arr.clip(0, 255).astype(np.uint8))


def slice9(src, w, h, rect, scale):
    """Roblox ScaleType.Slice: corners at their pixel size x SliceScale, edges / centre stretched"""
    sw, sh = src.size
    x0, y0, x1, y1 = rect
    xs = [0, x0, x1, sw]
    ys = [0, y0, y1, sh]
    left, right = x0 * scale, (sw - x1) * scale
    top, bottom = y0 * scale, (sh - y1) * scale
    dx = [0, left, w - right, w]
    dy = [0, top, h - bottom, h]
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for i in range(3):
        for j in range(3):
            sx0, sx1, sy0, sy1 = xs[i], xs[i + 1], ys[j], ys[j + 1]
            tx0, tx1, ty0, ty1 = dx[i], dx[i + 1], dy[j], dy[j + 1]
            if sx1 - sx0 < 1 or sy1 - sy0 < 1 or tx1 - tx0 < 0.5 or ty1 - ty0 < 0.5:
                continue
            piece = src.crop((sx0, sy0, sx1, sy1)).resize((max(1, round(tx1 - tx0)), max(1, round(ty1 - ty0))), Image.LANCZOS)
            out.paste(piece, (round(tx0), round(ty0)))
    return out


def draw(e):
    w, h = max(1, round(e["w"])), max(1, round(e["h"]))
    if e["bt"] < 1:
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius(e, w, h), fill=255)
        if e.get("ds"):
            ox, oy, blur, col, tr = e["ds"]
            pad = blur * 2 + 2
            sh = Image.new("L", (w + 2 * pad, h + 2 * pad), 0)
            sh.paste(mask, (pad, pad))
            sh = sh.filter(ImageFilter.GaussianBlur(max(0.1, blur / 2)))
            layer = Image.new("RGBA", sh.size, tuple(col) + (0,))
            layer.putalpha(sh.point(lambda v: int(v * (1 - tr))))
            comp(layer, e["x"] - pad + ox, e["y"] - pad + oy)
        fill = Image.new("RGBA", (w, h), tuple(e["bg"]) + (255,))
        if e.get("gr"):
            g = e["gr"]
            n = h if g["rot"] % 180 == 90 else w
            t = np.linspace(0, 1, max(n, 2))
            rgb = np.stack([np.interp(t, [c[0] for c in g["c"]], [c[1][k] for c in g["c"]]) for k in range(3)], -1)
            al = 1 - np.interp(t, [a[0] for a in g["t"]], [a[1] for a in g["t"]])
            arr = np.concatenate([rgb, al[:, None] * 255], -1)
            arr = np.repeat(arr[:, None, :], w, 1) if g["rot"] % 180 == 90 else np.repeat(arr[None, :, :], h, 0)
            fill = Image.fromarray(arr.astype(np.uint8))
        arr = np.asarray(fill).astype(float)
        arr[..., 3] *= (np.asarray(mask).astype(float) / 255) * (1 - e["bt"])
        place(Image.fromarray(arr.astype(np.uint8)), e)
    if e.get("st") and e["c"] in ("Frame", "ImageButton", "ImageLabel") and e["st"][3] == "Border" and e["st"][1] < 1:
        col, tr, th = e["st"][0], e["st"][1], e["st"][2]
        ring = Image.new("RGBA", (w + 4, h + 4), (0, 0, 0, 0))
        d = ImageDraw.Draw(ring)
        d.rounded_rectangle((2, 2, w + 1, h + 1), radius=radius(e, w, h), outline=tuple(col) + (int(255 * (1 - tr)),), width=max(1, round(th)))
        if e["st"][4]:  # a UIGradient on the stroke: Figma's fade in from the top
            fade = np.linspace(0, 1, h + 4)[:, None]
            arr = np.asarray(ring).astype(float)
            arr[..., 3] *= fade
            ring = Image.fromarray(arr.astype(np.uint8))
        comp(ring, e["x"] - 2, e["y"] - 2)
    if e.get("i") and e["i"] in file_of and e.get("it", 0) < 1:
        src = Image.open(file_of[e["i"]]).convert("RGBA")
        if e.get("slice"):
            s = e["slice"]
            pic = slice9(src, w, h, s[:4], s[4])
        else:
            pic = src.resize((w, h), Image.LANCZOS)
        arr = np.asarray(pic).astype(float)
        arr[..., :3] *= np.array(e["ic"]) / 255
        arr[..., 3] *= 1 - e["it"]
        place(Image.fromarray(arr.astype(np.uint8)), e)
    if e.get("t") and e.get("tt", 0) < 1:
        fam = "Montserrat" if "Montserrat" in e["f"] else "FredokaOne"
        path, lh, bold = FONTS[fam]
        ph = h
        if e.get("pad"):
            ph = h * (1 - e["pad"][0] - e["pad"][1])
        size = ph / lh
        font = ImageFont.truetype(path, max(4, round(size)))
        while font.getlength(e["t"]) > w and size > 4:
            size *= 0.97
            font = ImageFont.truetype(path, max(4, round(size)))
        pad = 8
        layer = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        anchor, tx = {"Left": ("lm", pad), "Right": ("rm", w + pad), "Center": ("mm", w / 2 + pad)}[e["ax"]]
        ta = int(255 * (1 - e["tt"]))
        stroke = 0
        if e.get("st") and e["st"][3] == "Contextual":
            stroke = max(1, round(e["st"][2]))
            sa = int(255 * (1 - e["st"][1]))
            d.text((tx, h / 2 + pad), e["t"], font=font, anchor=anchor, fill=tuple(e["st"][0]) + (sa,), stroke_width=stroke, stroke_fill=tuple(e["st"][0]) + (sa,))
        d.text((tx, h / 2 + pad), e["t"], font=font, anchor=anchor, fill=tuple(e["tc"]) + (ta,), stroke_width=bold, stroke_fill=tuple(e["tc"]) + (ta,))
        comp(layer, e["x"] - pad, e["y"] - pad)


def walk(path):
    for e in sorted(kids.get(path, []), key=lambda k: (k["z"], k["_n"])):
        if not e["v"]:
            continue
        draw(e)
        walk(e["p"])


walk("")
canvas.save(prefix + "_redraw.png")

# ---------------------------------------------------------------------------------------------------- compare
bg = Image.open(os.path.join(EXPORT, "check", "figma_background.png")).convert("RGBA").resize((W, H))
studio = Image.alpha_composite(bg, canvas)
figma = Image.open(os.path.join(EXPORT, "figma_group.png")).convert("RGBA")
figma = Image.alpha_composite(Image.new("RGBA", figma.size, (0, 0, 0, 255)), figma)
# the page-level overlays aren't in the frame render: lay their own renders over it where they match best
for name, (nx, ny) in (("figma_leaderboard.png", (1546, 77)), ("figma_topbar.png", (1647, 29))):
    ov = Image.open(os.path.join(EXPORT, "check", name)).convert("RGBA")
    best = None
    sa = np.asarray(studio.convert("RGB")).astype(float)
    for dx in range(-10, 3):
        for dy in range(-10, 3):
            test = figma.copy()
            test.alpha_composite(ov, (nx + dx, ny + dy))
            ta = np.asarray(test.convert("RGB")).astype(float)
            reg = (slice(ny - 12, ny + ov.size[1] + 2), slice(nx - 12, nx + ov.size[0] + 2))
            dd = np.abs(ta[reg] - sa[reg]).mean()
            if best is None or dd < best[0]:
                best = (dd, dx, dy)
    figma.alpha_composite(ov, (nx + best[1], ny + best[2]))
    print("overlay %s placed at render offset (%d, %d)" % (name, best[1], best[2]))
fa = np.asarray(figma.convert("RGB")).astype(float)
sa = np.asarray(studio.convert("RGB")).astype(float)
diff = np.abs(fa - sa).mean(-1)
mask = np.ones((H, W), bool)
mask[70:252, 650:1255] = False  # the Matching Bar (not in this import)
REG = {"Hotbar": (583, 898, 1339, 1080), "SpawnBtn": (830, 810, 1095, 935), "Party": (1090, 838, 1210, 905),
       "Currency": (15, 890, 295, 1045), "Status": (1255, 30, 1640, 68), "Players": (1535, 70, 1892, 335),
       "TopBar": (1640, 25, 1860, 98)}
for name, (x0, y0, x1, y1) in REG.items():
    m = mask[y0:y1, x0:x1]
    print("%-9s mean |diff| %.2f / 255, pixels > 40: %.2f %%" % (name, diff[y0:y1, x0:x1][m].mean(), 100 * (diff[y0:y1, x0:x1][m] > 40).mean()))
print("whole frame (Matching Bar masked) %.2f / 255" % diff[mask].mean())
heat = Image.fromarray(np.clip(diff * 4, 0, 255).astype(np.uint8)).convert("RGB")
out = Image.new("RGB", (W, H * 3 + 32), (255, 255, 255))
out.paste(figma.convert("RGB"), (0, 0))
out.paste(studio.convert("RGB"), (0, H + 16))
out.paste(heat, (0, 2 * H + 32))
out.save(prefix + "_compare.jpg", quality=86)
print("wrote", prefix + "_redraw.png", prefix + "_compare.jpg")
