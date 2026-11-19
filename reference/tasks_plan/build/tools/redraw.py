"""TASKS build (2026-11-19): repaint the TASKS preview from Studio's log while the Mac is locked (Studio draws nothing).

  python3 tools/redraw.py [tag ...]      (from reference/tasks_plan/build)

Reads the newest Studio log's TKDUMP lines (tools/dump_preview.lua: every visible part of StarterGui.TasksPreview with its
absolute box, picture, colours, gradient, stroke, text) and paints them with the uploaded pictures (art/final + assets.json),
the game's item pictures from the plan's preview, and Roblox's own Luckiest Guy. The square overlay is the frame's own
export (it equals the tiled checker the template draws). Writes captures/redraw_<tag>.png at 1920 px wide.
"""
import glob
import json
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
BUILD = os.path.dirname(HERE)
ART = os.path.join(BUILD, "art")
PREVIEW = os.path.join(BUILD, "..", "preview", "art")
FONT = os.path.join(BUILD, "..", "kit", "fonts", "LuckiestGuy-Regular.ttf")
ASC = 1440 / 2048

ids = {}
for key, asset in json.load(open(os.path.join(ART, "assets.json"))).items():
    f = os.path.join(ART, "final", key + ".png")
    if os.path.exists(f):
        ids[asset.split("//")[1]] = f
ids["93848657319439"] = os.path.join(PREVIEW, "items", "icon_coin.png")
ids["79625077946047"] = os.path.join(PREVIEW, "items", "icon_gem.png")
ids["101572024976062"] = os.path.join(PREVIEW, "items", "item_xp.png")
ids["76431255525009"] = os.path.join(PREVIEW, "items", "item_coin.png")
ids["135136708363230"] = os.path.join(PREVIEW, "items", "item_reroll.png")
ids["103799298909626"] = os.path.join(PREVIEW, "items", "item_street.png")
ids["84947905280829"] = os.path.join(PREVIEW, "items", "crate_koi.png")
OVERLAY = os.path.join(PREVIEW, "figma1x", "overlay.png")
WORLD = os.path.join(BUILD, "..", "preview", "art", "lobby", "newlobby_rest.jpg")

log = sorted(glob.glob(os.path.expanduser("~/Library/Logs/Roblox/*Studio*_last.log")), key=os.path.getmtime)[-1]
chunks, ends = {}, {}
for line in open(log, "rb"):  # bytes: a chunk may split a UTF-8 character (Luau cuts by bytes)
    m = re.search(rb"TKDUMP (\S+) (\d+) (.*)$", line.rstrip(b"\r\n"))
    if m:
        chunks.setdefault(m.group(1).decode(), {})[int(m.group(2))] = m.group(3)
    m = re.search(rb"TKDUMP_END (\S+) (\d+) (\d+)", line)
    if m:
        ends[m.group(1).decode()] = (int(m.group(2)), int(m.group(3)))
want = sys.argv[1:] or sorted(ends)
os.makedirs(os.path.join(BUILD, "captures"), exist_ok=True)
_pics = {}


def pic(asset):
    f = ids.get(asset)
    if f is None:
        return None
    if f not in _pics:
        _pics[f] = Image.open(f).convert("RGBA")
    return _pics[f]


def gradient_rgba(e, w, h):
    """the UIGradient as an RGBA multiplier (colour, alpha) over a w x h box"""
    g = e["gr"]
    rot = g["r"] % 360
    if abs(rot - 90) < 1 or abs(rot - 270) < 1:
        u = np.linspace(0, 1, h)[:, None] * np.ones((1, w))
        if abs(rot - 270) < 1:
            u = 1 - u
    else:
        u = np.ones((h, 1)) * np.linspace(0, 1, w)[None, :]
        if abs(rot - 180) < 1:
            u = 1 - u
    u = np.clip(u - g["o"][0] if abs(rot) < 1 else u, 0, 1)
    ct = [k[0] for k in g["c"]]
    rgb = np.stack([np.interp(u, ct, [k[1][i] for k in g["c"]]) for i in range(3)], -1)
    tt = [k[0] for k in g["t"]]
    alpha = 1 - np.interp(u, tt, [k[1] for k in g["t"]])
    return rgb, alpha


def draw_text(canvas, e, K):
    fs = e["ts"] * K
    x, y, w, h = e["x"] * K, e["y"] * K, e["w"] * K, e["h"] * K
    base = y + (h - fs) / 2 + ASC * fs
    parts = []
    text = e["t"]
    if e.get("rich"):
        for m in re.finditer(r'<font size="(\d+)">(.*?)</font>|([^<]+)', text):
            if m.group(1):
                parts.append((m.group(2), fs * 0.72))  # TasksLayout.amount: the x at 72 % of the digits
            elif m.group(3):
                parts.append((m.group(3), fs))
    else:
        parts.append((text, fs))
    fonts = [ImageFont.truetype(FONT, max(4, int(round(s)))) for _, s in parts]
    total = sum(f.getlength(t) for (t, _), f in zip(parts, fonts))
    ax = e.get("ax", "C")
    x0 = x if ax == "L" else (x + w - total if ax == "R" else x + (w - total) / 2)
    alpha = int(255 * (1 - e.get("tT", 0)))
    st = e.get("st") if e.get("st") and e["st"][3] == "Contextual" else None
    stroke = int(round(st[0] * K)) if st else 0
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx = x0
    for (t, _), f in zip(parts, fonts):
        if stroke:
            sa = int(255 * (1 - st[2]) * (1 - e.get("tT", 0)))
            d.text((cx, base), t, font=f, anchor="ls", fill=tuple(st[1]) + (sa,), stroke_width=stroke, stroke_fill=tuple(st[1]) + (sa,))
        d.text((cx, base), t, font=f, anchor="ls", fill=tuple(e["tc"]) + (alpha,))
        cx += f.getlength(t)
    return layer


