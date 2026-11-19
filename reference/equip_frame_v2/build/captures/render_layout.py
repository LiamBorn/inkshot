#!/usr/bin/env python3
"""Offline renderer for Studio layout dumps (helper C, 2026-10-14).

Usage: python3 render_layout.py layout_Respawn.json [out.png]

Draws a 1920x1080 PNG from a dump made by dump.lua (StarterGui.EquipV2Preview, Edit mode):
  * draw order = Roblox Sibling ZIndexBehavior: an object, then its children sorted by (ZIndex, child order);
  * Frames: background (BackgroundTransparency) clipped by UICorner, UIGradient multiplied in;
  * images: Stretch / Fit / Crop, ImageColor3 multiply, ImageTransparency, UICorner clip, UIGradient;
  * UIStroke Border = ring drawn OUTSIDE the box (Roblox default Outer), radius grown by the thickness;
  * UIStroke Contextual on text = glyph outline; TextScaled text sized so its width matches Studio's TextBounds;
  * Rotation honoured per object (around its own centre).
Everything is supersampled x4 per object for anti-aliased corners and strokes.
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REF = os.path.abspath(os.path.join(HERE, "..", "..", ".."))  # .../reference
FINAL = os.path.join(REF, "equip_v2_figma_export", "final")
UPLOADS = os.path.join(REF, "equip_v2_figma_export", "uploads.json")
ASSETS = os.path.join(REF, "equip_v2_figma_export", "assets.json")
FONT = os.path.join(REF, "equip_frame_v2", "preview", "fonts", "FredokaOne-Regular.ttf")

W, H = 1920, 1080
SS = 4  # supersampling per object
BACKDROP = (29, 35, 48)

_missing = set()
_img_cache = {}
_font_cache = {}


def asset_map():
    m = {}
    for path in (UPLOADS, ASSETS):
        if not os.path.exists(path):
            continue
        for r, aid in json.load(open(path)).items():
            aid = aid.replace("rbxassetid://", "")
            f = os.path.join(FINAL, r + ".png")
            if os.path.exists(f) and aid not in m:
                m[aid] = f
    return m


AMAP = asset_map()


def load_image(img):
    aid = img.replace("rbxassetid://", "").strip()
    if aid in _img_cache:
        return _img_cache[aid]
    f = AMAP.get(aid)
    im = Image.open(f).convert("RGBA") if f else None
    if im is None:
        _missing.add(img)
    _img_cache[aid] = im
    return im


def font(size):
    size = max(1, int(round(size)))
    if size not in _font_cache:
        _font_cache[size] = ImageFont.truetype(FONT, size)
    return _font_cache[size]


def mods(o, kind):
    return [m for m in o.get("m", []) if m["k"] == kind]


def corner_px(o, w, h):
    c = mods(o, "corner")
    if not c:
        return 0.0
    s, off = c[0]["cr"]
    # Roblox: CornerRadius scale is relative to the shorter side, clamped to half of it.
    r = s * min(w, h) + off
    return max(0.0, min(r, min(w, h) / 2))


def rrect_mask(w, h, r, ss=SS):
    """Anti-aliased rounded-rect alpha mask of size (w, h) in final pixels (rounded up)."""
    W2, H2 = max(1, int(math.ceil(w * ss))), max(1, int(math.ceil(h * ss)))
    m = Image.new("L", (W2, H2), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, w * ss - 1, h * ss - 1], radius=max(0, r * ss), fill=255)
    return m


def lerp_keys(keys, t, is_color):
    t = min(1.0, max(0.0, t))
    for k in range(len(keys) - 1):
        t0, v0 = keys[k]
        t1, v1 = keys[k + 1]
        if t0 <= t <= t1:
            f = 0 if t1 == t0 else (t - t0) / (t1 - t0)
            if is_color:
                return tuple(v0[j] + (v1[j] - v0[j]) * f for j in range(3))
            return v0 + (v1 - v0) * f
    return keys[-1][1] if t > keys[-1][0] else keys[0][1]


def gradient_layers(o, w, h):
    """Return (rgb multiply image, alpha multiply image) of size (w, h) for the object's UIGradient, or None."""
    g = mods(o, "grad")
    if not g:
        return None
    g = g[0]
    rot = math.radians(g.get("rot", 0))
    ox, oy = g.get("off", [0, 0])
    cx, cy = math.cos(rot), math.sin(rot)
    L = abs(w * cx) + abs(h * cy) or 1.0
    # 1-D ramp sampled once, then mapped
    n = 256
    ramp_c = [lerp_keys(g["col"], i / (n - 1), True) for i in range(n)]
    ramp_a = [1 - lerp_keys(g["tr"], i / (n - 1), False) for i in range(n)]
    col = Image.new("RGB", (w, h))
    alp = Image.new("L", (w, h))
    pc, pa = col.load(), alp.load()
    for y in range(h):
        for x in range(w):
            dx = (x + 0.5) / w - 0.5 - ox
            dy = (y + 0.5) / h - 0.5 - oy
            t = 0.5 + (dx * w * cx + dy * h * cy) / L
            i = int(min(n - 1, max(0, round(t * (n - 1)))))
            c = ramp_c[i]
            pc[x, y] = (int(c[0]), int(c[1]), int(c[2]))
            pa[x, y] = int(255 * ramp_a[i])
    return col, alp


