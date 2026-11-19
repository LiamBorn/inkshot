#!/usr/bin/env python3
"""FinalV5 piece C: rasterizes the Edit-mode ammo-bar preview from the GUI state Studio computed (every visible part's
AbsolutePosition / AbsoluteSize / Rotation / colour / transparency / UIGradient), for the visual check while Studio could
not draw (the Mac's screen was locked, so screen_capture timed out). The AmmoRing picture is the uploaded PNG; its
UIGradient crop uses the model measured in Studio (captures/gradient_test.jpg). NewCrossHair's ring and dot pictures
are drawn as their circles (2 px ring at 48 %, 8.4 px dot)."""
import json
import math
import sys

from PIL import Image, ImageDraw, ImageFont

SS = 4  # supersampling
OUT = 2  # output px per GUI px


def load(path):
    text = open(path, encoding="utf-8").read()
    start = text.index("{")
    return json.loads(text[start:])


def seq_value(keys, t):
    if t <= keys[0][0]:
        return keys[0][1]
    for (t0, v0), (t1, v1) in zip(keys, keys[1:]):
        if t <= t1:
            return v0 + (v1 - v0) * ((t - t0) / (t1 - t0) if t1 > t0 else 1)
    return keys[-1][1]


def gradient_alpha(w, h, grad):
    """Per-pixel transparency of a UIGradient on a w x h element (the measured model)."""
    r = math.radians(grad["rot"])
    c, s = math.cos(r), math.sin(r)
    m = max(abs(c), abs(s))
    mask = Image.new("L", (w, h))
    px = mask.load()
    keys = grad["keys"]
    for y in range(h):
        v = (y + 0.5) / h
        for x in range(w):
            u = (x + 0.5) / w
            t = 0.5 + ((u - 0.5) * c + (v - 0.5) * s) * m
            px[x, y] = int(round(255 * (1 - seq_value(keys, min(1, max(0, t))))))
    return mask


def paste_rotated(canvas, layer, cx, cy, rot):
    rotated = layer.rotate(-rot, resample=Image.BICUBIC, expand=True)
    canvas.alpha_composite(rotated, (int(round(cx - rotated.width / 2)), int(round(cy - rotated.height / 2))))


def main(state_path, ring_path, out_path, ref_path=None):
    data = load(state_path)
    ring_tex = Image.open(ring_path).convert("RGBA")
    W = max(p["x"] + p["w"] for p in data["panels"]) + 8
    H = max(p["y"] + p["h"] for p in data["panels"]) + 8
    canvas = Image.new("RGBA", (int(W * SS), int(H * SS)), (20, 22, 28, 255))
    for p in data["panels"]:
        x0, y0, pw, ph = (int(p[k] * SS) for k in ("x", "y", "w", "h"))
        sky = Image.new("RGBA", (pw, ph))
        d = ImageDraw.Draw(sky)
        for yy in range(ph):
            f = yy / ph
            if f < 0.42:
                a, b, k = (160, 208, 226), (170, 200, 214), f / 0.42
            else:
                a, b, k = (104, 118, 142), (88, 100, 128), (f - 0.43) / 0.57 if f > 0.43 else 0
            d.line([(0, yy), (pw, yy)], fill=tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3)) + (255,))
        layer = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
        for part in sorted(p["parts"], key=lambda q: q["z"]):
            w, h = max(1, int(round(part["w"] * SS))), max(1, int(round(part["h"] * SS)))
            cx = (part["x"] + part["w"] / 2) * SS - x0
            cy = (part["y"] + part["h"] / 2) * SS - y0
            item = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            if part["c"] == "ImageLabel":
                alpha = 1 - part["it"]
                tint = tuple(part["ic"])
                img = part.get("img", "")
                if img.endswith("89660530223561"):  # AmmoRing
                    tex = ring_tex.resize((w, h), Image.LANCZOS)
                    r, g, b, a = tex.split()
                    solid = Image.new("RGBA", (w, h), tint + (255,))
                    a = a.point(lambda v: int(v * alpha))
                    if "grad" in part:
                        gm = gradient_alpha(w, h, part["grad"])
                        a = Image.composite(a, Image.new("L", (w, h), 0), gm)
                    solid.putalpha(a)
                    item = solid
                elif img.endswith("71385350160873"):  # NewRing: the 58.4 px ring, 2 px, 48 %
                    dd = ImageDraw.Draw(item)
                    rr = 29.2 / 69 * w
                    lw = max(1, int(round(2 / 69 * w)))
                    dd.ellipse([w / 2 - rr, h / 2 - rr, w / 2 + rr, h / 2 + rr], outline=tint + (int(255 * 0.48 * alpha),), width=lw)
                elif img.endswith("101600187796117"):  # NewDot: 8.4 of 19
                    dd = ImageDraw.Draw(item)
                    rr = 4.2 / 19 * w
                    dd.ellipse([w / 2 - rr, h / 2 - rr, w / 2 + rr, h / 2 + rr], fill=tint + (int(255 * alpha),))
                else:
                    continue
            else:
                alpha = 1 - part["bt"]
                dd = ImageDraw.Draw(item)
                fill = tuple(part["bg"]) + (int(255 * alpha),)
                if part["round"]:
                    if alpha > 0:
                        dd.ellipse([0, 0, w - 1, h - 1], fill=fill)
                    st = part.get("stroke")
                    if st and st["t"] < 1:
                        th = st["th"] * SS
                        big = Image.new("RGBA", (int(w + 2 * th + 2), int(h + 2 * th + 2)), (0, 0, 0, 0))
                        db = ImageDraw.Draw(big)
                        db.ellipse([1, 1, big.width - 2, big.height - 2], outline=tuple(st["col"]) + (int(255 * (1 - st["t"])),), width=max(1, int(th)))
                        item = big
                else:
                    if alpha <= 0:
                        continue
                    dd.rectangle([0, 0, w, h], fill=fill)
            paste_rotated(layer, item, cx, cy, part["r"])
        sky.alpha_composite(layer)
        canvas.alpha_composite(sky, (x0, y0))
    canvas = canvas.convert("RGB").resize((int(W * OUT), int(H * OUT)), Image.LANCZOS)
    d = ImageDraw.Draw(canvas)
    try:
        font = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial Bold.ttf", 22)
    except OSError:
        font = ImageFont.load_default()
    for label in data["labels"]:
        d.text((label["x"] * OUT, label["y"] * OUT), label["text"], fill=(255, 222, 54), font=font)
    canvas.save(out_path, quality=92)
    print("wrote", out_path, canvas.size)


if __name__ == "__main__":
    main(*sys.argv[1:])
