"""Redraws tools/dump_bar.lua's JSON (the Matching Bar laid out in Studio without drawing) with the real pictures and
Roblox's FredokaOne, so the layout can be checked while Studio isn't drawing (lhp-matchbar, 2026-11-02).

  python3 tools/render_bar.py                      every dumps/*.json -> captures/dump_<scene>.png + captures/dump_sheet.png
  python3 tools/render_bar.py pc_search pc_found   only these scenes

Siblings draw by ZIndex (ZIndexBehavior Sibling), children over parents, the ink layer (BarInkFx) over the screen.
Text: TextSize is Roblox's line height (FredokaOne's ascent + descent), drawn at TextSize x the UIScale chain; a UIStroke
is centred on the letter edge in Roblox, so its outer half shows around an opaque fill (drawn as a PIL stroke of
thickness / 2). The avatar thumbnail (rbxthumb) is a grey placeholder bust here (no network).
"""
import glob
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
BUILD = os.path.normpath(os.path.join(HERE, ".."))
REF = os.path.normpath(os.path.join(BUILD, "..", "..", ".."))
EXPORT = os.path.join(REF, "matching_bar_figma_export")
FONT = os.path.join(REF, "lobby_hud_polished", "kit", "fonts", "FredokaOne-Regular.ttf")
BG = os.path.join(REF, "lobby_hud_polished", "preview", "art", "bg", "lobby_fixed.jpg")
OUT = os.path.join(BUILD, "captures")
IMAGES = {
    "rbxassetid://93371108530550": os.path.join(EXPORT, "final", "R1.png"),
    "rbxassetid://102627835687412": os.path.join(EXPORT, "final", "R2.png"),
    "rbxassetid://105800431744341": os.path.join(EXPORT, "final", "R3.png"),
    "rbxassetid://135703369063001": os.path.join(EXPORT, "final", "R4.png"),
    "rbxassetid://103429325022173": os.path.join(EXPORT, "final", "R5.png"),
    "rbxassetid://132470378866296": os.path.join(EXPORT, "extras", "card_shape.png"),
    "rbxassetid://74700706673680": os.path.join(EXPORT, "extras", "cancel_lime.png"),
    "rbxassetid://98172893634937": os.path.join(EXPORT, "extras", "check.png"),
    "rbxassetid://113176741583193": os.path.join(BUILD, "art", "ring_land.png"),
    "rbxassetid://107156430925665": os.path.join(BUILD, "art", "ring_found.png"),
    "rbxassetid://85315381444017": os.path.join(BUILD, "art", "ring_cancel.png"),
}
_cache = {}


def picture(image_id):
    if image_id in _cache:
        return _cache[image_id]
    path = IMAGES.get(image_id)
    if path is not None:
        im = Image.open(path).convert("RGBA")
    elif image_id.startswith("rbxthumb://"):
        im = placeholder_bust()
    else:
        im = None
    _cache[image_id] = im
    return im


def placeholder_bust():
    S = 420
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([S * 0.30, S * 0.08, S * 0.70, S * 0.52], fill=(205, 208, 214, 255), outline=(60, 60, 66, 255), width=6)
    d.rounded_rectangle([S * 0.12, S * 0.50, S * 0.88, S * 1.10], radius=int(S * 0.2), fill=(150, 154, 166, 255), outline=(60, 60, 66, 255), width=6)
    d.ellipse([S * 0.40, S * 0.24, S * 0.46, S * 0.30], fill=(40, 40, 40, 255))
    d.ellipse([S * 0.54, S * 0.24, S * 0.60, S * 0.30], fill=(40, 40, 40, 255))
    return im


LINE = None


def line_ratio():
    global LINE
    if LINE is None:
        f = ImageFont.truetype(FONT, 1000)
        a, d = f.getmetrics()
        LINE = (a + d) / 1000.0
    return LINE


