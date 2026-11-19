"""Cut the 2x sheet (sheet.png, rects.txt) into pictures, fix them up, merge identical ones, write plan.lua.
- image fills (koi crate, heading crate, + icons) use Figma's full-size source images from raw/ (matched by SHA-1 =
  imageHash), centre-cropped to the node's aspect (Figma FILL) and scaled to RAW's size; all koi crates share one;
- OVERLAY layers: each button's InnerLine (radial-gradient stroke) and Shine (diagonal gloss + halftone) are Figma
  OVERLAY blends over the button's Main gradient. Exported alone they come out flat white, so each one is baked for
  its button's colour: same alpha, colour = the overlay result over Main (see overlay_bake). Roblox draws them with a
  normal blend and the button matches Figma; they are per colour (red / blue / green / row-thumb blue);
- ProfileBtn's avatar is clipped to the round well (Roblox clips rectangles only);
- pieces over 1024 px are scaled down; identical pieces (same size, mean |diff| < 0.5 of 255) share one file.
Writes plan.lua, final/ (unique PNGs to upload), pieces.json. Run in this folder with python3 (not -I: user-site PIL)."""
import glob, hashlib, json, os, re
import numpy as np
from PIL import Image, ImageChops, ImageStat

S = 2
MAXPX = 1024
KOI = ("6a7efeae", 768)
RAW = {"R1": ("6d7fe844", 512), "R2": KOI, "R23": ("c5750a75", 256), "R24": ("c5750a75", 256), "R25": ("c5750a75", 256)}
for r in list(range(28, 51, 2)) + [58, 63, 68, 73, 78]:
    RAW["R%d" % r] = KOI

raw = {hashlib.sha1(open(f, "rb").read()).hexdigest()[:8]: f for f in glob.glob("raw/*.png")}
sheet = Image.open("sheet.png").convert("RGBA")
rects = {}
for entry in open("rects.txt").read().strip().split(";"):
    k, x, y, w, h = entry.split()
    rects[k] = tuple(float(v) for v in (x, y, w, h))
lines = [l.rstrip(",\n") for l in open("plan_fixed.lua", encoding="utf-8") if l.strip()]

def field(line, name):
    m = re.search(r"[{,]" + name + r"=(\"[^\"]*\"|[-\d.]+)", line)
    return None if m is None else m.group(1).strip('"')

els = {}
for line in lines:
    e = {k: field(line, k) for k in ("i", "p", "k", "n", "cx", "cy", "w", "h", "img")}
    for k in ("i", "p"):
        e[k] = int(e[k])
    for k in ("cx", "cy", "w", "h"):
        e[k] = float(e[k])
    m = re.search(r"grad=\{rot=([-\d.]+),keys=\{((?:\{[-\d.,]+\},?)+)\}\}", line)
    if m:
        e["rot"] = float(m.group(1))
        e["keys"] = [[float(v) for v in k.split(",")] for k in re.findall(r"\{([-\d.,]+)\}", m.group(2))]
        assert len(e["keys"]) >= 2, line
    els[e["i"]] = e
by_img = {e["img"]: e for e in els.values() if e["img"]}

