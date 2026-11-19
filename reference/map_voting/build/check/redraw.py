"""Redraw the Studio draft from its dumped layout (check/studio_dump.json: the draft laid out in a 1920 x 1080 box in Edit
mode, every visible GuiObject in draw order) with the real uploaded pictures (final/*.png via uploads.json), because this
Studio's Edit captures draw no GUI on 2026-10-21 (StarterGui.ShowDevelopmentGui is off and CoreGui doesn't show either).
Fonts: Studio's bundled FredokaOne-Regular.ttf; Nunito-Regular.ttf (+ a 0.6 px embolden) stands in for Nunito ExtraBold,
which Roblox downloads at runtime. Writes check/studio_redraw.png (2x) and compare.jpg (Figma above, redraw below).
Run from the export folder: python3 check/redraw.py"""
import json
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFont

K = 2
FONTS = {"FredokaOne": "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/FredokaOne-Regular.ttf",
         "Nunito": "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/Nunito-Regular.ttf"}
EXPORT = "/Users/liamsantos/Roblox Splatoon/reference/map_voting_figma_export/"
dump = json.load(open("studio_dump.json"))
W, H = dump["size"]
ids = json.load(open(EXPORT + "uploads.json"))
owner = json.load(open(EXPORT + "pieces.json"))["owner"]
file_of = {}
for key, fname in owner.items():
    if fname in ids:
        file_of[ids[fname]] = EXPORT + "final/%s.png" % fname
canvas = Image.new("RGBA", (W * K, H * K), (78, 118, 168, 255))
# a horizon like the Figma mock background, so dark panels and white text read the same way
d0 = ImageDraw.Draw(canvas)
d0.rectangle((0, int(H * K * 0.5), W * K, H * K), fill=(96, 100, 118, 255))


def paste(layer, x, y):
    global canvas
    full = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    full.paste(layer, (int(round(x)), int(round(y))))
    canvas = Image.alpha_composite(canvas, full)


def place(layer, e):
    """Paste a layer drawn for e's box, rotated about the box centre (Roblox Rotation is clockwise)."""
    cx, cy = (e["x"] + e["w"] / 2) * K, (e["y"] + e["h"] / 2) * K
    if e.get("r"):
        layer = layer.rotate(-e["r"], resample=Image.BICUBIC, expand=True)
    paste(layer, cx - layer.size[0] / 2, cy - layer.size[1] / 2)


def fade(layer, a):
    if a >= 0.999:
        return layer
    arr = np.asarray(layer).astype(float)
    arr[..., 3] *= a
    return Image.fromarray(arr.astype(np.uint8))


def radius(e, w, h):
    s, o = e["cr"]
    return s * min(w, h) + o * K


def grad_fill(e, w, h):
    g = e["gr"]
    vertical = g["rot"] % 180 == 90
    n = h if vertical else w
    t = np.linspace(0, 1, max(n, 2))
    rgb = np.stack([np.interp(t, [c[0] for c in g["c"]], [c[1][i] for c in g["c"]]) for i in range(3)], -1)
    alpha = 1 - np.interp(t, [a[0] for a in g["t"]], [a[1] for a in g["t"]])
    arr = np.concatenate([rgb, alpha[:, None] * 255], -1)
    arr = np.repeat(arr[:, None, :], w, 1) if vertical else np.repeat(arr[None, :, :], h, 0)
    return Image.fromarray(arr.astype(np.uint8))


