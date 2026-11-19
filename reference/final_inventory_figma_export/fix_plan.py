"""plan_raw.lua -> plan_fixed.lua for the FInalInventory import (Figma 1606:1144), inv-import 2026-11-04.

Changes (design px of the 1920 x 1080 board):
- Background.Pattern: exactly 1920 x 1080 (rects.txt R25 drops the planner's 1 px margin too).
- Splats: every masked green / red / blue splat (SplatsBehind TopRight / BottomRight / BottomLeft, each card's
  Count.Art, CloseBtn.Art, the hidden selected states' Splat) becomes the white Map Voting voter splat (raw image
  c0c1118a = FinalSettings' 384 px upload 130896131250780, pixel-identical) at its exact Figma rect (Splat Shape w x h,
  its centre, Rotation = -Figma rotation relative to the parent), tinted with ImageColor3 (#49F365, #F34949 the X,
  #5AB2FF CONTENTS). In Figma each is an alpha mask over an Ink rect, so the sheet picture was coloured, baked
  rotated and untinted. post_build.lua sets ScaleType Crop on them (Figma FILL of a square image in a not-quite
  square rect). Their sheet pictures are not uploaded (uploads.json maps the keys to the shared id).
- Texts: one-line labels are sized to their sample words; widened to the room they have, centred where the frame
  centres them: card ItemName / Subtitle on the card plate (centre x 181 in the card), the pop-up Title / Owned on
  their own centres, count and amount labels (x999 / x10), the Empty title / SHOP label.
"""
import json
import re
import math
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, get, sub, align, widen

lines = load("plan_raw.lua")
idx = {head(l)[0]: n for n, l in enumerate(lines)}
SPLAT_ID = "rbxassetid://130896131250780"
GREEN, RED, BLUE = "{73,243,101}", "{243,73,73}", "{90,178,255}"


def L(i):
    return lines[idx[i]]


def setl(i, line):
    lines[idx[i]] = line


def name_of(i):
    return head(L(i))[3]


def parent_of(i):
    return head(L(i))[1]


def put(i, key, value):
    """Set a numeric field, adding it before the closing brace when the planner left it out (r, tint)."""
    line = L(i)
    if get(line, key) is not None:
        setl(i, sub(line, key, value))
    else:
        assert line.endswith("}"), line
        setl(i, line[:-1] + ",%s=%s}" % (key, value))


def set_tint(i, rgb):
    line = L(i)
    if ",tint={" in line:
        import re
        line = re.sub(r",tint=\{[^}]*\}", ",tint=" + rgb, line)
        setl(i, line)
    else:
        setl(i, line[:-1] + ",tint=" + rgb + "}")


def box(i):
    """(left, top, w, h, rot) of element i in its parent's space."""
    l = L(i)
    w, h = get(l, "w"), get(l, "h")
    return get(l, "cx") - w / 2, get(l, "cy") - h / 2, w, h, get(l, "r") or 0.0


def board_frame(i):
    """Board position of element i's top-left and its world rotation (Figma sign), walking up the parents.
    Returns a function mapping a board point to i's local (unrotated, top-left origin) coordinates."""
    chain = []
    j = i
    while j:
        chain.append(j)
        j = parent_of(j)
    chain.reverse()
    # transform: local point of element k -> point in its parent's space (centre-anchored rotation)
    def to_local(bx, by):
        x, y = bx, by
        for k in chain:
            left, top, w, h, r = box(k)
            # move into k's space: subtract its centre, unrotate by its Roblox rotation, add half size
            cx, cy = left + w / 2, top + h / 2
            dx, dy = x - cx, y - cy
            a = math.radians(-r)          # Roblox rotation r (clockwise +) -> undo it
            ux = dx * math.cos(a) - dy * math.sin(a)
            uy = dx * math.sin(a) + dy * math.cos(a)
            x, y = ux + w / 2, uy + h / 2
        return x, y
    world_rot = sum(box(k)[4] for k in chain)
    return to_local, world_rot


# --- Background.Pattern: exact board size
pat = [i for i in idx if name_of(i) == "Pattern"]
assert len(pat) == 1
setl(pat[0], sub(sub(L(pat[0]), "w", "1920"), "h", "1080"))

# --- splats: (element index, board centre of its Splat Shape, w, h, Figma world rotation, tint)
SPLATS = {}


def splat(i, bx, by, w, h, fig_rot, tint):
    SPLATS[i] = (bx, by, w, h, fig_rot, tint)


def find(path):
    """Element index by a name path from a top-level section, e.g. 'SplatsBehind/TopRight'."""
    parts = path.split("/")
    cur = 0
    for p in parts:
        hits = [i for i in idx if parent_of(i) == cur and name_of(i) == p]
        assert len(hits) == 1, (path, p, hits)
        cur = hits[0]
    return cur


