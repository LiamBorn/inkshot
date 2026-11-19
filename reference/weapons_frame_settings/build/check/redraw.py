"""Redraw a layout dump of the Weapons Frame & Settings parts (preview_dump.lua: the real Cards + Trythis bound to an
off-screen 1920 x 1080 copy in Edit) with the uploaded PNGs and Studio's bundled FredokaOne, because Studio draws nothing
while the Mac is locked (2026-11-07). Pictures: tinted (ImageColor3 multiplies), ImageTransparency, ImageRect crops.
Texts: TextScaled at the label's TextBounds height, an outline (UIStroke Contextual), a horizontal UIGradient colour.
Pills: rounded fills with an inner border. 3D guns (ViewportFrames) are not drawn.
usage: python3 check/redraw.py check/<dump>.json out.png [crop x0 y0 x1 y1]   (run from the build folder)"""
import json, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

K = 2
FONT = "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/FredokaOne-Regular.ttf"
EXPORT = "../../weapons_frame_settings_figma_export/"
ids = {}
for key, asset in json.load(open(EXPORT + "uploads.json")).items():
    ids[asset.split("//")[1]] = EXPORT + "final/%s.png" % key
for key, meta in json.load(open(EXPORT + "kit_final/kit.json")).items():
    if "asset" in meta and key != "K7":
        ids[meta["asset"].split("//")[1]] = EXPORT + "kit_final/%s.png" % key
dump = json.load(open(sys.argv[1]))
W, H = dump["size"]
canvas = Image.new("RGBA", (W * K, H * K), (88, 112, 150, 255))
ImageDraw.Draw(canvas).rectangle((0, int(H * K * 0.5), W * K, H * K), fill=(94, 101, 122, 255))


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


for e in dump["items"]:
    w, h = max(1, round(e["w"] * K)), max(1, round(e["h"] * K))
    if e.get("bg") is not None:
        rad = e["cr"][0] * min(w, h) + e["cr"][1] * K if e.get("cr") else 0
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        fill = tuple(e["bg"]) + (int(255 * (1 - e["bgT"])),)
        if e.get("st"):
            t = max(1, round(e["st"][0] * K))
            d.rounded_rectangle((0, 0, w - 1, h - 1), radius=rad, fill=tuple(e["st"][1]) + (int(255 * (1 - e["st"][2])),))
            d.rounded_rectangle((t, t, w - 1 - t, h - 1 - t), radius=max(0, rad - t), fill=fill)
        else:
            d.rounded_rectangle((0, 0, w - 1, h - 1), radius=rad, fill=fill)
        place(layer, e)
    if e.get("img"):
        f = ids.get(e["img"])
        if f is None:
            print("no local file for", e["n"], e["img"])
            continue
        pic = Image.open(f).convert("RGBA")
        if e.get("rect"):
            x0, y0, rw, rh = e["rect"]
            pic = pic.crop((x0, y0, x0 + rw, y0 + rh))
        arr = np.asarray(pic.resize((w, h), Image.LANCZOS)).astype(float)
        arr[..., :3] *= np.array(e["tint"]) / 255
        arr[..., 3] *= 1 - e.get("imgT", 0)
        place(Image.fromarray(arr.clip(0, 255).astype(np.uint8)), e)
    if e.get("t"):
        # the size Studio drew: its TextBounds width (tw) when the dump has it, else its line height
        size = e["ts"] * K * 0.88
        font = ImageFont.truetype(FONT, max(4, round(size)))
        if e.get("tw"):
            for _ in range(6):
                got = font.getlength(e["t"])
                if got <= 0:
                    break
                size *= e["tw"] * K / got
                font = ImageFont.truetype(FONT, max(4, round(size)))
        stroke = round(e["st"][0] * K) if e.get("st") else 0
        pad = stroke + 6
        layer = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
        dr = ImageDraw.Draw(layer)
        anchor, tx = {"L": ("lm", pad), "R": ("rm", w + pad), "C": ("mm", w / 2 + pad)}[e["ax"]]
        ta = int(255 * (1 - e.get("tT", 0)))
        if stroke:
            sa = int(255 * (1 - e["st"][2]))
            dr.text((tx, h / 2 + pad), e["t"], font=font, anchor=anchor, fill=tuple(e["st"][1]) + (sa,), stroke_width=stroke, stroke_fill=tuple(e["st"][1]) + (sa,))
        body = Image.new("RGBA", layer.size, (0, 0, 0, 0))
        ImageDraw.Draw(body).text((tx, h / 2 + pad), e["t"], font=font, anchor=anchor, fill=tuple(e["tc"]) + (ta,))
        if e.get("gr"):  # the UIGradient's colours across the words' box (Roblox spans the label's box)
            arr = np.asarray(body).astype(float)
            xs = np.linspace(0, 1, layer.size[0])
            for i in range(3):
                ch = np.interp(xs, [k[0] for k in e["gr"]["c"]], [k[1][i] for k in e["gr"]["c"]])
                arr[..., i] *= ch[None, :] / 255
            body = Image.fromarray(arr.astype(np.uint8))
        layer = Image.alpha_composite(layer, body)
        e2 = dict(e, x=e["x"] - pad / K, y=e["y"] - pad / K, w=e["w"] + 2 * pad / K, h=e["h"] + 2 * pad / K)
        place(layer, e2)
out = canvas
if len(sys.argv) > 3:
    x0, y0, x1, y1 = [int(v) * K for v in sys.argv[3:7]]
    out = canvas.crop((x0, y0, x1, y1))
out.convert("RGB").save(sys.argv[2])
print("wrote", sys.argv[2], out.size)
