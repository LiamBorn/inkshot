"""Local redraw of the runtime template PassScreen_Missions at 1920 x 1080 from make_template.py's own node list and
the uploaded pictures (final/, raw/c0c1118a.png = the Map Voting splat), populated the way the binder will populate it
(Templates.Card / SectionTag clones at BOARD.slots with FinalChallanges' rows), then compared with Figma's render of the
group (dl/group_export.png, board at +18, +15). A check of the template's geometry and pictures before Studio builds it.

Approximations: one-line TextScaled text = FredokaOne at box height / 1.155; UIStroke Inner drawn inside the box;
no UIShadow. usage: python3 redraw_template.py  -> check/template_redraw.png, check/template_compare.jpg
"""
import json, math, os, runpy
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(HERE)
os.makedirs("check", exist_ok=True)
FONT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "loadout_select", "preview", "fonts", "FredokaOne-Regular.ttf"))
T = runpy.run_path("make_template.py", run_name="redraw")
N, BY = T["N"], T["BY"]
UP = json.load(open("uploads.json"))
IDS = {v.replace("rbxassetid://", ""): os.path.join("final", k + ".png") for k, v in UP.items()}
IDS["104354803303416"] = os.path.join("raw", "c0c1118a.png")
CACHE = {}


def image(asset):
    p = IDS.get(str(asset).replace("rbxassetid://", ""))
    if not p:
        return None
    if p not in CACHE:
        CACHE[p] = Image.open(p).convert("RGBA")
    return CACHE[p]


def tinted(img, rgb, transparency=0.0):
    a = np.asarray(img).astype(np.float32)
    a[..., :3] *= np.array(rgb, np.float32) / 255.0
    a[..., 3] *= (1 - transparency)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def nine(img, w, h, sc, scale):
    """9-slice: corners keep their pixel size x scale, the rest stretches."""
    x0, y0, x1, y1 = sc
    W, H = img.size
    L, R, Tp, B = x0 * scale, (W - x1) * scale, y0 * scale, (H - y1) * scale
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    xs = [(0, x0, 0, L), (x0, x1, L, w - R), (x1, W, w - R, w)]
    ys = [(0, y0, 0, Tp), (y0, y1, Tp, h - B), (y1, H, h - B, h)]
    for sx0, sx1, dx0, dx1 in xs:
        for sy0, sy1, dy0, dy1 in ys:
            dw, dh = int(round(dx1)) - int(round(dx0)), int(round(dy1)) - int(round(dy0))
            if dw > 0 and dh > 0 and sx1 > sx0 and sy1 > sy0:
                out.alpha_composite(img.crop((sx0, sy0, sx1, sy1)).resize((dw, dh), Image.LANCZOS), (int(round(dx0)), int(round(dy0))))
    return out


def cover(img, w, h):
    k = max(w / img.width, h / img.height)
    big = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS)
    x, y = (big.width - w) // 2, (big.height - h) // 2
    return big.crop((x, y, x + w, y + h))


def fit_font(text, w, h):
    size = max(4, int(round(h / 1.155)))
    while size > 4 and ImageFont.truetype(FONT, size).getlength(text) > w:
        size -= 1
    return ImageFont.truetype(FONT, size)


