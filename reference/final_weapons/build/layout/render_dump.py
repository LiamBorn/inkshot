"""wf-layout: redraws dump.lua's Studio layout dumps (real AbsolutePosition / AbsoluteSize, tints, rotations, TextBounds)
with the importer's own pictures (build/import/final/<key>.png) and FredokaOne, for when Studio isn't drawing.
  python3 render_dump.py <studio log> <out dir> [case ...]   -> <out dir>/<case>.png + .json, prints the checks"""
import json, os, re, sys
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
IMPORT = os.path.join(HERE, "..", "import")
FONT = os.path.join(HERE, "..", "..", "kit", "fonts", "FredokaOne-Regular.ttf")
UPLOADS = json.load(open(os.path.join(IMPORT, "uploads.json")))
BYID = {v.split("//")[-1]: k for k, v in UPLOADS.items()}
_pics, _fonts = {}, {}


def pic(key):
    if key not in _pics:
        _pics[key] = Image.open(os.path.join(IMPORT, "final", key + ".png")).convert("RGBA")
    return _pics[key]


def font(px):
    px = max(1, int(round(px)))
    if px not in _fonts:
        _fonts[px] = ImageFont.truetype(FONT, px)
    return _fonts[px]


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def tinted(im, color, alpha):
    r, g, b = rgb(color)
    out = im.copy()
    if (r, g, b) != (255, 255, 255):
        px = out.split()
        out = Image.merge("RGBA", (px[0].point(lambda v: v * r // 255), px[1].point(lambda v: v * g // 255),
                                   px[2].point(lambda v: v * b // 255), px[3]))
    if alpha < 0.999:
        a = out.split()[3].point(lambda v: int(v * alpha))
        out.putalpha(a)
    return out


def paste(canvas, layer, cx, cy, rot):
    if abs(rot) > 0.01:
        layer = layer.rotate(-rot, resample=Image.BICUBIC, expand=True)
    canvas.alpha_composite(layer, (int(round(cx - layer.width / 2)), int(round(cy - layer.height / 2))))


def render(d, out_png, s):
    W, H = int(round(d["w"] * s)), int(round(d["h"] * s))
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    for n in d["nodes"]:
        kind = n[0]
        if kind == "F":
            _, x, y, w, h, r, color, a, cr = n
            layer = Image.new("RGBA", (max(1, int(w * s)), max(1, int(h * s))), (0, 0, 0, 0))
            ImageDraw.Draw(layer).rounded_rectangle([0, 0, layer.width - 1, layer.height - 1], radius=cr * s, fill=rgb(color) + (int(255 * a),))
            paste(canvas, layer, (x + w / 2) * s, (y + h / 2) * s, r)
        elif kind == "I":
            _, iid, x, y, w, h, r, color, a, st = n
            key = BYID.get(str(iid))
            if key is None or w <= 0 or h <= 0:
                continue
            im = pic(key)
            tw, th = max(1, int(round(w * s))), max(1, int(round(h * s)))
            if st == "C":  # Crop: cover, centred
                k = max(tw / im.width, th / im.height)
                big = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)
                lx, ly = (big.width - tw) // 2, (big.height - th) // 2
                im2 = big.crop((lx, ly, lx + tw, ly + th))
            elif st == "F":  # Fit: contain, centred
                k = min(tw / im.width, th / im.height)
                small = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)
                im2 = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
                im2.alpha_composite(small, ((tw - small.width) // 2, (th - small.height) // 2))
            else:
                im2 = im.resize((tw, th), Image.LANCZOS)
            paste(canvas, tinted(im2, color, a), (x + w / 2) * s, (y + h / 2) * s, r)
        elif kind == "T":
            _, text, x, y, w, h, r, tbx, tby, color, a, ax, ay, sth, stc = n
            if tby <= 0:
                continue
            f = font(tby * s)
            layer = Image.new("RGBA", (max(1, int(w * s) + 8), max(1, int(h * s) + 8)), (0, 0, 0, 0))
            dr = ImageDraw.Draw(layer)
            bb = dr.textbbox((0, 0), text, font=f, stroke_width=int(round(sth * s)))
            tw2, th2 = bb[2] - bb[0], bb[3] - bb[1]
            lx = {"L": 4, "C": (layer.width - tw2) / 2, "R": layer.width - 4 - tw2}[ax] - bb[0]
            ly = {"T": 4, "C": (layer.height - th2) / 2, "B": layer.height - 4 - th2}[ay] - bb[1]
            dr.text((lx, ly), text, font=f, fill=rgb(color) + (int(255 * a),),
                    stroke_width=int(round(sth * s)), stroke_fill=rgb(stc) + (int(255 * a),))
            # Roblox measured the line at tbx wide: squeeze PIL's (wider) glyph run to that width about its anchor
            want = tbx * s + 2 * int(round(sth * s))
            if tw2 > want + 1:
                k = want / tw2
                nw = max(1, int(layer.width * k))
                squeezed = layer.resize((nw, layer.height), Image.LANCZOS)
                layer2 = Image.new("RGBA", layer.size, (0, 0, 0, 0))
                ox = {"L": int(lx * (1 - k)), "C": (layer.width - nw) // 2, "R": layer.width - nw}[ax]
                layer2.alpha_composite(squeezed, (max(0, ox), 0))
                layer = layer2
            paste(canvas, layer, (x + w / 2) * s, (y + h / 2) * s, r)
    canvas.convert("RGB").save(out_png)
    return canvas


def chunks(log):
    parts = {}
    for line in open(log, errors="replace"):
        m = re.search(r"WFLD\|([^|]+)\|(\d+)\|(\d+)\|(.*)$", line.rstrip("\n"))
        if m:
            name, i, n, body = m.group(1), int(m.group(2)), int(m.group(3)), m.group(4)
            parts.setdefault(name, {})[i] = (n, body)
    out = {}
    for name, got in parts.items():
        n = max(v[0] for v in got.values())
        if len(got) == n and all(i in got for i in range(1, n + 1)):
            out[name] = json.loads("".join(got[i][1] for i in range(1, n + 1)))
    return out


if __name__ == "__main__" and len(sys.argv) > 1 and sys.argv[1] == "--sheet":
    outdir = sys.argv[2]
    names = sorted(n[:-5] for n in os.listdir(outdir) if n.endswith(".json"))
    sheet(outdir, names, os.path.join(outdir, "contact_sheet.jpg"))
    print("sheet of", len(names))
elif __name__ == "__main__":
    log, outdir = sys.argv[1], sys.argv[2]
    want = set(sys.argv[3:])
    os.makedirs(outdir, exist_ok=True)
    for name, d in sorted(chunks(log).items()):
        if want and name not in want:
            continue
        s = min(1920 / d["w"], 1080 / d["h"]) if max(d["w"], d["h"]) > 1920 else max(1, min(1920 / d["w"], 1080 / d["h"]))
        json.dump(d, open(os.path.join(outdir, name + ".json"), "w"))
        render(d, os.path.join(outdir, name + ".png"), s)
        texts = [n for n in d["nodes"] if n[0] == "T"]
        small = min((n[8] for n in texts), default=0)
        print(f"{name}: {len(d['nodes'])} nodes, {d['w']}x{d['h']} {d['mode']} unit {d['unit']:.3f}, drawn x{s:.2f}, smallest text {small:.1f} px")


def sheet(outdir, names, out_png, cols=2, cell=(960, 560)):
    """a labelled contact sheet of the renders"""
    rows = (len(names) + cols - 1) // cols
    W, H = cols * cell[0], rows * (cell[1] + 40)
    im = Image.new("RGB", (W, H), (16, 18, 24))
    dr = ImageDraw.Draw(im)
    f = ImageFont.truetype(FONT, 22)
    for i, name in enumerate(names):
        d = json.load(open(os.path.join(outdir, name + ".json")))
        pic_ = Image.open(os.path.join(outdir, name + ".png")).convert("RGB")
        k = min(cell[0] / pic_.width, cell[1] / pic_.height)
        th = pic_.resize((int(pic_.width * k), int(pic_.height * k)), Image.LANCZOS)
        cx, cy = (i % cols) * cell[0], (i // cols) * (cell[1] + 40)
        im.paste(th, (cx + (cell[0] - th.width) // 2, cy + (cell[1] - th.height) // 2))
        label = f"{name}  ·  {d['w']} x {d['h']}  ·  {d['mode']}  ·  unit {d['unit']:.3f}" + (f"  ·  top bar {d['topbar'][0]:.0f} x {d['topbar'][1]:.0f}" if d.get("topbar") else "")
        dr.text((cx + 12, cy + cell[1] + 8), label, font=f, fill=(235, 238, 245))
    im.save(out_png, quality=88)
