"""Redraws a Top3 layout dump (dump_layout.lua -> captures/layout_<tag>.json) with the game's own pictures, for a visual
check while Studio isn't drawing (no screen_capture). t3-screen, 2026-10-21.

Approximations: FredokaOne at TextSize x 0.8376 (PIL em vs Roblox line height, measured: "137 Splatters" is 131.5 px at
TextSize 25 in Roblox), UIStroke on text as PIL's stroke, UIGradient colours vertical (Rotation 90) and transparency
bands across X at their Offset (Rotation 10 drawn as vertical), a rotated part rotates its whole subtree about its
centre. Usage: python3 render_layout.py <tag> [background.png] [--scale 0.5]
"""
import json
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REF = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
FONT = os.path.join(REF, "loadout_select", "preview", "fonts", "FredokaOne-Regular.ttf")
PIL_PER_TEXTSIZE = 131.5 / 157 * 25 / 25  # Roblox width / PIL width at 25, i.e. PIL size = TextSize * 0.8376

IDS = {}
for r, asset in json.load(open(os.path.join(REF, "top3_figma_export", "uploads.json"))).items():
    path = os.path.join(REF, "top3_figma_export", "final", f"{r}.png")
    if os.path.exists(path):
        IDS.setdefault(asset.replace("rbxassetid://", ""), path)
for name, asset in json.load(open(os.path.join(HERE, "art", "uploads.json"))).items():
    IDS[asset.replace("rbxassetid://", "")] = os.path.join(HERE, "art", name)
CACHE = {}


def image(asset):
    path = IDS.get(asset.replace("rbxassetid://", ""))
    if path is None:
        return None
    if path not in CACHE:
        CACHE[path] = Image.open(path).convert("RGBA")
    return CACHE[path]


def hexrgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def multiply(img, rgb):
    r, g, b, a = img.split()
    r = r.point(lambda v: v * rgb[0] // 255)
    g = g.point(lambda v: v * rgb[1] // 255)
    b = b.point(lambda v: v * rgb[2] // 255)
    return Image.merge("RGBA", (r, g, b, a))


def with_alpha(img, alpha):
    if alpha >= 0.999:
        return img
    r, g, b, a = img.split()
    return Image.merge("RGBA", (r, g, b, a.point(lambda v: int(v * max(0, alpha)))))


def colour_at(stops, u):
    for i in range(len(stops) - 1):
        t0, c0 = stops[i]
        t1, c1 = stops[i + 1]
        if u <= t1:
            k = 0 if t1 == t0 else (u - t0) / (t1 - t0)
            return tuple(int(c0[j] + (c1[j] - c0[j]) * k) for j in range(3))
    return stops[-1][1]


def vertical_fill(w, h, keys):
    stops = [(t, hexrgb(c)) for t, c in keys]
    out = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(out)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=colour_at(stops, y / max(1, h - 1)) + (255,))
    return out


def band_mask(w, h, grad):
    tk = grad["Transparency"]
    off = grad["Offset"][0]
    band = Image.new("L", (w, 1), 0)
    bp = band.load()
    for x in range(w):
        u = x / max(1, w - 1) - off
        t = tk[0][1] if u < tk[0][0] else tk[-1][1]
        for i in range(len(tk) - 1):
            if tk[i][0] <= u <= tk[i + 1][0]:
                k = (u - tk[i][0]) / max(1e-6, tk[i + 1][0] - tk[i][0])
                t = tk[i][1] + (tk[i + 1][1] - tk[i][1]) * k
        bp[x, 0] = int(255 * (1 - t))
    return band.resize((w, h))


def has_band(grad):
    return grad is not None and any(k[1] > 0.001 for k in grad["Transparency"])


def render(tag, background=None, scale=1.0):
    data = json.load(open(os.path.join(HERE, "captures", f"layout_{tag}.json")))
    vw, vh = data["Size"]
    canvas = Image.new("RGBA", (vw, vh), (88, 104, 128, 255))
    if background and os.path.exists(background):
        canvas.alpha_composite(Image.open(background).convert("RGBA").resize((vw, vh)))
    items = data["Items"]
    by_path = {it["Path"]: it for it in items}
    children = {}
    for it in items:
        parent = it["Path"].rsplit(".", 1)[0] if "." in it["Path"] else ""
        while parent and parent not in by_path:
            parent = parent.rsplit(".", 1)[0] if "." in parent else ""
        it["Parent"] = parent
        children.setdefault(parent, []).append(it)

    def own_rotation(it):
        parent = by_path.get(it["Parent"])
        return it["R"] - (parent["R"] if parent else 0)

    def draw_node(target, it):
        w, h = int(round(it["W"])), int(round(it["H"]))
        if w >= 1 and h >= 1:
            layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            grad = it.get("Grad")
            if it["BgT"] < 0.999:
                fill = Image.new("RGBA", (w, h), hexrgb(it["Bg"]) + (255,))
                layer.alpha_composite(with_alpha(fill, 1 - it["BgT"]))
            if it.get("Image"):
                src = image(it["Image"])
                if src is not None:
                    pic = src.resize((w, h), Image.LANCZOS)
                    col = hexrgb(it["ImgC"])
                    if col != (255, 255, 255):
                        pic = multiply(pic, col)
                    pic = with_alpha(pic, 1 - it["ImgT"])
                    if has_band(grad):
                        r, g, b, a = pic.split()
                        pic = Image.merge("RGBA", (r, g, b, ImageChops.multiply(a, band_mask(w, h, grad))))
                    layer.alpha_composite(pic)
            if it.get("Text") and it["TxtT"] < 0.999:
                size = max(4, int(round(it["TextSize"] * 0.8376)))
                font = ImageFont.truetype(FONT, size)
                pad = 12
                tw, th = w + 2 * pad, h + 2 * pad
                mask = Image.new("L", (tw, th), 0)
                stroke = it.get("Stroke")
                sw = max(1, int(round(stroke[0]))) if stroke else 0
                alpha = 1 - it["TxtT"]
                x = tw / 2 if it.get("XAlign") != "Left" else pad
                anchor = "mm" if it.get("XAlign") != "Left" else "lm"
                if sw:
                    smask = Image.new("L", (tw, th), 0)
                    ImageDraw.Draw(smask).text((x, th / 2), it["Text"], font=font, fill=255, anchor=anchor, stroke_width=sw, stroke_fill=255)
                    col = Image.new("RGBA", (tw, th), hexrgb(stroke[1]) + (255,))
                    col.putalpha(smask.point(lambda v: int(v * alpha * (1 - stroke[2]))))
                    big = Image.new("RGBA", (tw, th))
                    big.alpha_composite(col)
                else:
                    big = Image.new("RGBA", (tw, th))
                ImageDraw.Draw(mask).text((x, th / 2), it["Text"], font=font, fill=255, anchor=anchor)
                if grad is not None and not has_band(grad):
                    fill = vertical_fill(tw, th, grad["Color"]) if abs((grad["Rotation"] % 180) - 90) < 45 else Image.new("RGBA", (tw, th), hexrgb(grad["Color"][0][1]) + (255,))
                    # the gradient spans the label's box, not the padded layer
                    fill = Image.new("RGBA", (tw, th))
                    fill.alpha_composite(vertical_fill(w, h, grad["Color"]), (pad, pad))
                    edge = vertical_fill(w, 1, grad["Color"][:1] + grad["Color"][:1])
                    multiply_col = None
                    tint = hexrgb(it["TxtC"])
                    if tint != (255, 255, 255):
                        fill = multiply(fill, tint)
                    # rows outside the box take the end colours
                    top = Image.new("RGBA", (tw, pad), hexrgb(grad["Color"][0][1]) + (255,))
                    bottom = Image.new("RGBA", (tw, pad), hexrgb(grad["Color"][-1][1]) + (255,))
                    fill.alpha_composite(top, (0, 0))
                    fill.alpha_composite(bottom, (0, th - pad))
                    _ = edge, multiply_col
                else:
                    fill = Image.new("RGBA", (tw, th), hexrgb(it["TxtC"]) + (255,))
                tmask = mask.point(lambda v: int(v * alpha))
                if has_band(grad):
                    band = Image.new("L", (tw, th), 0)
                    band.paste(band_mask(w, h, grad), (pad, pad))
                    tmask = ImageChops.multiply(tmask, band)
                fill.putalpha(tmask)
                big.alpha_composite(fill)
                layer = layer.resize((w, h))
                full = Image.new("RGBA", (tw, th))
                full.alpha_composite(layer, (pad, pad))
                full.alpha_composite(big)
                target.alpha_composite(full, (int(round(it["X"])) - pad, int(round(it["Y"])) - pad))
            else:
                target.alpha_composite(layer, (int(round(it["X"])), int(round(it["Y"]))))
        for child in sorted(children.get(it["Path"], []), key=lambda c: (c["Z"][-1], c["Order"])):
            draw(target, child)

    def draw(target, it):
        r = own_rotation(it)
        if abs(r) > 0.01:
            sub = Image.new("RGBA", target.size)
            draw_node(sub, it)
            cx, cy = it["X"] + it["W"] / 2, it["Y"] + it["H"] / 2
            sub = sub.rotate(-r, resample=Image.BICUBIC, center=(cx, cy))
            target.alpha_composite(sub)
        else:
            draw_node(target, it)

    for top in sorted(children.get("", []), key=lambda c: (c["Z"][-1], c["Order"])):
        draw(canvas, top)
    if scale != 1.0:
        canvas = canvas.resize((int(vw * scale), int(vh * scale)), Image.LANCZOS)
    out = os.path.join(HERE, "captures", f"render_{tag}.png")
    canvas.convert("RGB").save(out)
    return out, data.get("Inspect", {})


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    scale = 1.0
    if "--scale" in sys.argv:
        scale = float(sys.argv[sys.argv.index("--scale") + 1])
        args = [a for a in args if a != str(sys.argv[sys.argv.index("--scale") + 1])]
    path, ins = render(args[0], args[1] if len(args) > 1 else None, scale)
    print(path)