def apply_gradient(layer, o):
    w, h = layer.size
    gl = gradient_layers(o, w, h)
    if gl is None:
        return layer
    col, alp = gl
    r, g, b, a = layer.split()
    rgb = Image.merge("RGB", (r, g, b))
    from PIL import ImageChops

    rgb = ImageChops.multiply(rgb, col)
    a = ImageChops.multiply(a, alp)
    return Image.merge("RGBA", (*rgb.split(), a))


def tint(im, color, transparency):
    from PIL import ImageChops

    r, g, b, a = im.split()
    rgb = Image.merge("RGB", (r, g, b))
    if tuple(color) != (255, 255, 255):
        rgb = ImageChops.multiply(rgb, Image.new("RGB", im.size, tuple(color)))
    if transparency > 0:
        a = a.point(lambda v: int(v * (1 - transparency)))
    return Image.merge("RGBA", (*rgb.split(), a))


def draw_text(layer, o, w, h, pad=0):
    """Draw o's text into layer (whose origin is the object's top-left minus pad)."""
    text = o.get("text", "")
    if not text:
        return
    tbw, tbh = o.get("tb", [0, 0])
    if o.get("tsc"):
        size = tbh if tbh > 0 else h
    else:
        size = o.get("ts", 14)
    size = max(4, size)
    # Fit the measured width (Studio's TextBounds) so glyph spacing matches the game.
    f = font(size * SS)
    bw = f.getlength(text)
    if tbw > 0 and bw > 0:
        k = (tbw * SS) / bw
        if 0.6 < k < 1.6:
            f = font(size * SS * k)
            bw = f.getlength(text)
    asc, desc = f.getmetrics()
    line_h = tbh * SS if tbh > 0 else (asc + desc)
    # horizontal
    tx = o.get("tx", "Center")
    if tx == "Left":
        x0 = pad * SS
    elif tx == "Right":
        x0 = pad * SS + w * SS - bw
    else:
        x0 = pad * SS + (w * SS - bw) / 2
    ty = o.get("ty", "Center")
    if ty == "Top":
        top = pad * SS
    elif ty == "Bottom":
        top = pad * SS + h * SS - line_h
    else:
        top = pad * SS + (h * SS - line_h) / 2
    baseline = top + line_h * asc / (asc + desc)
    d = ImageDraw.Draw(layer)
    tc = tuple(o.get("tc", [255, 255, 255]))
    ta = int(255 * (1 - o.get("tt", 0)))
    stroke = [m for m in mods(o, "stroke") if m.get("mode") == "Contextual"]
    if stroke:
        s = stroke[0]
        sw = max(1, int(round(s["th"] * SS)))
        sa = int(255 * (1 - s["t"]) * (1 - o.get("tt", 0)))
        d.text((x0, baseline), text, font=f, anchor="ls", fill=tuple(s["col"]) + (sa,), stroke_width=sw,
               stroke_fill=tuple(s["col"]) + (sa,))
    if o.get("tst") is not None and o["tst"] < 1:
        sa = int(255 * (1 - o["tst"]))
        d.text((x0, baseline), text, font=f, anchor="ls", fill=tuple(o["tsc3"]) + (sa,), stroke_width=SS,
               stroke_fill=tuple(o["tsc3"]) + (sa,))
    d.text((x0, baseline), text, font=f, anchor="ls", fill=tc + (ta,))