splat(find("SplatsBehind/TopRight"), 1700, 213, 120, 120, 12, GREEN)
splat(find("SplatsBehind/BottomRight"), 820, 913, 159, 150, 10, GREEN)
splat(find("SplatsBehind/BottomLeft"), 262, 896, 130, 130, -18, GREEN)
# card count splats: Splat Shape centre = plate corner + (4, 4.001), 87.172 x 85.451, 10.407 deg
PLATES = {1: (260, 205), 2: (554, 205), 3: (848, 205), 4: (1142, 205), 5: (1436, 205),
          6: (260, 586), 7: (554, 586), 8: (848, 586), 9: (1142, 586), 10: (1436, 586)}
for n, (px, py) in PLATES.items():
    row = "Row1" if n <= 5 else "Row2"
    splat(find("Grid/%s/Card%d/Count/Art" % (row, n)), px + 4, py + 4.001, 87.172, 85.451, 10.407, GREEN)
splat(find("Popup/CloseBtn/Art"), 1292.5, 394.5, 117.682, 115.359, 10.407, RED)
splat(find("Popup/Open1Selected/Splat"), 925.847, 652.74, 81.333, 79.727, 32.503, GREEN)
splat(find("Popup/Open2Selected/Splat"), 1059.839, 652.317, 81.333, 79.727, 30.503, GREEN)
splat(find("Popup/Open3Selected/Splat"), 1123.839, 652.316, 81.333, 79.727, 30.503, GREEN)
splat(find("Popup/ContentsSelected/Splat"), 754.77, 662.284, 60.312, 57.177, 30.992, BLUE)

splat_keys = []
for i, (bx, by, w, h, fig_rot, tint) in SPLATS.items():
    to_local, parent_rot = board_frame(parent_of(i))
    lx, ly = to_local(bx, by)
    rot = -fig_rot - parent_rot            # Roblox rotation relative to the parent
    line = L(i)
    line = sub(sub(sub(sub(line, "cx", "%g" % round(lx, 2)), "cy", "%g" % round(ly, 2)), "w", "%g" % w), "h", "%g" % h)
    setl(i, line)
    put(i, "r", "%g" % round(rot, 2))
    set_tint(i, tint)
    import re
    splat_keys.append(re.search(r',img="(R\d+)"', L(i)).group(1))

# --- texts
def centre_on(i, cx, w):
    l = align(L(i), "C")
    setl(i, sub(sub(l, "cx", "%g" % cx), "w", "%g" % w))


for n in range(1, 11):
    row = "Row1" if n <= 5 else "Row2"
    centre_on(find("Grid/%s/Card%d/ItemName" % (row, n)), 181, 250)
    centre_on(find("Grid/%s/Card%d/Subtitle" % (row, n)), 181, 250)
    lab = find("Grid/%s/Card%d/Count/Label" % (row, n))
    setl(lab, widen(L(lab), 70, "C"))
title = find("Popup/Title")
centre_on(title, round(get(L(title), "cx"), 2), 500)      # "Koi Crate": centred on its own centre (board x 983.5)
owned = find("Popup/Owned")
centre_on(owned, round(get(L(owned), "cx"), 2), 120)
for b in ("Open1", "Open2", "Open3"):
    lab = find("Popup/%s/Label" % b)
    setl(lab, widen(L(lab), 64, "C"))
for b in ("Open1Selected", "Open2Selected", "Open3Selected"):
    lab = find("Popup/%s/Label" % b)
    setl(lab, widen(L(lab), 64, "C"))
et = find("Empty/Title")
centre_on(et, 193.5, 387)
es = find("Empty/Sub")
centre_on(es, 193.5, round(get(L(es), "w"), 1))
sl = find("Empty/ShopBtn/Label")
centre_on(sl, 99.4, 150)

save("plan_fixed.lua", lines)
# rects: Pattern without the 1 px margin
rects = open("rects.txt").read().strip().split(";")
key = re.search(r',img="(R\d+)"', L(pat[0])).group(1)
out = []
for r in rects:
    k, x, y, w, h = r.split()
    if k == key:
        r = "%s %g %g 1920 1080" % (k, float(x) + 1, float(y) + 1)
    out.append(r)
open("rects.txt", "w").write(";".join(out))
json.dump(sorted(set(splat_keys), key=lambda k: int(k[1:])), open("splat_keys.json", "w"))
print("plan_fixed.lua:", len(lines), "lines;", len(SPLATS), "splats ->", SPLAT_ID, "keys", sorted(set(splat_keys), key=lambda k: int(k[1:])))
for i in sorted(SPLATS):
    print("  ", name_of(parent_of(i)), name_of(i), L(i))