def crop_aspect(p, w, h):  # Figma FILL: cover the node, centred
    target = w / h
    W, H = p.size
    if W / H > target:
        nw = round(H * target)
        return p.crop(((W - nw) // 2, 0, (W - nw) // 2 + nw, H))
    nh = round(W / target)
    return p.crop((0, (H - nh) // 2, W, (H - nh) // 2 + nh))

def main_colour(main, ys):
    """Main's gradient (planner keys, rot 90 = top to bottom) at parent-space y values -> (n, 3) sRGB 0..1."""
    assert abs(main["rot"] - 90) < 0.01, main
    t = np.clip((ys - (main["cy"] - main["h"] / 2)) / main["h"], 0, 1)
    keys = main["keys"]
    out = np.zeros((len(ys), 3))
    for c in range(3):
        out[:, c] = np.interp(t, [k[0] for k in keys], [k[1 + c] for k in keys]) / 255
    return out

def overlay_bake(p, el, main, under=None):
    """Figma OVERLAY (sRGB maths, checked against Figma's render: 2.6/255 mean error) baked into a normal layer:
    each pixel keeps its alpha and takes the overlay's result colour ov(base, s) over this button's Main, so
    Main + this picture (normal blend) reproduces Figma exactly. `under`: an earlier baked overlay (InnerLine)
    on the same pixel grid, part of the base for this one (Shine)."""
    a = np.asarray(p, dtype=np.float64) / 255
    H, W = a.shape[:2]
    ys = el["cy"] - el["h"] / 2 + (np.arange(H) + 0.5) / S          # pixel rows in the parent's space
    base = np.repeat(main_colour(main, ys)[:, None, :], W, axis=1)    # (H, W, 3)
    if under is not None:
        u = np.asarray(under, dtype=np.float64) / 255
        assert u.shape == a.shape, (u.shape, a.shape)
        base = base + u[..., 3:4] * (u[..., :3] - base)
    s, al = a[..., :3], a[..., 3]
    ov = np.where(base <= 0.5, 2 * base * s, 1 - 2 * (1 - base) * (1 - s))
    out = np.dstack([ov, al])
    return Image.fromarray(np.round(np.clip(out, 0, 1) * 255).astype(np.uint8))

pieces, notes, baked = {}, [], {}
for k, (x, y, w, h) in sorted(rects.items(), key=lambda kv: int(kv[0][1:])):
    el = by_img[k]
    if k in RAW:
        src, px = RAW[k]
        p = Image.open(raw[src]).convert("RGBA")
        if (src, px) != KOI:  # every koi crate node is ~3:2 like the image (1.49-1.50): one shared upload
            p = crop_aspect(p, el["w"], el["h"])
        f = px / max(p.size)
        p = p.resize((max(1, round(p.size[0] * f)), max(1, round(p.size[1] * f))), Image.LANCZOS)
    else:
        p = sheet.crop(tuple(round(v) for v in (x * S, y * S, (x + w) * S, (y + h) * S)))
        sib = [e for e in els.values() if e["p"] == el["p"] and e["n"] == "Main" and "keys" in e]
        if el["n"] in ("Shine", "InnerLine") and sib:
            under = None
            if el["n"] == "Shine":  # the InnerLine sibling is drawn first (same 1 px margin grid)
                il = [e for e in els.values() if e["p"] == el["p"] and e["n"] == "InnerLine"][0]
                assert (il["cx"], il["cy"], il["w"], il["h"]) == (el["cx"], el["cy"], el["w"], el["h"])
                under = baked[il["img"]]
            p = overlay_bake(p, el, sib[0], under)
            baked[k] = p
            notes.append("%s %s/%s overlay baked over its Main" % (k, els[el["p"]]["n"], el["n"]))
        if el["n"] == "Icon" and els[el["p"]]["n"] == "ProfileBtn":
            well = els[el["p"]]
            a = np.asarray(p).copy()
            H, W = a.shape[:2]
            ys = el["cy"] - el["h"] / 2 + (np.arange(H) + 0.5) / S
            xs = el["cx"] - el["w"] / 2 + (np.arange(W) + 0.5) / S
            d = np.hypot(xs[None, :] - well["w"] / 2, ys[:, None] - well["h"] / 2)
            a[..., 3] = (a[..., 3] * np.clip(well["w"] / 2 - d + 0.5, 0, 1)).astype(np.uint8)  # soft 1 px edge
            p = Image.fromarray(a)
            notes.append("%s ProfileBtn/Icon clipped to the round well" % k)
    if max(p.size) > MAXPX:
        f = MAXPX / max(p.size)
        p = p.resize((max(1, round(p.size[0] * f)), max(1, round(p.size[1] * f))), Image.LANCZOS)
    pieces[k] = p

def diff(a, b):
    return 999 if a.size != b.size else sum(ImageStat.Stat(ImageChops.difference(a, b)).mean) / 4

# copies of one Figma part that differ only by render noise (sub-pixel placement, blur dithering: mean diff 2-11)
SAME = {}
for group in (range(27, 50, 2), (3, 19, 51), (10, 13, 16), range(55, 76, 5), range(59, 80, 5)):
    group = ["R%d" % r for r in group]
    for k in group[1:]:
        assert pieces[k].size == pieces[group[0]].size, k
        SAME[k] = group[0]
files, owner = [], {}
for key in sorted(pieces, key=lambda k: int(k[1:])):
    match = SAME.get(key) or next((f for f in files if diff(pieces[f], pieces[key]) < 0.5), None)
    owner[key] = match or key
    if match is None:
        files.append(key)
os.makedirs("final", exist_ok=True)
for f in os.listdir("final"):
    os.remove(os.path.join("final", f))
for key in files:
    pieces[key].save(os.path.join("final", key + ".png"))
open("plan.lua", "w").write("{\n" + ",\n".join(lines) + "\n}\n")
json.dump({"owner": owner, "pieces": {k: {"file": owner[k] + ".png", "px": list(pieces[k].size), "name": els[by_img[k]["p"]]["n"] + "/" + by_img[k]["n"]} for k in pieces}},
          open("pieces.json", "w"), indent=1)
print("\n".join(notes))
print(len(pieces), "pictures ->", len(files), "uploads:", files)
print("owner:", {k: v for k, v in owner.items() if k != v})
