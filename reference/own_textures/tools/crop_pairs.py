# Cut an in-play capture of the rig into one labelled old | new picture per team ink.
#   python3 -I crop_pairs.py <capture.jpg> <screen.json (R.Screen())> <out prefix> <moment label> <inkA name> <inkB name>
# The rig's columns are: 1 old ink A, 2 new ink A, 3 old ink B, 4 new ink B (rows: Big, Glint, Drops, JumpRipple).
import json
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
from PIL import Image, ImageDraw

cap_path, screen_path, prefix, moment, ink_a, ink_b = sys.argv[1:7]
cap = Image.open(cap_path).convert("RGB")
info = json.load(open(screen_path))
vw, vh = info["Viewport"]
sx, sy = cap.size[0] / vw, cap.size[1] / vh
cells = info["Cells"]


def col(c):
    return [x for x in cells if x["Col"] == c]


xs = {c: sum(x["X"] for x in col(c)) / len(col(c)) * sx for c in (1, 2, 3, 4)}
ys = sorted(set(x["Y"] for x in cells))
spacing = (xs[2] - xs[1])
UP, DOWN, HALF = (float(os.environ.get(k, d)) for k, d in (("UP", "0.85"), ("DOWN", "0.55"), ("HALF", "0.62")))
top = max(0, int(min(ys) * sy - spacing * UP))
bottom = min(cap.size[1], int(max(ys) * sy + spacing * DOWN))
outs = []
half = int(spacing * HALF)
for name, (c_old, c_new) in ((ink_a, (1, 2)), (ink_b, (3, 4))):
    panels = []
    for c in (c_old, c_new):
        cx = int(xs[c])
        panels.append(cap.crop((max(0, cx - half), top, min(cap.size[0], cx + half), bottom)))
    w = sum(pp.size[0] for pp in panels) + 12
    h = max(pp.size[1] for pp in panels)
    pair = Image.new("RGB", (w, h), (255, 255, 255))
    pair.paste(panels[0], (0, 0))
    pair.paste(panels[1], (panels[0].size[0] + 12, 0))
    big = pair.resize((w * 2, h * 2), Image.LANCZOS)
    d = ImageDraw.Draw(big)
    for text, x in (("OLD (other creators')", 8), ("NEW (the game's own)", (panels[0].size[0] + 12) * 2 + 8)):
        d.rectangle([x - 4, 4, x + 7 * len(text) + 4, 22], fill=(0, 0, 0))
        d.text((x, 8), text, fill=(255, 255, 255))
    label = "%s ink, %s after the burst (each panel centred on its own burst)" % (name, moment)
    d.rectangle([4, big.size[1] - 24, 10 + 7 * len(label), big.size[1] - 4], fill=(0, 0, 0))
    d.text((8, big.size[1] - 20), label, fill=(255, 255, 255))
    out = "%s_%s_old-vs-new_%s.png" % (prefix, name.lower(), moment.replace(" ", "").replace(".", "p"))
    big.save(out)
    outs.append(out)
print("\n".join(outs))
