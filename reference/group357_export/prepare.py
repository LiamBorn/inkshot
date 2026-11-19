"""Group 357: final pieces + plan from the planner output.

- fill-mode pictures (an image fill, element size != sheet slot) are cut to the node's exact rectangle
  (the slot has a 1 design-px margin, which made small icons ~6 % too small);
- "Shade" is just Droplet 4 in a mostly empty frame: cut to the droplet, renamed Droplet4;
- exact and near-identical pieces (same size, mean |diff| < 0.5 of 255) share one file;
- pieces that match an existing upload of Group 367 (gem, coin, + glyph) reuse its asset id;
- one-glyph card numbers get a box wide enough for two digits.
Writes plan.lua, final/ (unique PNGs), pieces.json.
"""
import hashlib, json, os, re
from PIL import Image, ImageChops, ImageStat

S = 2  # sheet export scale
sheet = Image.open("sheet.png").convert("RGBA")
rects = {}
for entry in open("rects.txt").read().strip().split(";"):
    k, x, y, w, h = entry.split()
    rects[k] = tuple(float(v) for v in (x, y, w, h))
lines = [l.rstrip(",\n") for l in open("plan_raw.lua") if l.strip()]

def field(line, name):
    m = re.search(r"[{,]" + name + r"=(\"[^\"]*\"|[-\d.]+)", line)
    return None if m is None else m.group(1).strip('"')

def setf(line, name, value):
    return re.sub(r"([{,]" + name + r"=)(\"[^\"]*\"|[-\d.]+)", lambda m: m.group(1) + value, line, count=1)

def crop(box):
    piece = sheet.crop(tuple(round(v) for v in box))
    if piece.width > 1024 or piece.height > 1024:
        k = 1024 / max(piece.width, piece.height)
        piece = piece.resize((max(1, round(piece.width * k)), max(1, round(piece.height * k))), Image.LANCZOS)
    return piece

pieces, out = {}, []
for line in lines:
    img = field(line, "img")
    if img is None:
        out.append(line)
        continue
    x, y, rw, rh = rects[img]
    w, h = float(field(line, "w")), float(field(line, "h"))
    if abs(w - rw) > 0.05 or abs(h - rh) > 0.05:  # fill picture: the node sits 1 px into its slot
        box = ((x + 1) * S, (y + 1) * S, (x + 1 + w) * S, (y + 1 + h) * S)
    else:
        box = (x * S, y * S, (x + rw) * S, (y + rh) * S)
    piece = crop(box)
    if field(line, "n") == "Shade":  # only Droplet 4 is drawn in it
        l, t, r, b = piece.getchannel("A").getbbox()
        l, t, r, b = max(l - 2, 0), max(t - 2, 0), min(r + 2, piece.width), min(b + 2, piece.height)
        cx, cy = float(field(line, "cx")), float(field(line, "cy"))
        x0, y0 = cx - w / 2, cy - h / 2
        piece = piece.crop((l, t, r, b))
        nw, nh = (r - l) / S, (b - t) / S
        line = setf(line, "n", '"Droplet4"')
        line = setf(setf(line, "cx", str(round(x0 + l / S + nw / 2, 1))), "cy", str(round(y0 + t / S + nh / 2, 1)))
        line = setf(setf(line, "w", str(nw)), "h", str(nh))
    pieces[img] = piece
    out.append(line)

# one-glyph numbers: a box for two digits
for i, line in enumerate(out):
    if field(line, "k") == "T" and field(line, "n") == "Number":
        ts = float(field(line, "ts"))
        out[i] = setf(line, "w", str(round(ts * 1.2, 1)))

# exact, then near-identical pieces share a file
def diff(a, b):
    if a.size != b.size:
        return 999
    return sum(ImageStat.Stat(ImageChops.difference(a, b)).mean) / 4

files, owner = [], {}
for key in sorted(pieces, key=lambda k: int(k[1:])):
    p = pieces[key]
    match = next((f for f in files if diff(pieces[f], p) < 0.5), None)
    if match:
        owner[key] = match
    else:
        files.append(key)
        owner[key] = key

# earlier uploads of the same art (Group 367 currency bars)
reuse = {}
prior = json.load(open("../group367_export/layers.json"))
for key in files:
    for name, info in prior.items():
        other = Image.open(os.path.join("../group367_export", info["file"])).convert("RGBA")
        if diff(pieces[key], other) < 1.0:
            reuse[key] = (name, info["asset"], round(diff(pieces[key], other), 3))
            break

os.makedirs("final", exist_ok=True)
for f in os.listdir("final"):
    os.remove(os.path.join("final", f))
for key in files:
    if key not in reuse:
        pieces[key].save(os.path.join("final", key + ".png"))
open("plan.lua", "w").write("{\n" + ",\n".join(out) + "\n}\n")
info = {k: {"file": owner[k] + ".png", "px": list(pieces[k].size)} for k in pieces}
json.dump({"owner": owner, "reuse": {k: v[1] for k, v in reuse.items()}, "pieces": info}, open("pieces.json", "w"), indent=1)
print(len(pieces), "pictures ->", len(files), "unique;", len(reuse), "reused from 367:", reuse)
print("uploads:", len(files) - len(reuse), "->", sorted(os.listdir("final"), key=lambda s: int(s[1:-4])))
groups = {}
for k, v in owner.items():
    groups.setdefault(v, []).append(k)
print("shared:", {k: v for k, v in groups.items() if len(v) > 1})
