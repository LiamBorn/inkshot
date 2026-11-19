"""Cut the 2x sheet (sheet.png, rects.txt) into pieces, merge identical ones, write plan.lua.
- image fills (icons, gem, coin, trophy) use Figma's full-size source images from raw/ (matched by SHA-1 = imageHash),
  scaled to fit MAXPX, instead of the 2x sheet crop;
- the + buttons' Shine is Figma image 3fc62a... stretched over the button (CROP, identity transform): it reuses the
  live lobby's upload of that texture (REUSE), so it is not uploaded again;
- one-glyph labels get a box wide enough for two digits (their aligned edge kept);
- pieces over 1024 px (Roblox's image limit) are scaled down to fit;
- identical pieces (same size, mean |diff| < 0.5 of 255) share one file.
Writes plan.lua, final/ (unique PNGs to upload), pieces.json. Run in the screen's export folder (python3 without -I:
-I hides the user-site PIL)."""
import hashlib, glob, json, os, re
from PIL import Image, ImageChops, ImageStat

S = 2
MAXPX = 1024
# picture key -> (Figma imageHash prefix, longest side in px)
RAW = {"R26": ("6986a40b", 768), "R35": ("6d7fe844", 768), "R44": ("7f64d66d", 768), "R53": ("477a0e12", 768),
       "R62": ("ac337030", 768), "R12": ("37618cf8", 512), "R15": ("8739534e", 512), "R11": ("b8dd85d8", 512)}
REUSE = {"R13": "rbxassetid://98182048205516", "R16": "rbxassetid://98182048205516"}

raw = {}
for f in glob.glob("raw/*.png"):
    raw[hashlib.sha1(open(f, "rb").read()).hexdigest()[:8]] = f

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
for k, (x, y, w, h) in rects.items():
    if k in REUSE:
        continue
    if k in RAW:
        p = Image.open(raw[RAW[k][0]]).convert("RGBA")
        f = RAW[k][1] / max(p.size)
        if f < 1:
            p = p.resize((round(p.size[0] * f), round(p.size[1] * f)), Image.LANCZOS)
    else:
        p = sheet.crop(tuple(round(v) for v in (x * S, y * S, (x + w) * S, (y + h) * S)))
    if max(p.size) > MAXPX:
        f = MAXPX / max(p.size)
        p = p.resize((max(1, round(p.size[0] * f)), max(1, round(p.size[1] * f))), Image.LANCZOS)
    pieces[k] = p
out = []
for line in lines:
    if field(line, "k") == "T":
        ts, w = float(field(line, "ts")), float(field(line, "w"))
        if w < ts * 1.2:
            nw = round(ts * 1.2, 1)
            ax = field(line, "ax")
            if ax in ("L", "R"):
                cx = float(field(line, "cx")) + (nw - w) / 2 * (1 if ax == "L" else -1)
                line = setf(line, "cx", str(round(cx, 2)))
            line = setf(line, "w", str(nw))
    out.append(line)

def diff(a, b):
    return 999 if a.size != b.size else sum(ImageStat.Stat(ImageChops.difference(a, b)).mean) / 4

files, owner = [], {}
for key in sorted(pieces, key=lambda k: int(k[1:])):
    match = next((f for f in files if diff(pieces[f], pieces[key]) < 0.5), None)
    owner[key] = match or key
    if match is None:
        files.append(key)
os.makedirs("final", exist_ok=True)
for f in os.listdir("final"):
    os.remove(os.path.join("final", f))
for key in files:
    pieces[key].save(os.path.join("final", key + ".png"))
open("plan.lua", "w").write("{\n" + ",\n".join(out) + "\n}\n")
json.dump({"owner": owner, "reuse": REUSE, "pieces": {k: {"file": owner[k] + ".png", "px": list(pieces[k].size)} for k in pieces}},
          open("pieces.json", "w"), indent=1)
print(len(pieces) + len(REUSE), "pictures ->", len(files), "uploads (+", len(REUSE), "reused):", files)
print("owner:", {k: v for k, v in owner.items() if k != v})
print("widened texts:", sum(1 for a, b in zip(lines, out) if a != b))
