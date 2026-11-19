"""Redraw the Studio preview from its dumped absolute boxes (studio_dump.json, the preview copy at Studio's viewport)
with the real uploaded art (final/*.png via uploads.json), because this Studio session fetched no images for its own
capture. Text: Montserrat Black from Studio's bundle stands in for the Extra Bold face Roblox downloads at runtime.
Writes check/studio_redraw.png (2x) and check/compare.jpg (Figma render on top, redraw below).
Run from the export folder: python3 check/redraw.py"""
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFont

K = 2  # draw at 2x
FONT = "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/Montserrat-Black.ttf"
dump = json.load(open("check/studio_dump.json"))
W, H = dump["size"]
asset_file = {v: "final/%s.png" % k for k, v in json.load(open("uploads.json")).items()}

bg = Image.open("raw/93247630.png").convert("RGBA")          # the Figma mock background (baseplate screenshot)
s = max(W * K / bg.size[0], H * K / bg.size[1])
bg = bg.resize((round(bg.size[0] * s), round(bg.size[1] * s)), Image.LANCZOS)
canvas = bg.crop(((bg.size[0] - W * K) // 2, (bg.size[1] - H * K) // 2, (bg.size[0] - W * K) // 2 + W * K, (bg.size[1] - H * K) // 2 + H * K))


def box(e):
    return round(e["x"] * K), round(e["y"] * K), max(1, round(e["w"] * K)), max(1, round(e["h"] * K))


def gradient_rgba(e, w, h):
    g = e["grad"]
    t = np.linspace(0, 1, h if g["rot"] % 180 == 90 else w)
    cs = g["colors"]
    rgb = np.stack([np.interp(t, [c[0] for c in cs], [c[1][i] for c in cs]) for i in range(3)], -1)
    a = 1 - np.interp(t, [a[0] for a in g["alphas"]], [a[1] for a in g["alphas"]])
    arr = np.concatenate([rgb, a[:, None] * 255], -1)
    if g["rot"] % 180 == 90:
        arr = np.repeat(arr[:, None, :], w, 1)
    else:
        arr = np.repeat(arr[None, :, :], h, 0)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def shape_mask(e, w, h):
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    if e.get("corner"):
        r = e["corner"][0] * min(w, h) + e["corner"][1] * K
        d.rounded_rectangle((0, 0, w - 1, h - 1), radius=r, fill=255)
    else:
        d.rectangle((0, 0, w - 1, h - 1), fill=255)
    return m


def paste(layer, x, y, mask_extra=None):
    global canvas
    full = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    full.paste(layer, (x, y))
    canvas = Image.alpha_composite(canvas, full)


for e in dump["items"]:
    x, y, w, h = box(e)
    # background (with gradient / corner)
    if e["bgT"] < 1 and e["c"] != "TextLabel":
        if e.get("grad"):
            layer = gradient_rgba(e, w, h)
        else:
            layer = Image.new("RGBA", (w, h), tuple(e["bg"]) + (255,))
        a = np.asarray(layer.getchannel("A"), dtype=float) * (1 - e["bgT"]) * (np.asarray(shape_mask(e, w, h), dtype=float) / 255)
        layer.putalpha(Image.fromarray(a.astype(np.uint8)))
        paste(layer, x, y)
        if e.get("stroke") and e["c"] != "TextLabel":
            t = round(e["stroke"][0] * K)
            ring = Image.new("RGBA", (w + 2 * t, h + 2 * t), (0, 0, 0, 0))
            ImageDraw.Draw(ring).ellipse((0, 0, w + 2 * t - 1, h + 2 * t - 1), outline=tuple(e["stroke"][1]) + (255,), width=t)
            paste(ring, x - t, y - t)
    if e.get("img") and e["img"] in asset_file:
        pic = Image.open(asset_file[e["img"]]).convert("RGBA").resize((w, h), Image.LANCZOS)
        arr = np.asarray(pic, dtype=float)
        arr[..., :3] *= np.array(e["tint"]) / 255
        arr[..., 3] *= 1 - e["imgT"]
        if e.get("corner"):
            arr[..., 3] *= np.asarray(shape_mask(e, w, h), dtype=float) / 255
        paste(Image.fromarray(arr.astype(np.uint8)), x, y)
    if e["c"] == "TextLabel" and e["text"]:
        stroke = round(e["stroke"][0] * K) if e.get("stroke") else 0
        size = h / 1.219
        font = ImageFont.truetype(FONT, max(4, round(size)))
        while font.getlength(e["text"]) > w and size > 4:     # TextScaled also fits the width
            size *= 0.97
            font = ImageFont.truetype(FONT, round(size))
        pad = stroke + 4
        layer = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
        ax = {"Left": ("l", pad), "Right": ("r", w + pad), "Center": ("m", w / 2 + pad)}[e["ax"]]
        anchor, tx = ax[0] + "m", ax[1]
        d = ImageDraw.Draw(layer)
        if stroke:
            d.text((tx, h / 2 + pad), e["text"], font=font, anchor=anchor, fill=tuple(e["stroke"][1]) + (255,), stroke_width=stroke, stroke_fill=tuple(e["stroke"][1]) + (255,))
        if e.get("grad"):
            mask = Image.new("L", layer.size, 0)
            ImageDraw.Draw(mask).text((tx, h / 2 + pad), e["text"], font=font, anchor=anchor, fill=255)
            g = gradient_rgba(e, w, h)
            gl = Image.new("RGBA", layer.size, (0, 0, 0, 0))
            gl.paste(g, (pad, pad))
            gl.putalpha(mask)
            layer = Image.alpha_composite(layer, gl)
        else:
            d.text((tx, h / 2 + pad), e["text"], font=font, anchor=anchor, fill=tuple(e["tc"]) + (255,))
        paste(layer, x - pad, y - pad)

canvas.save("check/studio_redraw.png")
fig = Image.open("figma_group.png").convert("RGB")
fig = fig.resize((W, round(fig.size[1] * W / fig.size[0])), Image.LANCZOS)
red = canvas.convert("RGB").resize((W, H), Image.LANCZOS)
out = Image.new("RGB", (W, fig.size[1] + H + 12), (255, 255, 255))
out.paste(fig, (0, 0))
out.paste(red, (0, fig.size[1] + 12))
out.save("check/compare.jpg", quality=90)
print("redraw", canvas.size, "compare", out.size)
