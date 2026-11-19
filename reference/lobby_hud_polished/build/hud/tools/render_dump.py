"""Redraws tools/dump.lua's JSON dumps with the imported art (PIL), one PNG per case + a contact sheet.

  python3 render_dump.py <dumps dir> <out dir>

Boxes, rotations, tints and transparencies are Roblox's own (AbsolutePosition / AbsoluteSize after HudPolished laid the
real template out); pictures come from reference/lobby_hud_polished_figma_export/final (by asset id, uploads.json);
texts are drawn with Roblox's font files. Overlays: the TV title-safe area (yellow) and the invisible TouchHit frames
(magenta). Prints a check per case: boxes off the screen, touch targets under 44 pt.
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "../../.."))  # reference/lobby_hud_polished
EXPORT = os.path.normpath(os.path.join(ROOT, "../lobby_hud_polished_figma_export"))
FONTS = os.path.join(ROOT, "kit/fonts")
BG = os.path.join(ROOT, "preview/art/bg/lobby_fixed.jpg")

ids = json.load(open(os.path.join(EXPORT, "uploads.json")))
BY_ID = {v: k for k, v in ids.items()}
_cache = {}


def art(asset):
    key = BY_ID.get(asset)
    if key is None:
        return None
    if key not in _cache:
        path = os.path.join(EXPORT, "final", key + ".png")
        _cache[key] = Image.open(path).convert("RGBA") if os.path.exists(path) else None
    return _cache[key]


def font(family, size):
    name = "Montserrat-Black.ttf" if "Montserrat" in (family or "") else "FredokaOne-Regular.ttf"
    return ImageFont.truetype(os.path.join(FONTS, name), max(1, int(round(size))))


def tint(img, rgb, alpha):
    r, g, b, a = img.split()
    r = r.point(lambda v: v * rgb[0] // 255)
    g = g.point(lambda v: v * rgb[1] // 255)
    b = b.point(lambda v: v * rgb[2] // 255)
    a = a.point(lambda v: int(v * alpha))
    return Image.merge("RGBA", (r, g, b, a))


def paste(canvas, tile, cx, cy, rot):
    if abs(rot) > 0.01:
        tile = tile.rotate(-rot, resample=Image.BICUBIC, expand=True)
    canvas.alpha_composite(tile, (int(round(cx - tile.width / 2)), int(round(cy - tile.height / 2))))


def draw_case(d, out_path):
    W, H = int(d["w"]), int(d["h"])
    bg = Image.open(BG).convert("RGBA")
    scale = max(W / bg.width, H / bg.height)
    bg = bg.resize((int(bg.width * scale) + 1, int(bg.height * scale) + 1), Image.BICUBIC)
    canvas = bg.crop(((bg.width - W) // 2, (bg.height - H) // 2, (bg.width - W) // 2 + W, (bg.height - H) // 2 + H))
    issues = []
    hits = []
    for e in sorted(d["nodes"], key=lambda n: n["o"]):
        x, y, w, h = e["x"], e["y"], e["w"], e["h"]
        if w < 0.5 or h < 0.5:
            continue
        cx, cy = x + w / 2, y + h / 2
        rot = e.get("r", 0) or 0
        if e["n"] == "TouchHit":
            hits.append(e)
            continue
        layer = Image.new("RGBA", (max(1, int(math.ceil(w))), max(1, int(math.ceil(h)))), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        radius = min(e.get("cr", 0) or 0, min(w, h) / 2)
        if e["bt"] < 0.999:
            a = 1 - e["bt"]
            if "gr" in e and e["gr"][0] in (90, -270):  # a vertical transparency gradient (the scrim)
                pts = e["gr"][1]
                for row in range(layer.height):
                    u = row / max(1, layer.height - 1)
                    v = pts[-1][1]
                    for (t0, v0), (t1, v1) in zip(pts, pts[1:]):
                        if t0 <= u <= t1:
                            v = v0 + (v1 - v0) * ((u - t0) / max(1e-6, t1 - t0))
                            break
                    ld.line([(0, row), (layer.width, row)], fill=tuple(e["bg"]) + (int(255 * a * (1 - v)),))
            else:
                ld.rounded_rectangle([0, 0, layer.width - 1, layer.height - 1], radius=radius, fill=tuple(e["bg"]) + (int(255 * a),))
        if "st" in e and e["st"][1] < 0.999 and "t" not in e:
            col, t, th = e["st"]
            ld.rounded_rectangle([0, 0, layer.width - 1, layer.height - 1], radius=radius, outline=tuple(col) + (int(255 * (1 - t)),), width=max(1, int(round(th))))
        if e.get("i") and e.get("it", 1) < 0.999:
            img = art(e["i"])
            if img is not None:
                mode = e.get("sc", "Stretch")
                if mode == "Fit":
                    k = min(w / img.width, h / img.height)
                    tile = img.resize((max(1, int(img.width * k)), max(1, int(img.height * k))), Image.LANCZOS)
                elif mode == "Crop":
                    k = max(w / img.width, h / img.height)
                    big = img.resize((max(1, int(img.width * k)), max(1, int(img.height * k))), Image.LANCZOS)
                    tile = big.crop(((big.width - layer.width) // 2, (big.height - layer.height) // 2, (big.width - layer.width) // 2 + layer.width, (big.height - layer.height) // 2 + layer.height))
                else:
                    tile = img.resize((layer.width, layer.height), Image.LANCZOS)
                tile = tint(tile, e["ic"], 1 - e["it"])
                layer.alpha_composite(tile, ((layer.width - tile.width) // 2, (layer.height - tile.height) // 2))
        if e.get("t") and e.get("tt", 1) < 0.999:
            size = max(1, e["tb"][1] * 0.86)
            f = font(e.get("f"), size)
            text = e["t"]
            tw = ld.textlength(text, font=f)
            tx = 0 if e["ax"] == "Left" else (layer.width - tw if e["ax"] == "Right" else (layer.width - tw) / 2)
            ty = (layer.height - size * 1.18) / 2
            stroke = 0
            stroke_fill = None
            if "ts" in e and e["ts"][1] < 0.999:
                stroke = max(1, int(round(e["ts"][2])))
                stroke_fill = tuple(e["ts"][0]) + (int(255 * (1 - e["ts"][1])),)
            ld.text((tx, ty), text, font=f, fill=tuple(e["tc"]) + (int(255 * (1 - e["tt"])),), stroke_width=stroke, stroke_fill=stroke_fill)
        paste(canvas, layer, cx, cy, rot)
        if e.get("btn") and (x < -0.5 or y < -0.5 or x + w > W + 0.5 or y + h > H + 0.5):
            issues.append("off screen: " + e["p"])
    ov = ImageDraw.Draw(canvas)
    if d.get("safe"):
        s = d["safe"]
        ov.rectangle([W * s, H * s, W * (1 - s), H * (1 - s)], outline=(255, 214, 64, 255), width=2)
    for e in hits:
        ov.rectangle([e["x"], e["y"], e["x"] + e["w"], e["y"] + e["h"]], outline=(255, 64, 200, 255), width=1)
        if min(e["w"], e["h"]) < 43.5:
            issues.append("touch under 44: %s %.0fx%.0f" % (e["p"], e["w"], e["h"]))
    canvas.convert("RGB").save(out_path, quality=92)
    return issues


def main():
    dumps, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    tiles = []
    for name in sorted(os.listdir(dumps)):
        if not name.endswith(".json"):
            continue
        d = json.load(open(os.path.join(dumps, name)))
        path = os.path.join(out, name.replace(".json", ".jpg"))
        issues = draw_case(d, path)
        print("%s: %s %dx%d k=%.2f factor=%.3f, %d nodes, %s" % (d["name"], d["device"], d["w"], d["h"], d["uiscale"], d["factor"], len(d["nodes"]), "OK" if not issues else "; ".join(issues)))
        tiles.append((d["name"], Image.open(path)))
    # contact sheet: 2 columns, each 940 px wide
    col_w = 940
    rows = []
    for i in range(0, len(tiles), 2):
        pair = tiles[i:i + 2]
        imgs = [t[1].resize((col_w, int(t[1].height * col_w / t[1].width)), Image.LANCZOS) for t in pair]
        rows.append((pair, imgs, max(im.height for im in imgs) + 34))
    sheet = Image.new("RGB", (col_w * 2 + 30, sum(r[2] for r in rows) + 10), (24, 24, 30))
    sd = ImageDraw.Draw(sheet)
    label = ImageFont.truetype(os.path.join(FONTS, "BuilderSans-Bold.otf"), 22)
    y = 10
    for pair, imgs, hgt in rows:
        for j, ((name, _), im) in enumerate(zip(pair, imgs)):
            x = 10 + j * (col_w + 10)
            sd.text((x, y), name, font=label, fill=(230, 230, 240))
            sheet.paste(im, (x, y + 28))
        y += hgt
    sheet.save(os.path.join(out, "sheet.jpg"), quality=90)
    print("sheet", os.path.join(out, "sheet.jpg"))


if __name__ == "__main__":
    main()
