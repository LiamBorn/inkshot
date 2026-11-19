"""plan_raw.lua -> plan_fixed.lua (+ rects.txt, art_keys.json) for the reworked FInalInventory import (Figma 1606:1144),
inv2-import 2026-11-11.

Changes (design px of the 1920 x 1080 board):
- Card bodies: every card's flattened `Art` (plate, face + shadow, Shade, sunburst, checker, corner accent, sparkles) is
  the rarity's 2x body export of the plan (`reference/final_inventory_v2/preview/art/inv/card_<Rarity>.png`, 480 x 580 =
  240 x 290 board px at (-20, -20) from the plate's top-left; the hidden Selected look = `sel_Legendary.png`). Checked
  against this sheet's own crops: mean difference 0.9 / 255. Placed at card-local (13.12, 13.12, 240 x 290): a card
  group's top-left is its count splat's corner, 33.12 px up-left of the plate.
  NOTE (planner): a flattened group whose text / moved kids stick out past its art gets its Art box measured on the clone
  without those kids but placed from the original group's origin, so the planner's Art sat 33.12 px up-left. Fixed
  here by the exact box.
  The Art of the hidden cards (SelectedCard, SpareRare, SpareEpic) is made visible: only the card's own Visible hides it.
- Wells: the full-opacity white Empty Slot export (kit/well_white.png, 194.4 x 241.2) at each slot's exact box,
  ImageTransparency 0.84, tinted black (= the Figma black at 16 %), instead of the sheet's 16 % alpha pictures.
- Splats: every masked splat (the 18 count splats, the X, the three selected-state splats, the two pager click splats)
  = the white Map Voting voter splat (raw c0c1118a; the shared upload 130896131250780) at its exact Figma rect (Splat
  Shape w x h, its centre, Rotation = -(Figma world rotation) relative to the parent), tinted with ImageColor3:
  #49F365 counts / amounts, #F34949 the X, #F4B4B4 the pager. post_build.lua sets ScaleType Crop (Figma FILL).
- Pattern: exactly 1920 x 1080 (rects.txt R41 drops the planner's 1 px margin too).
- Texts: card ItemName / Subtitle centred on the plate (176.4 wide, as the runtime template), count labels 60 wide
  centred, the pop-up Title / Owned / Rarity centred on the pop-up's content centre (board x 983.5), amount labels 64
  wide centred, the Empty line and SHOP centred where Figma centres them.
"""
import json
import math
import re
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, get, sub, align, widen

lines = load("plan_raw.lua")
idx = {head(l)[0]: n for n, l in enumerate(lines)}
GREEN, RED, PINK, BLACK = "{73,243,101}", "{243,73,73}", "{244,180,180}", "{0,0,0}"


def L(i):
    return lines[idx[i]]


def setl(i, line):
    lines[idx[i]] = line


def name_of(i):
    return head(L(i))[3]


def parent_of(i):
    return head(L(i))[1]


def put(i, key, value):
    """Set a scalar field, adding it before the closing brace when the planner left it out (r, imgT)."""
    line = L(i)
    if get(line, key) is not None:
        setl(i, sub(line, key, value))
    else:
        assert line.endswith("}"), line
        setl(i, line[:-1] + ",%s=%s}" % (key, value))


def set_tint(i, rgb):
    line = L(i)
    if ",tint={" in line:
        line = re.sub(r",tint=\{[^}]*\}", ",tint=" + rgb, line)
    else:
        line = line[:-1] + ",tint=" + rgb + "}"
    setl(i, line)


def set_box(i, cx, cy, w, h):
    line = L(i)
    for k, v in (("cx", cx), ("cy", cy), ("w", w), ("h", h)):
        line = sub(line, k, "%g" % round(v, 2))
    setl(i, line)


def box(i):
    """(left, top, w, h, rot) of element i in its parent's space (rot = Roblox rotation)."""
    l = L(i)
    w, h = get(l, "w"), get(l, "h")
    return get(l, "cx") - w / 2, get(l, "cy") - h / 2, w, h, get(l, "r") or 0.0