def tinted(im, color, alpha):
    r, g, b = [c / 255.0 for c in color]
    px = im.copy()
    if (r, g, b) != (1.0, 1.0, 1.0):
        ch = px.split()
        px = Image.merge("RGBA", (ch[0].point(lambda v: v * r), ch[1].point(lambda v: v * g), ch[2].point(lambda v: v * b), ch[3]))
    if alpha < 1:
        a = px.getchannel("A").point(lambda v: v * alpha)
        px.putalpha(a)
    return px


def gradient_alpha(im, gr):
    """A UIGradient's transparency on a picture (rotation 90: top -> bottom)."""
    import numpy as np
    rot, keys = gr
    if abs(rot - 90) > 1:
        return im
    w, h = im.size
    ts = np.linspace(0, 1, h)
    vals = np.interp(ts, [k[0] for k in keys], [k[1] for k in keys])
    a = np.asarray(im.getchannel("A"), dtype=np.float32) * (1 - vals)[:, None]
    out = im.copy()
    out.putalpha(Image.fromarray(a.clip(0, 255).astype(np.uint8)))
    return out


def paste(canvas, tile, x, y, rot):
    """Composites a tile at (x, y) (negative positions clip), turned `rot` degrees clockwise about its centre."""
    if tile is None or tile.width < 1 or tile.height < 1:
        return
    if abs(rot) > 0.01:
        cx, cy = x + tile.width / 2, y + tile.height / 2
        tile = tile.rotate(-rot, resample=Image.BICUBIC, expand=True)
        x, y = cx - tile.width / 2, cy - tile.height / 2
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    layer.paste(tile, (int(round(x)), int(round(y))))
    canvas.alpha_composite(layer)


