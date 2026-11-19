"""Pixel fixes after prepare.py (see fix_plan.py for the matching plan changes). Run once per prepare.py run.
- ProgressBar.Segment1-8 (R1-R8): the sheet holds them unrotated (Figma rotated each -90); turned 90 deg clockwise so
  the upright 155x65 boxes show what Figma shows. The direction is checked against Figma's own render of the group
  (figma_group_export.png): the chosen turn must match it better than the opposite one.
- FriendBoost.PlusBtn.Face (R27): Figma's 2x render of the whole Plus Button group (face + lip), extra/plusbtn_2x.png."""
import json
import numpy as np
from PIL import Image

pieces = json.load(open("pieces.json"))
ref = Image.open("figma_group_export.png").convert("RGBA")
assert ref.size == (1920, 1080), ref.size


def err(img, box):
    """mean |diff| (0-255) between img scaled into box and Figma's render, where img is opaque"""
    x0, y0, x1, y1 = box
    a = np.asarray(img.resize((x1 - x0, y1 - y0), Image.LANCZOS), dtype=float)
    b = np.asarray(ref.crop(box), dtype=float)
    m = a[..., 3] > 250
    return float(np.abs(a[..., :3] - b[..., :3])[m].mean())


report = []
for k in range(1, 9):
    key = "R%d" % k
    assert pieces["owner"][key] == key, key
    img = Image.open("final/%s.png" % key)
    assert img.size == (130, 310), img.size              # still portrait: not turned yet
    cw, ccw = img.transpose(Image.ROTATE_270), img.transpose(Image.ROTATE_90)
    cx = 330 + 105 + 150 * (k - 1)                         # ProgressBar left 330, Segment cx 105 + 150 per step
    box = (round(cx - 77.5), 22, round(cx + 77.5), 87)     # 155 x 65 around (cx, 55)
    e_cw, e_ccw = err(cw, box), err(ccw, box)
    assert e_cw < e_ccw, (key, e_cw, e_ccw)
    cw.save("final/%s.png" % key)
    pieces["pieces"][key]["px"] = list(cw.size)
    report.append("%s cw %.1f vs ccw %.1f" % (key, e_cw, e_ccw))

face = Image.open("extra/plusbtn_2x.png").convert("RGBA")
assert face.size == (112, 122), face.size
face.save("final/R27.png")
pieces["pieces"]["R27"]["px"] = list(face.size)
json.dump(pieces, open("pieces.json", "w"), indent=1)
print("segments turned clockwise (mean diff vs Figma render):", "; ".join(report))
print("R27 = Plus Button 2x render", face.size)
