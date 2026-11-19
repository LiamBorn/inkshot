"""Redraw a Studio layout dump (dump_layout.lua -> check/dump_<tag>.json) with the uploaded pictures and compare it with
Figma's render of the board (check/figma_board.png, made by redraw_template.py). For when Studio can't screen_capture
(in the background it doesn't draw). Handles Stretch / Crop / Fit / Slice pictures, ImageColor3, transparency, rotation,
ClipsDescendants, UIGradient colour + transparency (the ring's cut), UICorner, Inner / Outer UIStroke, one-line text.
usage: python3 render_dump.py <tag>  -> check/render_<tag>.png, check/compare_<tag>.jpg
"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(HERE)
FONT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "loadout_select", "preview", "fonts", "FredokaOne-Regular.ttf"))
IDS = {v.replace("rbxassetid://", ""): os.path.join("final", k + ".png") for k, v in json.load(open("uploads.json")).items()}
IDS["104354803303416"] = os.path.join("raw", "c0c1118a.png")
CACHE = {}


def image(asset):
    p = IDS.get(str(asset).replace("rbxassetid://", ""))
    if not p:
        return None
    if p not in CACHE:
        CACHE[p] = Image.open(p).convert("RGBA")
    return CACHE[p]


def hexrgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def tint(img, rgb, transparency):
    a = np.asarray(img).astype(np.float32)
    a[..., :3] *= np.array(rgb, np.float32) / 255.0
    a[..., 3] *= (1 - transparency)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def nine(img, w, h, sl):
    x0, y0, x1, y1, scale = sl
    W, H = img.size
    L, R, T, B = x0 * scale, (W - x1) * scale, y0 * scale, (H - y1) * scale
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for sx0, sx1, dx0, dx1 in ((0, x0, 0, L), (x0, x1, L, w - R), (x1, W, w - R, w)):
        for sy0, sy1, dy0, dy1 in ((0, y0, 0, T), (y0, y1, T, h - B), (y1, H, h - B, h)):
            dw, dh = int(round(dx1)) - int(round(dx0)), int(round(dy1)) - int(round(dy0))
            if dw > 0 and dh > 0 and sx1 > sx0 and sy1 > sy0:
                out.alpha_composite(img.crop((int(sx0), int(sy0), int(sx1), int(sy1))).resize((dw, dh), Image.LANCZOS), (int(round(dx0)), int(round(dy0))))
    return out


def cover(img, w, h):
    k = max(w / img.width, h / img.height)
    big = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS)
    x, y = (big.width - w) // 2, (big.height - h) // 2
    return big.crop((x, y, x + w, y + h))


def grad_layer(w, h, g):
    """UIGradient: colour multiplied in, transparency applied, along the axis turned `Rotation` deg clockwise."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    r = math.radians(g["Rotation"])
    t = ((xx + 0.5) / w - 0.5) * math.cos(r) + ((yy + 0.5) / h - 0.5) * math.sin(r) + 0.5
    t = np.clip(t, 0, 1)
    ck = [(k[0], np.array(hexrgb(k[1]), np.float32)) for k in g["Color"]]
    col = np.zeros((h, w, 3), np.float32)
    for i in range(len(ck) - 1):
        (t0, c0), (t1, c1) = ck[i], ck[i + 1]
        m = (t >= t0) & (t <= t1)
        k = ((t[m] - t0) / max(1e-6, t1 - t0))[:, None]
        col[m] = c0 + (c1 - c0) * k
    tk = g["Transparency"]
    tr = np.interp(t, [k[0] for k in tk], [k[1] for k in tk])
    return col, tr


def fit_font(text, w, h):
    size = max(4, int(round(h / 1.155)))
    while size > 4 and ImageFont.truetype(FONT, size).getlength(text) > w:
        size -= 1
    return ImageFont.truetype(FONT, size)