for tag in want:
    if tag not in chunks or tag not in ends:
        print("no dump", tag)
        continue
    n, nbytes = ends[tag]
    raw = b"".join(chunks[tag][i] for i in range(1, n + 1))
    if len(raw) != nbytes:
        print("dump", tag, "incomplete:", len(raw), "of", nbytes)
        continue
    dump = json.loads(raw.decode("utf-8"))
    W, H = dump["size"]
    K = 1920 / W
    CW, CH = int(round(W * K)), int(round(H * K))
    canvas = Image.open(WORLD).convert("RGBA").resize((CW, CH)).filter(ImageFilter.GaussianBlur(12 * CH / 1080)) if os.path.exists(WORLD) else Image.new("RGBA", (CW, CH), (60, 70, 90, 255))
    for e in dump["items"]:
        w, h = max(1, int(round(e["w"] * K))), max(1, int(round(e["h"] * K)))
        layer = None
        if e["n"] == "Squares":
            ov = Image.open(OVERLAY).convert("RGBA")
            sc = max(CW / 1920, CH / 1080)
            ov = ov.resize((int(1920 * sc), int(1080 * sc)))
            a = np.asarray(ov).astype(float)
            a[..., 3] *= 1 - e.get("imgT", 0)
            full = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
            full.paste(Image.fromarray(a.astype(np.uint8)), ((CW - ov.size[0]) // 2, (CH - ov.size[1]) // 2))
            canvas = Image.alpha_composite(canvas, full)
            continue
        box = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        drew = False
        if e.get("bg") is not None and e.get("bgT", 1) < 1:
            fill = np.zeros((h, w, 4))
            fill[..., :3] = e["bg"]
            fill[..., 3] = 255 * (1 - e["bgT"])
            if e.get("gr"):
                rgb, al = gradient_rgba(e, w, h)
                fill[..., :3] = fill[..., :3] * rgb / 255
                fill[..., 3] *= al
            b2 = Image.fromarray(fill.clip(0, 255).astype(np.uint8))
            if e.get("cr"):
                rad = int(e["cr"][0] * min(w, h) + e["cr"][1] * K)
                mask = Image.new("L", (w, h), 0)
                ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=rad, fill=255)
                b2.putalpha(Image.fromarray((np.asarray(b2)[..., 3] * (np.asarray(mask) / 255)).astype(np.uint8)))
            box = Image.alpha_composite(box, b2)
            drew = True
        if e.get("st") and e["st"][3] == "Border":
            t = max(1, int(round(e["st"][0] * K)))
            d = ImageDraw.Draw(box)
            rad = int(e["cr"][0] * min(w, h) + e["cr"][1] * K) if e.get("cr") else 0
            col = tuple(e["st"][1]) + (int(255 * (1 - e["st"][2])),)
            big = Image.new("RGBA", (w + 2 * t, h + 2 * t), (0, 0, 0, 0))
            ImageDraw.Draw(big).rounded_rectangle((0, 0, w + 2 * t - 1, h + 2 * t - 1), radius=rad + t, outline=col, width=t)
            layer = big
            drew = True
        if e.get("img"):
            p = pic(e["img"])
            if p is None:
                print(tag, "no local picture for", e["n"], e["img"])
            else:
                if e.get("fit"):
                    s = min(w / p.size[0], h / p.size[1])
                    q = p.resize((max(1, int(p.size[0] * s)), max(1, int(p.size[1] * s))), Image.LANCZOS)
                    b3 = Image.new("RGBA", (w, h), (0, 0, 0, 0))
                    b3.paste(q, ((w - q.size[0]) // 2, (h - q.size[1]) // 2))
                else:
                    b3 = p.resize((w, h), Image.LANCZOS)
                arr = np.asarray(b3).astype(float)
                arr[..., :3] *= np.array(e["tint"]) / 255
                if e.get("gr") and e["n"] != "Shine":
                    rgb, al = gradient_rgba(e, w, h)
                    arr[..., :3] *= rgb / 255
                    arr[..., 3] *= al
                arr[..., 3] *= 1 - e.get("imgT", 0)
                box = Image.alpha_composite(box, Image.fromarray(arr.clip(0, 255).astype(np.uint8)))
                drew = True
        full = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
        if drew:
            full.paste(box, (int(round(e["x"] * K)), int(round(e["y"] * K))), box)
            if layer is not None:
                t = (layer.size[0] - w) // 2
                full.alpha_composite(layer, (int(round(e["x"] * K)) - t, int(round(e["y"] * K)) - t))
        if e.get("t"):
            full = Image.alpha_composite(full, draw_text(canvas, e, K))
        if e.get("c"):
            c = e["c"]
            if c[2] <= c[0] or c[3] <= c[1]:
                continue  # clipped away entirely
            mask = Image.new("L", (CW, CH), 0)
            ImageDraw.Draw(mask).rectangle((c[0] * K, c[1] * K, c[2] * K - 1, c[3] * K - 1), fill=255)
            arr = np.asarray(full).astype(float)
            arr[..., 3] *= np.asarray(mask) / 255
            full = Image.fromarray(arr.astype(np.uint8))
        canvas = Image.alpha_composite(canvas, full)
    out = os.path.join(BUILD, "captures", "redraw_%s.png" % tag)
    canvas.convert("RGB").save(out)
    print("wrote", out, canvas.size, len(dump["items"]), "items")
