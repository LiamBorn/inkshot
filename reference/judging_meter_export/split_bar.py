"""The bar's art is 1911 px wide at 1080p, beyond Roblox's 1024 px image limit (one picture would be shown at 1.9x).
Cut it into a left and a right half (ArtLeft / ArtRight, each <= 1024 px from the 2x sheet) that overlap by 1 px so
no seam shows. Run after prepare.py: rewrites plan.lua, pieces.json and final/ (R1 -> R6 + R7)."""
import json, os, re
from PIL import Image

S, MAXPX = 2, 1024
rects = {k: tuple(float(v) for v in rest) for k, *rest in (e.split() for e in open("rects.txt").read().strip().split(";"))}
x, y, w, h = rects["R1"]
sheet = Image.open("sheet.png").convert("RGBA")
art = sheet.crop((round(x * S), round(y * S), round((x + w) * S), round((y + h) * S)))
half = art.size[0] // 2
for key, box in (("R6", (0, 0, half + S, art.size[1])), ("R7", (half - S, 0, art.size[0], art.size[1]))):
    piece = art.crop(box)
    f = min(1, MAXPX / max(piece.size))
    piece = piece.resize((round(piece.size[0] * f), round(piece.size[1] * f)), Image.LANCZOS)
    piece.save(f"final/{key}.png")
    print(key, piece.size)
if os.path.exists("final/R1.png"):
    os.remove("final/R1.png")

lines = [l for l in open("plan.lua").read().strip().split("\n")]
out = []
next_i = max(int(m.group(1)) for m in (re.search(r"\{i=(\d+)", l) for l in lines) if m) + 1
for line in lines:
    if 'img="R1"' in line:
        cx = float(re.search(r",cx=([-\d.]+)", line).group(1))
        w1 = float(re.search(r",w=([-\d.]+)", line).group(1))
        p = re.search(r",p=(\d+)", line).group(1)
        rest = re.search(r",cy=.*$", line).group(0)
        left = cx - w1 / 4
        right = cx + w1 / 4
        hw = round(w1 / 2 + 1, 1)  # 1 px overlap at the seam
        for name, key, c in (("ArtLeft", "R6", left), ("ArtRight", "R7", right)):
            row = f'{{i={next_i},p={p},k="L",n="{name}",img="{key}",cx={round(c, 1)}' + rest
            row = re.sub(r",w=[-\d.]+", f",w={hw}", row, count=1)
            out.append(row)
            next_i += 1
        continue
    out.append(line)
open("plan.lua", "w").write("\n".join(out) + "\n")
pc = json.load(open("pieces.json"))
pc["owner"].pop("R1", None)
pc["pieces"].pop("R1", None)
for key in ("R6", "R7"):
    pc["owner"][key] = key
    pc["pieces"][key] = {"file": key + ".png", "px": list(Image.open(f"final/{key}.png").size)}
json.dump(pc, open("pieces.json", "w"), indent=1)
print("\n".join(l for l in out if "Art" in l))
