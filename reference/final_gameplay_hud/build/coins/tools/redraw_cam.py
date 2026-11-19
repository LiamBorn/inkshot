# Redraws a Final.Coins dump (part boxes read in Studio) with the real art and FredokaOne, for a visual check.
import json, re, sys
from PIL import Image, ImageDraw, ImageFont
dump_path, out_path = sys.argv[1], sys.argv[2]
scale = 1.0
ROOT = "/Users/liamsantos/Roblox Splatoon/reference/final_gameplay_hud"
FONT = ROOT + "/preview/fonts/FredokaOne-Regular.ttf"
ART = ROOT + "/build/import/art/final/"
coin = Image.open(ROOT + "/preview/art/coin.png").convert("RGBA")
plate = Image.open(ART + "GooPlate.png").convert("RGBA")
drops = [Image.open(ART + f"GooDrop{i}.png").convert("RGBA") for i in range(1, 6)]
d = json.load(open(dump_path))
W, H = d["Screen"]
KX, KY, Z, CX, CY = 1920 / W, 1080 / H, 1.45, 1245, 600
for p in d["Parts"]:
    p["X"] = 960 + (p["X"] * KX - CX) * Z
    p["Y"] = 540 + (p["Y"] * KY - CY) * Z
    p["W"] = p["W"] * KX * Z
    p["H"] = p["H"] * KY * Z
    if "TextSize" in p: p["TextSize"] = p["TextSize"] * KY * Z
    if "Stroke" in p: p["Stroke"] = p["Stroke"] * KY * Z
img = Image.new("RGBA", (1920, 1080), (70, 80, 100, 255))
def hexc(h, a=255):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)
def paste(src, x, y, w, h, alpha):
    if w < 1 or h < 1 or alpha <= 0.01: return
    s = src.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.LANCZOS)
    if alpha < 1:
        a = s.split()[3].point(lambda v: int(v * alpha)); s.putalpha(a)
    img.alpha_composite(s, (int(x * scale), int(y * scale)))
def spans(text, base):
    out = []; pos = 0
    for m in re.finditer(r'<font color="#([0-9a-fA-F]{6})">(.*?)</font>', text):
        if m.start() > pos: out.append((text[pos:m.start()], base))
        out.append((m.group(2), m.group(1).lower())); pos = m.end()
    if pos < len(text): out.append((text[pos:], base))
    return [(re.sub(r"<[^>]+>", "", s).replace("&lt;", "<").replace("&gt;", ">").replace("&amp;", "&"), c) for s, c in out]
parts = [p for p in d["Parts"] if p["Vis"]]
byPath = {p["Path"]: p for p in d["Parts"]}
def key(p):
    # Sibling ZIndexBehavior: each ancestor's (ZIndex, name) from the root, so a subtree draws with its root
    names = p["Path"].split(".")
    k = []
    for i in range(1, len(names) + 1):
        q = byPath.get(".".join(names[:i]))
        k.append((q["Z"] if q else 0, names[i - 1]))
    return k
for p in sorted(parts, key=key):
    x, y, w, h = p["X"], p["Y"], p["W"], p["H"]
    name = p["Path"].split(".")[-1]
    if p["Class"] == "ImageLabel" and "Coin" in name:
        paste(coin, x, y, w, h, 1 - p.get("ImageT", 0))
    elif p["Class"] == "ImageLabel" and name in ("Panel", "CoinBack") and p["Path"].startswith("Currency"):
        a = 1 - p.get("ImageT", 0)
        if a > 0.01:
            lay = Image.new("RGBA", img.size, (0, 0, 0, 0)); dr = ImageDraw.Draw(lay)
            if name == "Panel":
                dr.polygon([(x, y), (x + w, y), (x + w * 0.874, y + h), (x, y + h)], fill=(8, 8, 11, int(255 * a)))
            else:
                dr.ellipse([x, y, x + w, y + h], fill=(8, 8, 11, int(255 * a)))
            img.alpha_composite(lay)
    elif p["Class"] == "ImageLabel" and name in ("Outline", "Bar", "Waves", "BarLine", "Gloss", "Shine"):
        pass
    elif name == "Body":
        paste(plate, x, y, w, h, 1 - p.get("BgT", 0) if p["Class"] == "Frame" else 1 - p.get("ImageT", 0))
    elif name.startswith("Drop") and p["Class"] != "TextLabel":
        i = int(name[4:]) - 1
        paste(drops[i], x, y, w, h, 1 - (p.get("BgT", 0) if p["Class"] == "Frame" else p.get("ImageT", 0)))
    elif p["Class"] == "Frame" and p.get("BgT", 1) < 0.99:
        a = int(255 * (1 - p["BgT"]))
        lay = Image.new("RGBA", img.size, (0, 0, 0, 0)); dr = ImageDraw.Draw(lay)
        r = min(w, h) * 0.2 * scale if name in ("Panel", "Gloss", "Shine") else min(w, h) * 0.5 * scale
        fill = hexc(p["Bg"], a if name != "Gloss" else int(a * 0.1))
        dr.rounded_rectangle([x * scale, y * scale, (x + w) * scale, (y + h) * scale], radius=r, fill=fill)
        img.alpha_composite(lay)
    elif p["Class"] == "TextLabel" and p.get("Text"):
        a = 1 - p.get("TextT", 0)
        if a <= 0.01: continue
        size = p["TextSize"] * scale
        font = ImageFont.truetype(FONT, max(1, int(round(size))))
        segs = spans(p["Text"], p["Color"]) if p.get("Rich") else [(p["Text"], p["Color"])]
        total = sum(font.getlength(s) for s, _ in segs)
        cx, cy = (x + w / 2) * scale, (y + h / 2) * scale
        tx = cx - total / 2
        stroke = max(0, int(round(p.get("Stroke", 0) * scale)))
        sa = 1 - p.get("StrokeT", 0)
        lay = Image.new("RGBA", img.size, (0, 0, 0, 0)); dr = ImageDraw.Draw(lay)
        for s, c in segs:
            dr.text((tx, cy), s, font=font, fill=hexc(c, int(255 * a)), anchor="lm", stroke_width=stroke, stroke_fill=(10, 10, 18, int(255 * sa)))
            tx += font.getlength(s)
        img.alpha_composite(lay)
img.convert("RGB").save(out_path, quality=92)
print("saved", out_path, img.size)