def board_frame(i):
    """-> (to_local(bx, by), world Roblox rotation) for element i: maps a board point into i's local (unrotated,
    top-left origin) coordinates, walking down from the top-level section."""
    chain = []
    j = i
    while j:
        chain.append(j)
        j = parent_of(j)
    chain.reverse()

    def to_local(bx, by):
        x, y = bx, by
        for k in chain:
            left, top, w, h, r = box(k)
            cx, cy = left + w / 2, top + h / 2
            dx, dy = x - cx, y - cy
            a = math.radians(-r)
            ux = dx * math.cos(a) - dy * math.sin(a)
            uy = dx * math.sin(a) + dy * math.cos(a)
            x, y = ux + w / 2, uy + h / 2
        return x, y
    return to_local, sum(box(k)[4] for k in chain)


def find(path):
    """Element index by a name path from a top-level section, e.g. 'Grid/Row1/Card1/Art'."""
    cur = 0
    for p in path.split("/"):
        hits = [i for i in idx if parent_of(i) == cur and name_of(i) == p]
        assert len(hits) == 1, (path, p, hits)
        cur = hits[0]
    return cur


def img_key(i):
    return re.search(r',img="(R\d+)"', L(i)).group(1)


art_keys = {"card": {}, "splat": [], "well": []}

# --- card bodies -> the plan's 2x exports at the plate's (-20, -20, 240 x 290)
CARDS = [("Row1", "Card1", "Epic"), ("Row1", "Card2", "Legendary"), ("Row1", "Card3", "Uncommon"),
         ("Row1", "Card4", "Common"), ("Row1", "Card5", "Rare"), ("Row1", "SelectedCard", "SelLegendary"),
         ("Row2", "Card6", "Rare"), ("Row2", "Card7", "Rare"), ("Row2", "SpareRare", "Rare"), ("Row2", "SpareEpic", "Epic"),
         ("Row2", "Card8", "Legendary"), ("Row2", "Card9", "Legendary"), ("Row2", "Card10", "Epic"),
         ("Row3", "Card11", "Rare"), ("Row3", "Card12", "Rare"), ("Row3", "Card13", "Rare"),
         ("Row3", "Card14", "Uncommon"), ("Row3", "Card15", "Uncommon")]
for row, card, rar in CARDS:
    c = find("Grid/%s/%s" % (row, card))
    assert abs(get(L(c), "w") - 227.5) < 0.1 and abs(get(L(c), "h") - 274.3) < 0.1, L(c)
    a = find("Grid/%s/%s/Art" % (row, card))
    set_box(a, 13.12 + 120, 13.12 + 145, 240, 290)
    setl(a, L(a).replace(",v=0,", ","))
    art_keys["card"][img_key(a)] = rar
    # name + subtitle centred on the plate (176.4 wide, the template's boxes)
    for part in ("ItemName", "Subtitle"):
        t = find("Grid/%s/%s/%s" % (row, card, part))
        setl(t, sub(sub(align(L(t), "C"), "cx", "130.32"), "w", "176.4"))
    # the count splat: centre = plate + (2.88, 2.88) = card (36, 36) = Count (36, 36); 62.764 x 61.525, Figma 10.407
    s = find("Grid/%s/%s/Count/Art" % (row, card))
    set_box(s, 36, 36, 62.76, 61.53)
    put(s, "r", "-10.41")
    set_tint(s, GREEN)
    art_keys["splat"].append(img_key(s))
    lab = find("Grid/%s/%s/Count/Label" % (row, card))
    setl(lab, widen(L(lab), 60, "C"))

