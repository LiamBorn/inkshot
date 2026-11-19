"""Redraw the Studio layout dump of the DeathScreenFinal import (dump_layout.lua -> captures/layout_<tag>.json) with the
pictures it uses, over Figma's mock backdrop, and compare it with Figma's render (figma_group.png). A visual check for
when Studio can't screen_capture (2026-10-21: the viewport ran at ~15 fps under 15 sessions and captures timed out).
Approximations: text is FredokaOne fitted to its box (TextScaled) with its outline; a frame's UIStroke is a line.
Usage: python3 render_layout.py [tag]   -> captures/render_<tag>.png, compare.jpg, compare_card.jpg
Adapted from ../deathscreen_inkshot/build/render_layout.py (2026-10-17)."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REF = os.path.normpath(os.path.join(HERE, ".."))
FONT = os.path.join(REF, "loadout_select", "preview", "fonts", "FredokaOne-Regular.ttf")
BACKDROP = os.path.join(REF, "deathscreen_inkshot_figma_export", "raw", "93247630.png")  # Figma's Background fill

IDS = {}
def add(asset, path):
    IDS[asset.replace("rbxassetid://", "")] = path
for k, v in json.load(open(os.path.join(HERE, "uploads.json"))).items():
    if os.path.exists(os.path.join(HERE, "final", k + ".png")):
        add(v, os.path.join(HERE, "final", k + ".png"))
tint = json.load(open(os.path.join(REF, "deathscreen_export", "tint", "assets.json")))
for kind in ("BorderTint", "BorderShine"):
    for k, v in tint[kind].items():
        add(v, os.path.join(REF, "deathscreen_export", "tint", f"{kind}_{k}.png"))
for name, asset in json.load(open(os.path.join(REF, "deathscreen_goo", "uploads.json"))).items():
    add(asset, os.path.join(REF, "deathscreen_goo", name))
CACHE = {}

def image(asset):
    path = IDS.get(asset.replace("rbxassetid://", ""))
    if path is None or not os.path.exists(path):
        return None
    if path not in CACHE:
        CACHE[path] = Image.open(path).convert("RGBA")
    return CACHE[path]

def hexrgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

def multiply(img, rgb):
    a = np.asarray(img).astype(np.float32)
    a[..., :3] *= np.array(rgb, np.float32) / 255.0
    return Image.fromarray(a.astype(np.uint8), "RGBA")

def gradient(w, h, keys, rotation):
    stops = [(t, np.array(hexrgb(c), np.float32)) for t, c in keys]
    vertical = abs((rotation % 180) - 90) < 45
    n = h if vertical else w
    u = np.linspace(0, 1, max(1, n))
    col = np.zeros((n, 3), np.float32)
    for i in range(len(stops) - 1):
        t0, c0 = stops[i]
        t1, c1 = stops[i + 1]
        m = (u >= t0) & (u <= t1)
        k = ((u[m] - t0) / max(1e-6, t1 - t0))[:, None]
        col[m] = c0 + (c1 - c0) * k
    arr = np.repeat(col[:, None, :], w, 1) if vertical else np.repeat(col[None, :, :], h, 0)
    out = np.concatenate([arr, np.full(arr.shape[:2] + (1,), 255, np.float32)], -1)
    return Image.fromarray(out.astype(np.uint8), "RGBA")

def rounded_mask(w, h, corner):
    mask = Image.new("L", (w, h), 0)
    r = 0 if corner is None else corner[0] * min(w, h) + corner[1]
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, h - 1], radius=max(0, min(r, min(w, h) / 2)), fill=255)
    return mask

def fit_font(text, w, h):
    # TextScaled one-line label: Roblox TextSize = the box height (FredokaOne TextSize T ~ em T / 1.155, the
    # planner's Figma -> Roblox factor), shrunk only when the line is wider than the box
    size = max(4, int(round(h / 1.155)))
    while size > 4 and ImageFont.truetype(FONT, size).getlength(text) > w:
        size -= 1
    return ImageFont.truetype(FONT, size)

def render(tag):
    data = json.load(open(os.path.join(HERE, "captures", f"layout_{tag}.json")))
    vw, vh = data["Viewport"]
    canvas = Image.new("RGBA", (vw, vh), (40, 44, 60, 255))
    if os.path.exists(BACKDROP):  # FILL = cover
        bg = Image.open(BACKDROP).convert("RGBA")
        k = max(vw / bg.width, vh / bg.height)
        bg = bg.resize((round(bg.width * k), round(bg.height * k)), Image.LANCZOS)
        canvas.alpha_composite(bg.crop(((bg.width - vw) // 2, (bg.height - vh) // 2, (bg.width - vw) // 2 + vw, (bg.height - vh) // 2 + vh)))
    items = data["Items"]
    by_path = {it["Path"]: it for it in items}
    children = {}
    for it in items:
        parent = it["Path"].rsplit(".", 1)[0] if "." in it["Path"] else ""
        while parent and parent not in by_path:
            parent = parent.rsplit(".", 1)[0] if "." in parent else ""
        children.setdefault(parent, []).append(it)
    missing = []
    def draw(it):
        w, h = int(round(it["W"])), int(round(it["H"]))
        if w >= 1 and h >= 1:
            cx, cy = it["X"] + it["W"] / 2, it["Y"] + it["H"] / 2
            layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            corner = it.get("Corner")
            if it["BgT"] < 0.999:
                fill = gradient(w, h, it["Grad"]["Color"], it["Grad"]["Rotation"]) if "Grad" in it else Image.new("RGBA", (w, h), hexrgb(it["Bg"]) + (255,))
                layer.alpha_composite(Image.composite(fill, Image.new("RGBA", (w, h)), rounded_mask(w, h, corner)))
            if it.get("Image"):
                src = image(it["Image"])
                if src is None:
                    missing.append(it["Path"])
                else:
                    pic = src.resize((w, h), Image.LANCZOS)
                    col = hexrgb(it["ImgC"])
                    if col != (255, 255, 255):
                        pic = multiply(pic, col)
                    layer.alpha_composite(pic)
            if it.get("Stroke") and it["Class"] != "TextLabel" and it["Stroke"][3] == "Border":
                th, col, tr = it["Stroke"][0], hexrgb(it["Stroke"][1]), it["Stroke"][2]
                pad = int(round(th)) + 1  # an Outer stroke is drawn outside the box
                big = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
                r = (corner[0] * min(w, h) + corner[1]) if corner else 0
                ImageDraw.Draw(big).rounded_rectangle([pad - th, pad - th, pad + w - 1 + th, pad + h - 1 + th], radius=max(0, min(r + th, (min(w, h) + 2 * th) / 2)),
                                                      outline=col + (int(255 * (1 - tr)),), width=max(1, int(round(th))))
                big.alpha_composite(layer, (pad, pad))
                layer = big
            if it.get("Text") and it["TxtT"] < 0.999:
                font = fit_font(it["Text"], w, h)
                pad = 8
                big = Image.new("RGBA", (layer.width + 2 * pad, layer.height + 2 * pad), (0, 0, 0, 0))
                big.alpha_composite(layer, (pad, pad))
                d = ImageDraw.Draw(big)
                sw, sfill = 0, None
                if it.get("Stroke"):
                    sw = max(1, int(round(it["Stroke"][0])))
                    sfill = hexrgb(it["Stroke"][1]) + (int(255 * (1 - it["Stroke"][2]) * (1 - it["TxtT"])),)
                # the line box sits centred in the label (TextYAlignment Center): anchor "mm" = middle of ascender/descender
                d.text((big.width / 2, big.height / 2), it["Text"], font=font, anchor="mm",
                       fill=hexrgb(it["TxtC"]) + (int(255 * (1 - it["TxtT"])),), stroke_width=sw, stroke_fill=sfill)
                layer = big
            if abs(it["R"]) > 0.01:
                layer = layer.rotate(-it["R"], resample=Image.BICUBIC, expand=True)
            canvas.alpha_composite(layer, (int(round(cx - layer.width / 2)), int(round(cy - layer.height / 2))))
        for child in sorted(children.get(it["Path"], []), key=lambda c: (c["Z"][-1], c["Order"])):
            draw(child)
    for top in sorted(children.get("", []), key=lambda c: (c["Z"][-1], c["Order"])):
        draw(top)
    out = os.path.join(HERE, "captures", f"render_{tag}.png")
    canvas.convert("RGB").save(out)
    return out, missing

if __name__ == "__main__":
    tag = sys.argv[1] if len(sys.argv) > 1 else "import"
    path, missing = render(tag)
    studio = Image.open(path).convert("RGB")
    figma = Image.open(os.path.join(HERE, "figma_group.png")).convert("RGB").resize(studio.size)
    pair = Image.new("RGB", (960, 1080 + 8), (255, 255, 255))
    pair.paste(figma.resize((960, 540), Image.LANCZOS), (0, 0))
    pair.paste(studio.resize((960, 540), Image.LANCZOS), (0, 548))
    pair.save(os.path.join(HERE, "compare.jpg"), quality=88)
    box = (620, 620, 1300, 1060)
    card = Image.new("RGB", (680, 880 + 8), (255, 255, 255))
    card.paste(figma.crop(box), (0, 0))
    card.paste(studio.crop(box), (0, 448))
    card.save(os.path.join(HERE, "compare_card.jpg"), quality=90)
    a = np.asarray(figma).astype(np.float32)
    b = np.asarray(studio).astype(np.float32)
    d = np.abs(a - b).max(-1)
    print(path, "| pictures not found locally:", missing or "none")
    for name, (x0, y0, x1, y1) in {"whole": (0, 0, 1920, 1080), "card": (669, 656, 1252, 1013), "border top band": (0, 0, 1920, 240)}.items():
        r = d[y0:y1, x0:x1]
        print("%-16s mean %.2f  px>32 %.2f%%  px>64 %.2f%%" % (name, r.mean(), (r > 32).mean() * 100, (r > 64).mean() * 100))
