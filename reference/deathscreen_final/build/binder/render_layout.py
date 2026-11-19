"""(2026-10-21, DeathScreenFinal binder: copied from reference/deathscreen_inkshot/build/render_layout.py; dump_final.lua
writes the dumps; glints and grey art are read from the 10-17 build; missing art is listed.)
Redraws a layout dump of the InkShot death screen (dump_layout.lua -> captures/layout_<tag>.json) with the game's own
pictures, for a visual check while Studio isn't drawing (no screen_capture). Approximations: no ViewportFrames (a
placeholder box), the headshot is a grey disc, text is FredokaOne fitted to its box with its outline, UIStroke on
frames is drawn as a line. Usage: python3 render_layout.py <tag> [background.jpg]
"""
import json, math, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageChops

HERE = os.path.dirname(os.path.abspath(__file__))
REF = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
INKSHOT = os.path.join(REF, "deathscreen_inkshot", "build")
FONT = os.path.join(REF, "loadout_select", "preview", "fonts", "FredokaOne-Regular.ttf")

# asset id -> local file
IDS = {}
def add(asset, path):
    IDS[asset.replace("rbxassetid://", "")] = path
tint = json.load(open(os.path.join(REF, "deathscreen_export", "tint", "assets.json")))
for k, v in tint["BorderTint"].items():
    add(v, os.path.join(REF, "deathscreen_export", "tint", f"BorderTint_{k}.png"))
for k, v in tint["BorderShine"].items():
    add(v, os.path.join(REF, "deathscreen_export", "tint", f"BorderShine_{k}.png"))
add(tint["SplatTint"], os.path.join(REF, "deathscreen_export", "tint", "SplatTint.png"))
add(tint["SplatShine"], os.path.join(REF, "deathscreen_export", "tint", "SplatShine.png"))
add(tint["DropletTint"], os.path.join(REF, "deathscreen_export", "tint", "DropletTint.png"))
add(tint["DropletShine"], os.path.join(REF, "deathscreen_export", "tint", "DropletShine.png"))
for name, asset in json.load(open(os.path.join(REF, "deathscreen_goo", "uploads.json"))).items():
    add(asset, os.path.join(REF, "deathscreen_goo", name))
keys = json.load(open(os.path.join(REF, "deathscreen_export", "assets.json")))["keys"]
for r, asset in keys.items():
    add(asset, os.path.join(REF, "deathscreen_export", "layers", f"{r}.png"))
for name, r in {"InkAK": "R18", "InkBurstRifle": "R24", "InkShotgun": "R30", "InkSniper": "R58", "InkPistol": "R19",
                "InkGrenade": "R20", "InkRPG": "R32", "TidalSlam": "R21", "InkTempest": "R27"}.items():
    pass
ev3 = {"111065336247886": "R18", "124722380147483": "R24", "130211859010797": "R30", "93123389535738": "R58",
       "107787265805588": "R19", "111038891178405": "R20", "78019984292297": "R32", "124187274230405": "R21",
       "117359846651815": "R27"}
for asset, r in ev3.items():
    add(asset, os.path.join(REF, "equip_v2_figma_export", "final", f"{r}.png"))
for name, asset in json.load(open(os.path.join(INKSHOT, "glints", "glints.json"))).items():
    add(asset, os.path.join(INKSHOT, "glints", f"glint_{name}.png"))
# (2026-10-18) the lobby SPAWN button's art (lime) and its grey copies
for r, asset in json.load(open(os.path.join(REF, "lobyhud_export", "uploads.json"))).items():
    add(asset, os.path.join(REF, "lobyhud_export", "final", f"{r}.png"))
for name, asset in json.load(open(os.path.join(INKSHOT, "art", "spawn_grey", "uploads.json"))).items():
    if not name.startswith("_"):
        add(asset, os.path.join(INKSHOT, "art", "spawn_grey", f"{name}.png"))
CACHE = {}

MISSING = set()

def image(asset):
    key = asset.replace("rbxassetid://", "")
    path = IDS.get(key)
    if path is None or not os.path.exists(path):
        MISSING.add(key)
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
    a = a.point(lambda v: int(v * alpha))
    return Image.merge("RGBA", (r, g, b, a))