# --- splats in rotated / offset parents: (path, board centre, w, h, Figma world rotation, tint)
SPLATS = [
    ("Popup/CloseBtn/Art", 1292.5, 394.5, 117.682, 115.359, 10.407, RED),
    ("Popup/Open1Selected/Splat", 814.347, 652.74, 81.333, 79.727, 32.503, GREEN),
    ("Popup/Open2Selected/Splat", 948.339, 652.317, 81.333, 79.727, 30.503, GREEN),
    ("Popup/Open3Selected/Splat", 1012.339, 652.316, 81.333, 79.727, 30.503, GREEN),
    ("PagerSplats/PrevSplat", 822.499, 1005.995, 94.146, 92.287, -14.003, PINK),
    ("PagerSplats/NextSplat", 1097.5, 1005.996, 94.146, 92.287, 13.997, PINK),
]
report = []
for path, bx, by, w, h, fig_rot, tint in SPLATS:
    i = find(path)
    to_local, parent_rot = board_frame(parent_of(i))
    lx, ly = to_local(bx, by)
    set_box(i, lx, ly, w, h)
    put(i, "r", "%g" % round(-fig_rot - parent_rot, 2))
    set_tint(i, tint)
    art_keys["splat"].append(img_key(i))
    report.append((path, L(i)))

# --- wells: the full-opacity white silhouette at each slot's exact box, ImageTransparency 0.84, black
for n in range(1, 16):
    i = find("Wells/Well%d" % n)
    rw = (n - 1) // 5
    # Figma: rows 2 / 3 of columns 3-5 sit 0.04 px right of row 1's (862.8 vs 862.76): keep Figma's exact lefts
    FIG = {1: 439.4, 2: 651.08, 3: 862.76, 4: 1074.44, 5: 1286.12, 6: 439.4, 7: 651.08, 8: 862.8, 9: 1074.48, 10: 1286.16,
           11: 439.44, 12: 651.12, 13: 862.8, 14: 1074.48, 15: 1286.16}
    TOP = {0: 148, 1: 422.32, 2: 696.64}
    gl, gt = FIG[n], TOP[rw]
    set_box(i, gl - 439.4 + 97.2, gt - 148 + 120.6, 194.4, 241.2)
    put(i, "imgT", "0.84")
    set_tint(i, BLACK)
    art_keys["well"].append(img_key(i))

# --- Pattern: exact board size
pat = find("Background/Pattern")
set_box(pat, 960, 540, 1920, 1080)

# --- texts
def centre_on(i, cx, w):
    setl(i, sub(sub(align(L(i), "C"), "cx", "%g" % cx), "w", "%g" % w))


centre_on(find("Popup/Title"), 327.5, 420)       # "Koi Crate": board centre x 983.5 (Figma 900 + 167 / 2)
centre_on(find("Popup/Owned"), 327.5, 120)       # "x7": board 964.5 + 38 / 2 = 983.5
centre_on(find("Popup/SkinState/Rarity"), 214.5, 380)   # board 822 + 323 / 2 = 983.5
for b in ("Open1", "Open2", "Open3", "Open1Selected", "Open2Selected", "Open3Selected"):
    lab = find("Popup/%s/Label" % b)
    setl(lab, widen(L(lab), 64, "C"))
centre_on(find("Empty/Sub"), 207.5, 443.9)       # board 775.5 + 415 / 2 = 983
centre_on(find("Empty/ShopBtn/Label"), 99.4, 150)  # board 944 + 78 / 2 = 983 = button 883.63 + 99.37

save("plan_fixed.lua", lines)
rects = open("rects.txt").read().strip().split(";")
key = img_key(pat)
out = []
for r in rects:
    k, x, y, w, h = r.split()
    if k == key and w != "1920":
        r = "%s %g %g 1920 1080" % (k, float(x) + 1, float(y) + 1)
    out.append(r)
open("rects.txt", "w").write(";".join(out))
json.dump(art_keys, open("art_keys.json", "w"), indent=1)
print("plan_fixed.lua:", len(lines), "lines; card arts", len(art_keys["card"]), "splats", len(art_keys["splat"]), "wells", len(art_keys["well"]))
for path, line in report:
    print("  ", path, line)