def cut_mask(w, h, rotation):
    """UIGradient Transparency 0 -> 0.5 opaque, 0.5 -> 1 clear, along the axis turned `rotation` deg clockwise."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = (xx + 0.5) / w - 0.5, (yy + 0.5) / h - 0.5
    r = math.radians(rotation)
    t = dx * math.cos(r) + dy * math.sin(r) + 0.5
    return np.where(t < 0.5, 1.0, 0.0).astype(np.float32)


def abs_box(path):
    n = BY[path]
    if n["box"] is not None and path != T["B"] and n["scale"] is None:
        return n["box"]
    if path in (T["M"], T["M"] + ".Background", T["M"] + ".Background.Pattern", T["B"]):
        return [0.0, 0.0, 1920.0, 1080.0]
    if n["box"] is not None and n["scale"] is not None and n["path"] != T["B"]:
        return n["box"]
    parent = path.rsplit(".", 1)[0]
    px, py, pw, ph = abs_box(parent)
    sx = n["scale"]
    w, h = sx[2] * pw, sx[3] * ph
    return [px + sx[0] * pw - w / 2, py + sx[1] * ph - h / 2, w, h]


def deco_of(path, cls):
    for c, p in BY[path]["deco"]:
        if c == cls:
            return p
    return None


canvas = Image.new("RGBA", (1920, 1080), (0, 0, 0, 255))
children = {}
for n in N:
    parent = n["path"].rsplit(".", 1)[0] if "." in n["path"] else ""
    children.setdefault(parent, []).append(n["path"])
missing = []


def draw(path, target, origin, clip=None, override=None):
    n = BY[path]
    p = dict(n["props"])
    if override and path in override:
        p.update(override[path])
    if p.get("Visible") is False:
        return
    x, y, w, h = abs_box(path) if not (override and "_box" in override.get(path, {})) else override[path]["_box"]
    if override and "_shift" in override:
        sx, sy = override["_shift"]
        x, y = x + sx, y + sy
    W, H = int(round(w)), int(round(h))
    layer = None
    if W >= 1 and H >= 1:
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        corner = deco_of(path, "UICorner")
        if p.get("BackgroundTransparency", 1) < 0.999:
            col = p.get("BackgroundColor3", (255, 255, 255))
            fill = Image.new("RGBA", (W, H), tuple(int(c) for c in col) + (255,))
            g = deco_of(path, "UIGradient")
            if g and "Colors" in g:
                (t0, c0), (t1, c1) = g["Colors"]
                u = np.linspace(0, 1, W)[None, :, None]
                arr = np.array(c0, np.float32) + (np.array(c1, np.float32) - np.array(c0, np.float32)) * u
                arr = np.repeat(arr, H, 0)
                fill = Image.fromarray(np.concatenate([arr, np.full((H, W, 1), 255.0)], -1).astype(np.uint8), "RGBA")
            mask = Image.new("L", (W, H), 0)
            r = 0
            if corner:
                kind, v = corner["CornerRadius"]
                r = v * min(W, H) if kind == "scale" else v
            ImageDraw.Draw(mask).rounded_rectangle([0, 0, W - 1, H - 1], radius=max(0, min(r, min(W, H) / 2)), fill=255)
            layer.paste(fill, (0, 0), mask)
        if "Image" in p:
            src = image(p["Image"])
            if src is None:
                missing.append(path)
            else:
                st = p.get("ScaleType", "Stretch")
                if st == "Slice":
                    pic = nine(src, W, H, p["SliceCenter"], p.get("SliceScale", 1))
                elif st == "Crop":
                    pic = cover(src, W, H)
                elif st == "Fit":
                    k = min(W / src.width, H / src.height)
                    pic = Image.new("RGBA", (W, H), (0, 0, 0, 0))
                    s2 = src.resize((max(1, round(src.width * k)), max(1, round(src.height * k))), Image.LANCZOS)
                    pic.alpha_composite(s2, ((W - s2.width) // 2, (H - s2.height) // 2))
                else:
                    pic = src.resize((W, H), Image.LANCZOS)
                pic = tinted(pic, p.get("ImageColor3", (255, 255, 255)), p.get("ImageTransparency", 0))
                g = deco_of(path, "UIGradient")
                if g and g.get("Cut"):
                    a = np.asarray(pic).astype(np.float32)
                    a[..., 3] *= cut_mask(W, H, g["Rotation"])
                    pic = Image.fromarray(a.astype(np.uint8), "RGBA")
                if corner and corner["CornerRadius"][0] == "scale":
                    m = Image.new("L", (W, H), 0)
                    ImageDraw.Draw(m).ellipse([0, 0, W - 1, H - 1], fill=255)
                    a = np.asarray(pic).astype(np.float32)
                    a[..., 3] *= np.asarray(m).astype(np.float32) / 255
                    pic = Image.fromarray(a.astype(np.uint8), "RGBA")
                layer.alpha_composite(pic)
        s = deco_of(path, "UIStroke")
        if s and s.get("Position") == "Inner":
            th = s["Thickness"]
            ImageDraw.Draw(layer).ellipse([th / 2, th / 2, W - 1 - th / 2, H - 1 - th / 2], outline=tuple(s["Color"]) + (255,), width=int(round(th)))
        if "Text" in p and p.get("TextTransparency", 0) < 0.999:
            font = fit_font(p["Text"], W, H)
            d = ImageDraw.Draw(layer)
            col = tuple(int(c) for c in p["color"]) + (255,)
            ax = p.get("ax", "C")
            if ax == "L":
                d.text((0, H / 2), p["Text"], font=font, anchor="lm", fill=col)
            elif ax == "R":
                d.text((W, H / 2), p["Text"], font=font, anchor="rm", fill=col)
            else:
                d.text((W / 2, H / 2), p["Text"], font=font, anchor="mm", fill=col)
        rot = p.get("Rotation", 0)
        cx, cy = x + w / 2 - origin[0], y + h / 2 - origin[1]
        if abs(rot) > 0.01:
            layer = layer.rotate(-rot, resample=Image.BICUBIC, expand=True)
        target.alpha_composite(layer, (int(round(cx - layer.width / 2)), int(round(cy - layer.height / 2))))
    kids = children.get(path, [])
    if not kids:
        return
    if p.get("ClipsDescendants"):
        sub = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        for k in kids:
            draw(k, sub, (x, y), override=override)
        target.alpha_composite(sub, (int(round(x - origin[0])), int(round(y - origin[1]))))
    else:
        for k in kids:
            draw(k, target, origin, override=override)


# the template as it is (Templates hidden, lists empty)
for top in children[""]:
    if top == T["M"]:
        draw(top, canvas, (0, 0))

# populate like the binder: section tags + cards at BOARD.slots with FinalChallanges' rows (preview MS.DATA)
TP, CD = T["TP"], T["CD"]
card_box = BY[CD]["box"]
ROWS = [  # (y, title, cur, max, chips [(kind, iconX)], claim, stripe)
    (250, "COMPLETE 3 DAILY CHALLENGES", 0, 3, [("coin", 1717)], False, False),
    (340, "COMPLETE ALL 3 WEEKLY QUESTS", 1, 3, [("gem", 1648), ("coin", 1735)], False, False),
    (503, "SPLAT 15 ENEMIES", 15, 15, [("gem", 1479), ("coin", 1550)], True, True),
    (592, "INK 1,000P OF TURF", 135, 1000, [("gem", 1655), ("coin", 1726)], False, False),
    (681, "GET 5 HEAD-HIT SPLATS", 4, 5, [("gem", 1655), ("coin", 1726)], False, False),
    (770, "DEAL 2,500 DAMAGE", 63, 2500, [("gem", 1655), ("coin", 1726)], False, False),
    (860, "EARN 500 COINS FROM ROUNDS", 120, 500, [("gem", 1655), ("coin", 1726)], False, False),
    (949, "BOUNCE OFF A JUMP PAD 10 TIMES", 4, 10, [("gem", 1655), ("coin", 1726)], False, False),
]
AMOUNTS = {250: {"coin": "500"}, 340: {"gem": "25", "coin": "1K"}}
gem_icon = abs_box(CD + ".Chips.Gem.Icon")
coin_icon = abs_box(CD + ".Chips.Coin.Icon")
for y, title, cur, mx, chips, claim, stripe in ROWS:
    dy = y - card_box[1]
    ov = {"_shift": (0, dy)}
    # every card child moves with the card; titles / counts / bars get the row's values
    ov[CD + ".Title"] = {"Text": title}
    ov[CD + ".Count"] = {"Text": "%s/%s" % ("{:,}".format(cur), "{:,}".format(mx))}
    fb = abs_box(CD + ".Bar")
    frac = cur / mx
    ov[CD + ".Bar.Fill"] = {"_box": [fb[0], fb[1], max(frac * fb[2], 10 if cur > 0 else 0), fb[3]]}
    if cur == 0:
        ov[CD + ".Bar.Fill"]["Visible"] = False
    ov[CD + ".Stripe"] = {"Visible": stripe}
    ov[CD + ".ClaimBtn"] = {"Visible": claim}
    have = {k for k, _ in chips}
    for kind, X in chips:
        name = "Gem" if kind == "gem" else "Coin"
        ib = gem_icon if kind == "gem" else coin_icon
        sx = X - ib[0]
        fr = abs_box(CD + ".Chips." + name)
        ov[CD + ".Chips." + name] = {"_box": [fr[0] + sx, fr[1], fr[2], fr[3]]}
        for part in ("Icon", "Amount"):
            b = abs_box(CD + ".Chips." + name + "." + part)
            ov[CD + ".Chips." + name + "." + part] = {"_box": [b[0] + sx, b[1], b[2], b[3]]}
        amt = AMOUNTS.get(y, {}).get(kind)
        if amt:
            ov[CD + ".Chips." + name + ".Amount"]["Text"] = amt
    for kind, name in (("gem", "Gem"), ("coin", "Coin")):
        if kind not in have:
            ov[CD + ".Chips." + name] = {"Visible": False}
    # shift every _box override by the row too (draw() adds _shift to all boxes)
    draw(CD, canvas, (0, 0), override=ov)
# section tags: SPECIAL as the template is; DAILY = ArtDaily + Glow on, Art off, white label, box 287 x 38 at 673, 452
draw(TP + ".SectionTag", canvas, (0, 0))
st = BY[TP + ".SectionTag"]["box"]
db = [673.0, 452.0, 287.0, 38.0]
ovt = {TP + ".SectionTag": {"_box": db}, TP + ".SectionTag.Art": {"Visible": False},
       TP + ".SectionTag.ArtDaily": {"Visible": True, "_box": db},
       TP + ".SectionTag.Glow": {"ImageTransparency": 0.61, "_box": [db[0] - 23.5, db[1] - 23.5, db[2] + 47, db[3] + 47]},
       TP + ".SectionTag.Label": {"Text": "DAILY CHALLENGES", "color": (255, 255, 255), "_box": [673 + (287 - 308.2) / 2, 452 + 19 - 11.55, 308.2, 23.1]}}
draw(TP + ".SectionTag", canvas, (0, 0), override=ovt)

canvas.convert("RGB").save("check/template_redraw.png")
fig = Image.open("dl/group_export.png").convert("RGB").crop((18, 15, 18 + 1920, 15 + 1080))
fig.save("check/figma_board.png")
pair = Image.new("RGB", (1920, 1080 * 2 + 10), (255, 255, 255))
pair.paste(fig, (0, 0))
pair.paste(canvas.convert("RGB"), (0, 1090))
pair.resize((960, 1085)).save("check/template_compare.jpg", quality=88)
a = np.asarray(fig).astype(np.float32)
b = np.asarray(canvas.convert("RGB")).astype(np.float32)
d = np.abs(a - b).max(-1)
print("missing pictures:", missing or "none")
for name, (x0, y0, x1, y1) in {"whole": (0, 0, 1920, 1080), "left column": (0, 100, 440, 1060), "sub tabs": (900, 50, 1560, 200),
                               "cards": (676, 240, 1830, 1030), "currency": (1360, 10, 1830, 85)}.items():
    r = d[y0:y1, x0:x1]
    print("%-12s mean %.2f  px>32 %.2f%%  px>64 %.2f%%" % (name, r.mean(), (r > 32).mean() * 100, (r > 64).mean() * 100))