def render(tag):
    data = json.load(open("check/dump_%s.json" % tag))
    vw, vh = data["Viewport"]
    canvas = Image.new("RGBA", (vw, vh), (0, 0, 0, 255))
    items = data["Items"]
    for i, it in enumerate(items):  # compact dumps leave defaults out (Studio trims them before the read-back)
        it.setdefault("Order", i + 1)
        for k, v in (("R", 0), ("Clip", False), ("BgT", 1), ("Bg", "000000"), ("ImgT", 0), ("ImgC", "ffffff"), ("TxtT", 0), ("ScaleType", "Stretch")):
            it.setdefault(k, v)
    by = {it["Path"]: it for it in items}
    kids = {}
    for it in items:
        parent = it["Path"].rsplit(".", 1)[0] if "." in it["Path"] else ""
        while parent and parent not in by:
            parent = parent.rsplit(".", 1)[0] if "." in parent else ""
        kids.setdefault(parent, []).append(it)
    missing = []

    def draw(it, target, origin):
        w, h = int(round(it["W"])), int(round(it["H"]))
        x, y = it["X"], it["Y"]
        if w >= 1 and h >= 1:
            layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            corner = it.get("Corner")
            rad = (corner[0] * min(w, h) + corner[1]) if corner else 0
            g = it.get("Grad")
            if it["BgT"] < 0.999:
                fill = np.zeros((h, w, 4), np.float32)
                fill[..., :3] = np.array(hexrgb(it["Bg"]), np.float32)
                fill[..., 3] = 255 * (1 - it["BgT"])
                if g:
                    col, tr = grad_layer(w, h, g)
                    fill[..., :3] *= col / 255
                    fill[..., 3] *= (1 - tr)
                mask = Image.new("L", (w, h), 0)
                ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, h - 1], radius=max(0, min(rad, min(w, h) / 2)), fill=255)
                fill[..., 3] *= np.asarray(mask).astype(np.float32) / 255
                layer.alpha_composite(Image.fromarray(fill.astype(np.uint8)))
            if it.get("Image"):
                src = image(it["Image"])
                if src is None:
                    missing.append(it["Path"])
                else:
                    st = it.get("ScaleType", "Stretch")
                    if st == "Slice" and it.get("Slice"):
                        pic = nine(src, w, h, it["Slice"])
                    elif st == "Crop":
                        pic = cover(src, w, h)
                    elif st == "Fit":
                        k = min(w / src.width, h / src.height)
                        s2 = src.resize((max(1, round(src.width * k)), max(1, round(src.height * k))), Image.LANCZOS)
                        pic = Image.new("RGBA", (w, h), (0, 0, 0, 0))
                        pic.alpha_composite(s2, ((w - s2.width) // 2, (h - s2.height) // 2))
                    else:
                        pic = src.resize((w, h), Image.LANCZOS)
                    pic = tint(pic, hexrgb(it["ImgC"]), it["ImgT"])
                    if g or corner:
                        a = np.asarray(pic).astype(np.float32)
                        if g:
                            col, tr = grad_layer(w, h, g)
                            a[..., :3] *= col / 255
                            a[..., 3] *= (1 - tr)
                        if corner:
                            m = Image.new("L", (w, h), 0)
                            ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], radius=max(0, min(rad, min(w, h) / 2)), fill=255)
                            a[..., 3] *= np.asarray(m).astype(np.float32) / 255
                        pic = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
                    layer.alpha_composite(pic)
            s = it.get("Stroke")
            if s and it["Class"] != "TextLabel" and s[3] == "Border":
                th = max(1, int(round(s[0])))
                col = hexrgb(s[1]) + (int(255 * (1 - s[2])),)
                ImageDraw.Draw(layer).rounded_rectangle([th / 2, th / 2, w - 1 - th / 2, h - 1 - th / 2], radius=max(0, min(rad, min(w, h) / 2)), outline=col, width=th)
            if it.get("Text") and it["TxtT"] < 0.999:
                font = fit_font(it["Text"], w, h)
                d = ImageDraw.Draw(layer)
                col = hexrgb(it["TxtC"]) + (int(255 * (1 - it["TxtT"])),)
                a = it.get("XAlign", "Center")
                if a == "Left":
                    d.text((0, h / 2), it["Text"], font=font, anchor="lm", fill=col)
                elif a == "Right":
                    d.text((w, h / 2), it["Text"], font=font, anchor="rm", fill=col)
                else:
                    d.text((w / 2, h / 2), it["Text"], font=font, anchor="mm", fill=col)
            cx, cy = x + it["W"] / 2 - origin[0], y + it["H"] / 2 - origin[1]
            if abs(it["R"]) > 0.01:
                layer = layer.rotate(-it["R"], resample=Image.BICUBIC, expand=True)
            target.alpha_composite(layer, (int(round(cx - layer.width / 2)), int(round(cy - layer.height / 2))))
        ch = sorted(kids.get(it["Path"], []), key=lambda c: (c["Z"][-1], c["Order"]))
        if it.get("Clip") and w >= 1 and h >= 1:
            sub = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            for c in ch:
                draw(c, sub, (x, y))
            target.alpha_composite(sub, (int(round(x - origin[0])), int(round(y - origin[1]))))
        else:
            for c in ch:
                draw(c, target, origin)

    for top in sorted(kids.get("", []), key=lambda c: (c["Z"][-1], c["Order"])):
        draw(top, canvas, (0, 0))
    canvas.convert("RGB").save("check/render_%s.png" % tag)
    return canvas.convert("RGB"), missing


if __name__ == "__main__":
    tag = sys.argv[1]
    studio, missing = render(tag)
    fig = Image.open("check/figma_board.png").convert("RGB")
    pair = Image.new("RGB", (1920, 2170), (255, 255, 255))
    pair.paste(fig, (0, 0))
    pair.paste(studio, (0, 1090))
    pair.resize((960, 1085)).save("check/compare_%s.jpg" % tag, quality=88)
    a, b = np.asarray(fig).astype(np.float32), np.asarray(studio).astype(np.float32)
    d = np.abs(a - b).max(-1)
    print("pictures not found locally:", missing or "none")
    for name, (x0, y0, x1, y1) in {"whole": (0, 0, 1920, 1080), "left column": (0, 100, 440, 1060), "sub tabs": (900, 50, 1560, 200),
                                   "cards": (676, 240, 1830, 1030), "currency": (1360, 10, 1830, 85)}.items():
        r = d[y0:y1, x0:x1]
        print("%-12s mean %.2f  px>32 %.2f%%  px>64 %.2f%%" % (name, r.mean(), (r > 32).mean() * 100, (r > 64).mean() * 100))
