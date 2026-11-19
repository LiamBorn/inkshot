"""Group 364: final pieces + plan from the planner output (the planner now cuts image fills to their node).

- one-glyph labels get a box wide enough for two digits;
- exact and near-identical pieces (same size, mean |diff| < 0.5 of 255) share one file;
- pieces that match an earlier upload (Group 357's final pieces, Group 367's layers) reuse its asset id.
Writes plan.lua, final/ (unique PNGs to upload), pieces.json.
"""
import json, os, re
from PIL import Image, ImageChops, ImageStat

S = 2
sheet = Image.open("sheet.png").convert("RGBA")
rects = {}
for entry in open("rects.txt").read().strip().split(";"):
    k, x, y, w, h = entry.split()
    rects[k] = tuple(float(v) for v in (x, y, w, h))
lines = [l.rstrip(",\n") for l in open("plan_raw.lua", encoding="utf-8") if l.strip()]

def field(line, name):
    m = re.search(r"[{,]" + name + r"=(\"[^\"]*\"|[-\d.]+)", line)
    return None if m is None else m.group(1).strip('"')

def setf(line, name, value):
    return re.sub(r"([{,]" + name + r"=)(\"[^\"]*\"|[-\d.]+)", lambda m: m.group(1) + value, line, count=1)

pieces = {}
for key, (x, y, w, h) in rects.items():
    piece = sheet.crop(tuple(round(v) for v in (x * S, y * S, (x + w) * S, (y + h) * S)))
    if piece.width > 1024 or piece.height > 1024:
        k = 1024 / max(piece.width, piece.height)
        piece = piece.resize((max(1, round(piece.width * k)), max(1, round(piece.height * k))), Image.LANCZOS)
    pieces[key] = piece

out = []
for line in lines:
    if field(line, "k") == "T":
        ts, w = float(field(line, "ts")), float(field(line, "w"))
        if w < ts * 1.2:
            line = setf(line, "w", str(round(ts * 1.2, 1)))
    out.append(line)

def diff(a, b):
    if a.size != b.size:
        return 999
    return sum(ImageStat.Stat(ImageChops.difference(a, b)).mean) / 4

files, owner = [], {}
for key in sorted(pieces, key=lambda k: int(k[1:])):
    match = next((f for f in files if diff(pieces[f], pieces[key]) < 0.5), None)
    owner[key] = match or key
    if match is None:
        files.append(key)

prior = []
a357 = json.load(open("../group357_export/assets.json"))["uploads"]
for k, v in a357.items():
    path = os.path.join("../group357_export/final", k + ".png")
    if os.path.exists(path):
        prior.append(("357 " + k + " " + v["what"], path, v["asset"]))
for name, info in json.load(open("../group367_export/layers.json")).items():
    prior.append(("367 " + name, os.path.join("../group367_export", info["file"]), info["asset"]))
reuse = {}
for key in files:
    for label, path, asset in prior:
        other = Image.open(path).convert("RGBA")
        d = diff(pieces[key], other)
        if d < 1.0:
            reuse[key] = (label, asset, round(d, 3))
            break

os.makedirs("final", exist_ok=True)
for f in os.listdir("final"):
    os.remove(os.path.join("final", f))
for key in files:
    if key not in reuse:
        pieces[key].save(os.path.join("final", key + ".png"))
open("plan.lua", "w").write("{\n" + ",\n".join(out) + "\n}\n")
json.dump({"owner": owner, "reuse": {k: v[1] for k, v in reuse.items()}, "pieces": {k: {"file": owner[k] + ".png", "px": list(pieces[k].size)} for k in pieces}},
          open("pieces.json", "w"), indent=1)
print(len(pieces), "pictures ->", len(files), "unique;", len(reuse), "reused:")
for k, v in reuse.items():
    print("  ", k, "=", v[0], v[1], "diff", v[2])
groups = {}
for k, v in owner.items():
    groups.setdefault(v, []).append(k)
print("shared:", {k: v for k, v in groups.items() if len(v) > 1})
print("uploads:", len(files) - len(reuse))
widened = [l for l in out if field(l, "k") == "T" and l not in lines]
print("widened texts:", len(widened))