def render_object(o):
    """Render one object (without children) to an RGBA layer. Returns (layer, x, y) in final pixels."""
    x, y = o["pos"]
    w, h = o["size"]
    if w <= 0 or h <= 0:
        return None
    strokes = [m for m in mods(o, "stroke") if m.get("mode") != "Contextual" or o["c"] not in
               ("TextLabel", "TextButton", "TextBox")]
    pad = 0
    for s in strokes:
        pad = max(pad, s["th"])
    if o["c"] in ("TextLabel", "TextButton", "TextBox"):
        for s in mods(o, "stroke"):
            pad = max(pad, s["th"] + 2)
        pad = max(pad, h)  # glyphs may overflow the box a little
    pad = int(math.ceil(pad)) + 1
    LW, LH = int(math.ceil((w + 2 * pad) * SS)), int(math.ceil((h + 2 * pad) * SS))
    layer = Image.new("RGBA", (LW, LH), (0, 0, 0, 0))
    r = corner_px(o, w, h)
    bw, bh = int(round(w * SS)), int(round(h * SS))
    box = (pad * SS, pad * SS)

    # 1. background
    if o.get("bgt", 1) < 1:
        fill = Image.new("RGBA", (bw, bh), tuple(o["bg"]) + (int(255 * (1 - o["bgt"])),))
        fill = apply_gradient_ss(fill, o)
        mask = rrect_mask(w, h, r).resize((bw, bh))
        a = fill.split()[3]
        from PIL import ImageChops

        fill.putalpha(ImageChops.multiply(a, mask))
        layer.alpha_composite(fill, box)

    # 2. image
    if o.get("img"):
        src = load_image(o["img"])
        if src is None:
            ph = Image.new("RGBA", (bw, bh), (255, 0, 255, 160))
            d = ImageDraw.Draw(ph)
            d.rectangle([0, 0, bw - 1, bh - 1], outline=(255, 255, 255, 255), width=SS)
            d.text((4 * SS, 4 * SS), o["img"].replace("rbxassetid://", ""), font=font(10 * SS), fill=(255, 255, 255, 255))
            layer.alpha_composite(ph, box)
        else:
            if "rect" in o:
                rx, ry, rw, rh = o["rect"]
                src = src.crop((int(rx), int(ry), int(rx + rw), int(ry + rh)))
            st = o.get("st", "Stretch")
            img_layer = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
            if st == "Fit":
                k = min(bw / src.width, bh / src.height)
                nw, nh = max(1, int(round(src.width * k))), max(1, int(round(src.height * k)))
                im = src.resize((nw, nh), Image.LANCZOS)
                img_layer.alpha_composite(im, ((bw - nw) // 2, (bh - nh) // 2))
            elif st == "Crop":
                k = max(bw / src.width, bh / src.height)
                nw, nh = max(1, int(round(src.width * k))), max(1, int(round(src.height * k)))
                im = src.resize((nw, nh), Image.LANCZOS)
                img_layer = im.crop(((nw - bw) // 2, (nh - bh) // 2, (nw - bw) // 2 + bw, (nh - bh) // 2 + bh))
            else:  # Stretch (Slice / Tile approximated as Stretch)
                img_layer = src.resize((bw, bh), Image.LANCZOS)
            img_layer = tint(img_layer, o.get("ic", [255, 255, 255]), o.get("it", 0))
            img_layer = apply_gradient_ss(img_layer, o)
            if r > 0:
                from PIL import ImageChops

                mask = rrect_mask(w, h, r).resize((bw, bh))
                img_layer.putalpha(ImageChops.multiply(img_layer.split()[3], mask))
            layer.alpha_composite(img_layer, box)

    # 3. border strokes: BorderStrokePosition Outer (default) / Center / Inner
    for s in strokes:
        th = s["th"]
        a = int(255 * (1 - s["t"]))
        if a <= 0 or th <= 0:
            continue
        spos = s.get("spos", "Outer")
        out_d = th if spos == "Outer" else (th / 2 if spos == "Center" else 0)
        in_d = th - out_d  # how far the stroke reaches inside the box
        ow, oh = w + 2 * out_d, h + 2 * out_d
        outer = rrect_mask(ow, oh, r + out_d if r > 0 else 0)
        iw, ih = max(0, w - 2 * in_d), max(0, h - 2 * in_d)
        inner = rrect_mask(iw, ih, max(0, r - in_d)) if iw > 0 and ih > 0 else None
        ring = Image.new("L", outer.size, 0)
        ring.paste(outer, (0, 0))
        from PIL import ImageChops

        if inner is not None:
            hole = Image.new("L", outer.size, 0)
            hole.paste(inner, (int(round(th * SS)), int(round(th * SS))))
            ring = ImageChops.subtract(ring, hole)
        ring = ring.point(lambda v: v * a // 255)
        col = Image.new("RGBA", ring.size, tuple(s["col"]) + (255,))
        col.putalpha(ring)
        layer.alpha_composite(col, (int(round((pad - out_d) * SS)), int(round((pad - out_d) * SS))))

    # 4. text
    if o["c"] in ("TextLabel", "TextButton", "TextBox"):
        draw_text(layer, o, w, h, pad)

    # rotation (Roblox: clockwise, around the centre)
    rot = o.get("rot", 0) or 0
    if rot % 360 != 0:
        layer = layer.rotate(-rot, resample=Image.BICUBIC, expand=True)
    fw, fh = max(1, int(round(layer.width / SS))), max(1, int(round(layer.height / SS)))
    layer = layer.resize((fw, fh), Image.LANCZOS)
    cxp, cyp = x + w / 2, y + h / 2
    return layer, int(round(cxp - fw / 2)), int(round(cyp - fh / 2))


def apply_gradient_ss(layer, o):
    if not mods(o, "grad"):
        return layer
    # compute the gradient at low res and upscale (cheap)
    w, h = layer.size
    small = (max(1, w // SS), max(1, h // SS))
    gl = gradient_layers(o, *small)
    col, alp = gl
    col = col.resize((w, h), Image.BILINEAR)
    alp = alp.resize((w, h), Image.BILINEAR)
    from PIL import ImageChops

    r, g, b, a = layer.split()
    rgb = ImageChops.multiply(Image.merge("RGB", (r, g, b)), col)
    a = ImageChops.multiply(a, alp)
    return Image.merge("RGBA", (*rgb.split(), a))


def backdrop():
    bg = Image.new("RGB", (W, H), BACKDROP)
    # soft blurred blobs so it reads as a blurred game scene behind the frame
    d = ImageDraw.Draw(bg)
    d.ellipse([200, -300, 1500, 500], fill=(40, 52, 72))
    d.ellipse([900, 600, 2300, 1400], fill=(24, 29, 40))
    d.ellipse([-400, 500, 700, 1300], fill=(33, 40, 55))
    bg = bg.filter(ImageFilter.GaussianBlur(160))
    return bg.convert("RGBA")


def render(dump_path, out_path):
    data = json.load(open(dump_path))
    objs = data["objs"]
    by_i = {o["i"]: o for o in objs}
    kids = {}
    roots = []
    for o in objs:
        p = o.get("parent")
        if p is None or p not in by_i:
            roots.append(o)
        else:
            kids.setdefault(p, []).append(o)
    canvas = backdrop()
    count = 0

    def draw(o):
        nonlocal count
        res = render_object(o)
        if res is not None:
            layer, lx, ly = res
            canvas.alpha_composite(layer, (0, 0), (0, 0)) if False else _paste(canvas, layer, lx, ly)
            count += 1
        for c in sorted(kids.get(o["i"], []), key=lambda k: (k["z"], k["i"])):
            draw(c)

    for r in sorted(roots, key=lambda k: (k["z"], k["i"])):
        draw(r)
    canvas.convert("RGB").save(out_path)
    return count


def _paste(canvas, layer, x, y):
    # clip to canvas
    sx, sy = max(0, -x), max(0, -y)
    ex, ey = min(layer.width, W - x), min(layer.height, H - y)
    if ex <= sx or ey <= sy:
        return
    canvas.alpha_composite(layer.crop((sx, sy, ex, ey)), (x + sx, y + sy))


if __name__ == "__main__":
    src = sys.argv[1]
    if not os.path.isabs(src):
        src = os.path.join(HERE, src)
    state = os.path.basename(src).replace("layout_", "").replace(".json", "")
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, f"studio_v2_{state}.png")
    n = render(src, out)
    print(f"{out}: {n} objects drawn")
    if _missing:
        print("MISSING pictures (magenta boxes):", sorted(_missing))