def gradient(w, h, keys, rotation):
    # vertical (rotation 90) or horizontal (0) colour gradient
    out = Image.new("RGBA", (w, h))
    px = out.load()
    stops = [(t, hexrgb(c)) for t, c in keys]
    def at(u):
        for i in range(len(stops) - 1):
            t0, c0 = stops[i]
            t1, c1 = stops[i + 1]
            if u <= t1:
                k = 0 if t1 == t0 else (u - t0) / (t1 - t0)
                return tuple(int(c0[j] + (c1[j] - c0[j]) * k) for j in range(3))
        return stops[-1][1]
    vertical = abs((rotation % 180) - 90) < 45
    n = h if vertical else w
    for i in range(n):
        c = at(i / max(1, n - 1))
        if vertical:
            for x in range(w):
                px[x, i] = c + (255,)
        else:
            for y in range(h):
                px[i, y] = c + (255,)
    return out

def rounded_mask(w, h, corner):
    mask = Image.new("L", (w, h), 0)
    if corner is None:
        ImageDraw.Draw(mask).rectangle([0, 0, w, h], fill=255)
    else:
        r = corner[0] * min(w, h) + corner[1]
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, h - 1], radius=max(0, min(r, min(w, h) / 2)), fill=255)
    return mask

def fit_font(text, w, h):
    lo, hi = 4, 400
    while lo < hi:
        mid = (lo + hi + 1) // 2
        f = ImageFont.truetype(FONT, mid)
        b = f.getbbox(text)
        if b[2] - b[0] <= w * 0.98 and (b[3] - b[1]) <= h * 0.92 and mid <= h * 1.15:
            lo = mid
        else:
            hi = mid - 1
    return ImageFont.truetype(FONT, lo)