def draw_node(canvas, e):
    x, y, w, h = e["x"], e["y"], e["w"], e["h"]
    if w <= 0.5 or h <= 0.5:
        return
    k = e.get("k", 1)
    # a frame's own fill (the hover disc, droplets: round when UICorner is 0.5 of the size)
    if e.get("bt", 1) < 1:
        tile = Image.new("RGBA", (max(1, int(round(w))), max(1, int(round(h)))), (0, 0, 0, 0))
        d = ImageDraw.Draw(tile)
        fill = tuple(e["bg"]) + (int(255 * (1 - e["bt"])),)
        cr = e.get("cr")
        if cr and cr[0] >= 0.5:
            d.ellipse([0, 0, tile.width - 1, tile.height - 1], fill=fill)
        else:
            d.rectangle([0, 0, tile.width, tile.height], fill=fill)
        paste(canvas, tile, x, y, e.get("r", 0))
    if e.get("i") and e.get("it", 1) < 1:
        src = picture(e["i"])
        if src is not None:
            tile = src.resize((max(1, int(round(w))), max(1, int(round(h)))), Image.LANCZOS)
            if e["i"].startswith("rbxthumb://"):
                # ScaleType Fit: the square bust centred in its box
                side = int(round(min(w, h)))
                bust = src.resize((side, side), Image.LANCZOS)
                tile = Image.new("RGBA", (int(round(w)), int(round(h))), (0, 0, 0, 0))
                tile.alpha_composite(bust, ((tile.width - side) // 2, (tile.height - side) // 2))
            tile = tinted(tile, e.get("ic", [255, 255, 255]), 1 - e.get("it", 0))
            if e.get("gr"):
                tile = gradient_alpha(tile, e["gr"])
            paste(canvas, tile, x, y, e.get("r", 0))
    if e.get("t") and e.get("tt", 1) < 1:
        size = e["ts"] * k
        em = max(1, int(round(size / line_ratio())))
        font = ImageFont.truetype(FONT, em)
        alpha = int(255 * (1 - e["tt"]))
        fill = tuple(e["tc"]) + (alpha,)
        stroke = 0
        stroke_fill = None
        if e.get("st") and e["st"][1] < 1:
            stroke = max(1, int(round(e["st"][2] * k / 2)))
            stroke_fill = tuple(e["st"][0]) + (int(255 * (1 - e["st"][1])),)
        pad = stroke + 4
        tile = Image.new("RGBA", (int(round(w)) + 2 * pad + 400, int(round(h)) + 2 * pad), (0, 0, 0, 0))
        d = ImageDraw.Draw(tile)
        ax = e.get("ax", "Center")
        if ax == "Left":
            tx, anchor = pad, "lm"
        elif ax == "Right":
            tx, anchor = pad + w, "rm"
        else:
            tx, anchor = pad + w / 2, "mm"
        d.text((tx, pad + h / 2), e["t"], font=font, fill=fill, anchor=anchor, stroke_width=stroke, stroke_fill=stroke_fill)
        paste(canvas, tile, x - pad, y - pad, 0)


def render(dump):
    W, H = dump["w"], dump["h"]
    bg = Image.open(BG).convert("RGBA")
    scale = max(W / bg.width, H / bg.height)
    bg = bg.resize((int(bg.width * scale + 1), int(bg.height * scale + 1)), Image.LANCZOS)
    canvas = bg.crop(((bg.width - W) // 2, (bg.height - H) // 2, (bg.width - W) // 2 + W, (bg.height - H) // 2 + H))
    nodes = dump["nodes"]
    children = {}
    for i, e in enumerate(nodes):
        parent = e["path"].rsplit(".", 1)[0] if "." in e["path"] else ""
        if e["path"].startswith("Fx.") and e["path"].count(".") == 1:
            parent = "Fx"
        e["_i"] = i
        children.setdefault(parent, []).append(e)

    def walk(parent):
        for e in sorted(children.get(parent, []), key=lambda n: (n["z"], n["_i"])):
            draw_node(canvas, e)
            walk(e["path"])

    walk("")
    walk("Fx")
    return canvas


def bar_box(dump):
    for e in dump["nodes"]:
        if e["path"] == "Bar":
            return e["x"], e["y"], e["w"], e["h"]
    return 0, 0, dump["w"], dump["h"]


def main():
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[1:]
    files = sorted(glob.glob(os.path.join(BUILD, "dumps", "*.json")))
    tiles = []
    for f in files:
        name = os.path.splitext(os.path.basename(f))[0]
        if names and name not in names:
            continue
        dump = json.load(open(f))
        img = render(dump)
        img.convert("RGB").save(os.path.join(OUT, "dump_%s.png" % name))
        bx, by, bw, bh = bar_box(dump)
        mx = bw * 0.18
        crop = img.crop((int(max(0, bx - mx)), 0, int(min(dump["w"], bx + bw + mx)), int(min(dump["h"], by + bh * 1.25 + 20))))
        tiles.append((name, dump, crop))
        print("%-16s %4dx%-4d %-6s top %6.1f drawn %.3f -> captures/dump_%s.png" % (name, dump["w"], dump["h"], dump.get("device"), dump.get("top") or -1, dump.get("drawn") or -1, name))
    if not tiles:
        return
    # the sheet: every crop at 300 px tall, labelled
    T = 300
    rows = []
    for name, dump, crop in tiles:
        s = T / crop.height
        c = crop.resize((max(1, int(crop.width * s)), T), Image.LANCZOS)
        lab = Image.new("RGBA", (c.width, 30), (16, 16, 20, 255))
        ImageDraw.Draw(lab).text((8, 6), "%s  %dx%d %s  drawn %.2f" % (name, dump["w"], dump["h"], dump.get("device"), dump.get("drawn") or 0), fill=(235, 235, 240, 255), font=ImageFont.truetype(FONT, 16))
        cell = Image.new("RGBA", (c.width, T + 30), (0, 0, 0, 255))
        cell.paste(lab, (0, 0))
        cell.paste(c, (0, 30))
        rows.append(cell)
    cols = 3
    cw = max(c.width for c in rows)
    sheet = Image.new("RGB", (cols * (cw + 10) + 10, ((len(rows) + cols - 1) // cols) * (T + 40) + 10), (30, 30, 34))
    for i, c in enumerate(rows):
        sheet.paste(c.convert("RGB"), (10 + (i % cols) * (cw + 10), 10 + (i // cols) * (T + 40)))
    sheet.save(os.path.join(OUT, "dump_sheet.png"))
    print("sheet -> captures/dump_sheet.png", sheet.size)


if __name__ == "__main__":
    main()