for e in dump["items"]:
    a = e.get("a", 1.0)
    w, h = max(1, round(e["w"] * K)), max(1, round(e["h"] * K))
    if e.get("bg") is not None and e["c"] != "TextLabel":
        if e.get("sh"):  # UIShadow (hard, no blur here): the same shape offset under it
            ox, oy, blur, col, tr = e["sh"]
            ox, oy = ox or 0, oy or 4  # the dump read UDim offsets as nil: draw a small drop
            m = Image.new("L", (w, h), 0)
            ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius(e, w, h) if e.get("cr") else 0, fill=int(255 * (1 - tr)))
            s = Image.new("RGBA", (w, h), tuple(col) + (0,)); s.putalpha(m)
            paste(fade(s, a), e["x"] * K + ox * K, e["y"] * K + oy * K)
        layer = grad_fill(e, w, h) if e.get("gr") else Image.new("RGBA", (w, h), tuple(e["bg"]) + (255,))
        m = Image.new("L", (w, h), 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius(e, w, h) if e.get("cr") else 0, fill=255)
        arr = np.asarray(layer).astype(float)
        arr[..., 3] *= (np.asarray(m).astype(float) / 255) * (1 - e["bgT"])
        place(fade(Image.fromarray(arr.astype(np.uint8)), a), e)
    if e.get("img") and e["img"] in file_of:
        pic = Image.open(file_of[e["img"]]).convert("RGBA").resize((w, h), Image.LANCZOS)
        arr = np.asarray(pic).astype(float)
        arr[..., :3] *= np.array(e["tint"]) / 255
        arr[..., 3] *= 1 - e["imgT"]
        if e.get("cr"):
            m = Image.new("L", (w, h), 0)
            ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius(e, w, h), fill=255)
            arr[..., 3] *= np.asarray(m).astype(float) / 255
        place(fade(Image.fromarray(arr.astype(np.uint8)), a), e)
    if e.get("st") and e["st"][3] == "Border" and e["c"] != "TextLabel":  # outside ring
        t = max(1, round(e["st"][0] * K))
        ring = Image.new("RGBA", (w + 2 * t, h + 2 * t), (0, 0, 0, 0))
        rr = radius(e, w + 2 * t, h + 2 * t) if e.get("cr") else 0
        ImageDraw.Draw(ring).rounded_rectangle((0, 0, w + 2 * t - 1, h + 2 * t - 1), radius=rr, outline=tuple(e["st"][1]) + (int(255 * (1 - e["st"][2])),), width=t)
        paste(fade(ring, a), e["x"] * K - t, e["y"] * K - t)
    if e["c"] == "TextLabel" and e.get("t"):
        fpath = FONTS.get(e["font"], FONTS["FredokaOne"])
        size = h / 1.22
        font = ImageFont.truetype(fpath, max(4, round(size)))
        while font.getlength(e["t"]) > w and size > 4:  # TextScaled also fits the width
            size *= 0.97
            font = ImageFont.truetype(fpath, round(size))
        stroke = round(e["st"][0] * K) if e.get("st") else 0
        bold = 1 if e["font"] == "Nunito" else 0
        pad = stroke + 6
        layer = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
        dr = ImageDraw.Draw(layer)
        anchor, tx = {"Left": ("lm", pad), "Right": ("rm", w + pad), "Center": ("mm", w / 2 + pad)}[e["ax"]]
        ta = int(255 * (1 - e.get("tT", 0)))
        if stroke:
            sa = int(255 * (1 - e["st"][2]))
            dr.text((tx, h / 2 + pad), e["t"], font=font, anchor=anchor, fill=tuple(e["st"][1]) + (sa,), stroke_width=stroke, stroke_fill=tuple(e["st"][1]) + (sa,))
        dr.text((tx, h / 2 + pad), e["t"], font=font, anchor=anchor, fill=tuple(e["tc"]) + (ta,), stroke_width=bold, stroke_fill=tuple(e["tc"]) + (ta,))
        if e.get("it"):  # italic: shear
            layer = layer.transform(layer.size, Image.AFFINE, (1, 0.2, -0.1 * layer.size[1], 0, 1, 0), resample=Image.BICUBIC)
        e2 = dict(e, x=e["x"] - pad / K, y=e["y"] - pad / K, w=e["w"] + 2 * pad / K, h=e["h"] + 2 * pad / K)
        place(fade(layer, a), e2)

canvas.save("studio_redraw.png")
fig = Image.open(EXPORT + "figma_group.png").convert("RGB").resize((W, H), Image.LANCZOS)
red = canvas.convert("RGB").resize((W, H), Image.LANCZOS)
out = Image.new("RGB", (W, 2 * H + 16), (255, 255, 255))
out.paste(fig, (0, 0))
out.paste(red, (0, H + 16))
out.save("compare.jpg", quality=88)
out.crop((300, 340, 1620, 740)).save("compare_cards_figma.jpg", quality=90)
out.crop((300, 340 + H + 16, 1620, 740 + H + 16)).save("compare_cards_studio.jpg", quality=90)
print("redraw", canvas.size, "| compare.jpg", out.size, "| pictures drawn from", len(set(file_of.values())), "files")