def render(tag, background=None):
    data = json.load(open(os.path.join(HERE, "captures", f"layout_{tag}.json")))
    vw, vh = data["Viewport"]
    canvas = Image.new("RGBA", (vw, vh), (40, 44, 60, 255))
    if background and os.path.exists(background):
        bg = Image.open(background).convert("RGBA").resize((vw, vh))
        canvas.alpha_composite(bg)
    items = data["Items"]
    # tree: path -> item; children sorted by ZIndex then dump order (Sibling behaviour)
    by_path = {it["Path"]: it for it in items}
    children = {}
    for it in items:
        parent = it["Path"].rsplit(".", 1)[0] if "." in it["Path"] else ""
        while parent and parent not in by_path:
            parent = parent.rsplit(".", 1)[0] if "." in parent else ""
        children.setdefault(parent, []).append(it)
    def draw(it):
        w, h = int(round(it["W"] * it.get("Scale", 1))), int(round(it["H"] * it.get("Scale", 1)))
        if w < 1 or h < 1:
            return
        cx, cy = it["X"] + it["W"] / 2, it["Y"] + it["H"] / 2
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        corner = it.get("Corner")
        if it["BgT"] < 0.999:
            if "Grad" in it and it["Class"] in ("Frame", "ImageButton", "TextButton"):
                fill = gradient(w, h, it["Grad"]["Color"], it["Grad"]["Rotation"])
            else:
                fill = Image.new("RGBA", (w, h), hexrgb(it["Bg"]) + (255,))
            fill = with_alpha(fill, 1 - it["BgT"])
            if "Grad" in it and it["Grad"]["Transparency"] and any(k[1] > 0.001 for k in it["Grad"]["Transparency"]):
                # a transparency band (the SPAWN shine / the gun glint): across, at its offset
                tk = it["Grad"]["Transparency"]
                off = it["Grad"]["Offset"][0]
                band = Image.new("L", (w, h), 0)
                bp = band.load()
                for x in range(w):
                    u = x / max(1, w - 1) - off
                    tval = 1.0
                    for i in range(len(tk) - 1):
                        if tk[i][0] <= u <= tk[i + 1][0]:
                            k = (u - tk[i][0]) / max(1e-6, tk[i + 1][0] - tk[i][0])
                            tval = tk[i][1] + (tk[i + 1][1] - tk[i][1]) * k
                    for y in range(h):
                        bp[x, y] = int(255 * (1 - tval))
                r, g, b, a = fill.split()
                fill = Image.merge("RGBA", (r, g, b, ImageChops.multiply(a, band)))
            layer.alpha_composite(Image.composite(fill, Image.new("RGBA", (w, h)), rounded_mask(w, h, corner)))
        if it.get("Image"):
            src = image(it["Image"])
            if src is not None:
                rx, ry, rw, rh = it.get("Rect", [0, 0, 0, 0])
                if rw > 0 and rh > 0:
                    src = src.crop((int(rx), int(ry), int(rx + rw), int(ry + rh)))
                if it.get("ScaleType") == "Fit":
                    k = min(w / src.width, h / src.height)
                    pic = src.resize((max(1, int(src.width * k)), max(1, int(src.height * k))), Image.LANCZOS)
                    tmp = Image.new("RGBA", (w, h))
                    tmp.alpha_composite(pic, ((w - pic.width) // 2, (h - pic.height) // 2))
                    pic = tmp
                else:
                    pic = src.resize((w, h), Image.LANCZOS)
                col = hexrgb(it["ImgC"])
                if col != (255, 255, 255):
                    pic = multiply(pic, col)
                pic = with_alpha(pic, 1 - it["ImgT"])
                if "Grad" in it and it["Class"] == "ImageLabel" and it["Grad"]["Transparency"]:
                    tk = it["Grad"]["Transparency"]
                    off = it["Grad"]["Offset"][0]
                    band = Image.new("L", (w, h), 0)
                    bp = band.load()
                    for x in range(w):
                        u = x / max(1, w - 1) - off
                        tval = 1.0
                        for i in range(len(tk) - 1):
                            if tk[i][0] <= u <= tk[i + 1][0]:
                                k = (u - tk[i][0]) / max(1e-6, tk[i + 1][0] - tk[i][0])
                                tval = tk[i][1] + (tk[i + 1][1] - tk[i][1]) * k
                        for y in range(h):
                            bp[x, y] = int(255 * (1 - tval))
                    r, g, b, a = pic.split()
                    pic = Image.merge("RGBA", (r, g, b, ImageChops.multiply(a, band)))
                layer.alpha_composite(pic)
            elif it["Image"].startswith("rbxthumb"):
                ImageDraw.Draw(layer).ellipse([w * 0.12, h * 0.12, w * 0.88, h * 0.88], fill=(150, 140, 160, 255))
                ImageDraw.Draw(layer).text((w * 0.3, h * 0.42), "head", fill=(40, 30, 50, 255))
        if it.get("Viewport"):
            ImageDraw.Draw(layer).rectangle([2, 2, w - 3, h - 3], outline=(255, 255, 0, 255), width=2)
        if it.get("Stroke") and it["Class"] != "TextLabel" and it["Stroke"][3] == "Border":
            th, col, tr = it["Stroke"][0], hexrgb(it["Stroke"][1]), it["Stroke"][2]
            d = ImageDraw.Draw(layer)
            r = (corner[0] * min(w, h) + corner[1]) if corner else 0
            d.rounded_rectangle([0, 0, w - 1, h - 1], radius=max(0, min(r, min(w, h) / 2)), outline=col + (int(255 * (1 - tr)),), width=max(1, int(round(th))))
        if it.get("Text") and it["TxtT"] < 0.999:
            font = fit_font(it["Text"], w, h)
            d = ImageDraw.Draw(layer)
            b = font.getbbox(it["Text"])
            tx = (w - (b[2] - b[0])) / 2 - b[0]
            if it.get("XAlign") == "Left":
                tx = -b[0]
            elif it.get("XAlign") == "Right":
                tx = w - b[2]
            ty = (h - (b[3] - b[1])) / 2 - b[1]
            sw = 0
            scol = (0, 0, 0)
            if it.get("Stroke"):
                sw = max(1, int(round(it["Stroke"][0])))
                scol = hexrgb(it["Stroke"][1])
                salpha = int(255 * (1 - it["Stroke"][2]) * (1 - it["TxtT"]))
            d.text((tx, ty), it["Text"], font=font, fill=hexrgb(it["TxtC"]) + (int(255 * (1 - it["TxtT"])),),
                   stroke_width=sw, stroke_fill=(scol + (salpha,)) if sw else None)
        if abs(it["R"]) > 0.01:
            layer = layer.rotate(-it["R"], resample=Image.BICUBIC, expand=True)
        canvas.alpha_composite(layer, (int(round(cx - layer.width / 2)), int(round(cy - layer.height / 2))))
        for child in sorted(children.get(it["Path"], []), key=lambda c: (c["Z"][-1], c["Order"])):
            draw(child)
    for top in sorted(children.get("", []), key=lambda c: (c["Z"][-1], c["Order"])):
        draw(top)
    out = os.path.join(HERE, "captures", f"render_{tag}.png")
    canvas.convert("RGB").save(out)
    return out, data.get("Inspect", {})

if __name__ == "__main__":
    tag = sys.argv[1]
    bg = sys.argv[2] if len(sys.argv) > 2 else None
    path, ins = render(tag, bg)
    print(path, ins)
    if MISSING:
        print("missing art:", sorted(MISSING))
