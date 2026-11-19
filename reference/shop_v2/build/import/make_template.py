"""code/plan_import.lua (the raw import's plan, after post_prepare.py) + the Kit geometry (kit/meta.json)
-> code/plan_template.lua: the runtime template StarterGui.UI.Drafts.WeaponShopScreen_Page with the tree and names of
reference/shop_v2/build/CONTRACT.md section 3 (shop2-import, 2026-11-11).

Built by the same builder as the import, in the 1920 x 2160 page space (META.DH = 2160); post_template.lua then:
moves Content into Board.Page (ScrollingFrame), puts the board-level parts (Left, Right, ScrollBar, FlyLayer, Pop,
FocusRing: authored in the first screen's 1920 x 1080) on the 16:9 Board (Y scales x 2), moves Background + Templates
to Screen, turns GiftPicker.Search.Box into a TextBox and GiftPicker.List into a ScrollingFrame, adds every Pose.

Geometry is Figma's (board px from Base Color's corner):
- Featured = the Border box (81, 97, 871.68 x 814.08); Base = K_FeatBase (border + dark base + shadow, Kit), Panel =
  K_FeatPanel (the masked Legendary panel + textures, Kit), SplatOnBorder / corner splats / count splat / price
  splats = K_SPLAT tinted at the Figma mask rects; the Koi renders, tags, texts, timer, price as the import.
- Sections keep their Figma boxes; Cards = the box of the card plates; SlotN = each plate (258.4 x 345.1; Slot5 of the
  packs 552.4 wide, attribute Wide).
- Templates.Card = the Golden Carp card (Epic): Plate K_Plate_Epic, Face (+3.8, +4.1, 250.73 x 336.88) > Art
  K_Face_Epic + Item; Tag (EPIC); Name / Sub (centred, 230); BuyBtn (Face / SelectedFace / OwnedFace / Splat / GemIcon /
  Label); GiftBtn (hidden); CountSplat (the Quest Reroll's x5, hidden). CardWide = the 15,000 Gems card (Rare)."""
import json, math, re

TOKEN = re.compile(r'(\w+)=("(?:[^"\\]|\\.)*"|\{[^{}]*(?:\{[^{}]*\}[^{}]*)*\}|[-\d.]+)')
def parse(line):
    e = {}
    for k, v in TOKEN.findall(line):
        if v.startswith('"'):
            e[k] = json.loads(v)
        elif v.startswith("{"):
            e[k] = v
        else:
            e[k] = float(v) if "." in v else int(v)
    return e
raw = [parse(l) for l in open("code/plan_import.lua", encoding="utf-8") if l.strip().startswith("{i=")]
R = {e["i"]: e for e in raw}
kids = {}
for e in raw:
    kids.setdefault(e["p"], []).append(e)
ABS = {0: (0.0, 0.0)}
for e in sorted(raw, key=lambda e: e["i"]):
    pass
def absof(i):
    if i in ABS:
        return ABS[i]
    e = R[i]
    px, py = absof(e["p"])
    ABS[i] = (px + e["cx"] - e["w"] / 2, py + e["cy"] - e["h"] / 2)
    return ABS[i]
for e in raw:
    absof(e["i"])
def child(pi, name, nth=1):
    hits = [e for e in kids.get(pi, []) if e["n"] == name]
    return hits[nth - 1]
META = json.load(open("kit/meta.json"))
OLD = json.load(open("/Users/liamsantos/Roblox Splatoon/reference/shop/build/import/uploads.json"))

out = []
def num(v):
    s = ("%.2f" % v).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s
def val(v):
    if isinstance(v, str) and v.startswith("{"):
        return v
    if isinstance(v, str):
        return json.dumps(v, ensure_ascii=False)
    if isinstance(v, (list, tuple)):
        return "{" + ",".join(val(x) for x in v) + "}"
    return num(v) if isinstance(v, float) else str(v)
ORDER = ["v", "font", "tint", "imgT", "r", "img", "bg", "corner", "stroke", "shadows", "clip", "op"]
def E(k, n, p, cx, cy, w, h, **f):
    i = len(out) + 1
    parts = ["i=%d" % i, "p=%d" % p, 'k="%s"' % k, 'n="%s"' % n]
    for key in ORDER:
        if key in f and f[key] is not None:
            parts.append("%s=%s" % (key, val(f.pop(key))))
    parts += ["cx=" + num(float(cx)), "cy=" + num(float(cy)), "w=" + num(float(w)), "h=" + num(float(h))]
    for key in ("ts", "ax", "color", "tstroke", "tshadow", "multi", "rich", "t"):
        if key in f and f[key] is not None:
            parts.append("%s=%s" % (key, val(f.pop(key))))
    assert not f, f
    out.append("{" + ",".join(parts) + "}")
    return i
SKIPKEYS = ("i", "p", "k", "n", "cx", "cy", "w", "h", "fill")
def copy(e, p, dx=0.0, dy=0.0, **over):
    """re-emit raw element e under parent p, its centre moved by (dx, dy) (= old parent origin - new parent origin)"""
    f = {k: v for k, v in e.items() if k not in SKIPKEYS}
    f.update(over)
    name = f.pop("name", e["n"])
    kind = f.pop("kind", e["k"])
    return E(kind, name, p, e["cx"] + dx, e["cy"] + dy, e["w"], e["h"], **f)
def copy_tree(e, p, dx=0.0, dy=0.0, **over):
    i = copy(e, p, dx, dy, **over)
    for c in kids.get(e["i"], []):
        copy_tree(c, i)
    return i
def rel(i, origin):
    """offset to re-parent raw element i's children / i itself: old parent origin - new origin"""
    a = ABS[R[i]["p"]] if R[i]["p"] else (0.0, 0.0)
    return a[0] - origin[0], a[1] - origin[1]
def kit(key, ref_origin, box_at, p, name, img=None, **f):
    """a Kit picture whose reference point (card plate / Border corner) lands at box_at (in parent p's coords)"""
    m = META[key]
    w, h = m["w1"], m["h1"]
    x0, y0 = box_at[0] - m["ref"][0], box_at[1] - m["ref"][1]
    return E("L", name, p, x0 + w / 2, y0 + h / 2, w, h, img=img or key, **f)
YEL, GREEN, OWNED = [255, 194, 90], [73, 243, 101], [27, 27, 27]

# ============================================================= top level 1: Background (moved to Screen)
bg = E("F", "Background", 0, 960, 540, 1920, 1080, bg=[192, 92, 255, 0])
E("L", "Pattern", bg, 960, 540, 1920, 1080, img="K_PAT")

# ============================================================= top level 2: Content (1920 x 2160, goes into Board.Page)
content = E("F", "Content", 0, 960, 1080, 1920, 2160)
sb = E("F", "SplatsBehind", content, 960, 1080, 1920, 2160)
for n, (x, y, w, h, fr) in enumerate([(1006, 141, 190, 190, -18), (1866, 200, 104, 104, 0), (1828, 912, 159, 150, 10),
                                       (124, 1221, 190, 190, -18), (1866, 1280, 104, 104, 0), (1828, 1992, 159, 150, 10)], 1):
    E("L", "Splat%d" % n, sb, x, y, w, h, tint=GREEN, r=-fr, img="K_SPLAT")

# ---------------------------------------------------------------- Featured
F0 = (81.0, 97.0)
FW, FH = 871.68, 814.08
fe = R[426]
fdx, fdy = ABS[426][0] - F0[0], ABS[426][1] - F0[1]          # the import's Featured origin - the card box
f = E("F", "Featured", content, F0[0] + FW / 2, F0[1] + FH / 2, FW, FH)
kit("K_FeatBase", None, (0, 0), f, "Base")
kit("K_FeatPanel", None, (0, 0), f, "Panel")
kit("K_FeatPanel", None, (0, 0), f, "PanelShine", img="K_FeatPanelMask", v=0, imgT=0.1)    # CardShine's white silhouette (same box as Panel)
E("L", "SplatOnBorder", f, 925 - F0[0], 700 - F0[1], 120, 120, tint=GREEN, r=40.0, img="K_SPLAT")
copy(R[464], f, fdx, fdy)                                          # KoiAK
copy(R[465], f, fdx, fdy)                                          # KoiPistol
copy_tree(R[430], f, fdx, fdy)                                     # FeaturedTag > Shape, Label
hx, hy = ABS[433][0] - F0[0], ABS[433][1] - F0[1]
copy(child(433, "Title"), f, hx, hy)
copy(child(433, "Subtitle"), f, hx, hy)
rt = R[437]
rtx, rty = ABS[437][0] - F0[0], ABS[437][1] - F0[1]
i_rt = E("F", "RarityTag", f, rtx + rt["w"] / 2, rty + rt["h"] / 2, rt["w"], rt["h"])
for c in kids[437]:
    copy(c, i_rt)
copy(R[440], f, fdx, fdy)                                          # Includes
copy_tree(R[441], f, fdx, fdy)                                     # Timer > Pill (Frame, native), Clock, Label
pr = R[445]
px0, py0 = ABS[445][0] - F0[0], ABS[445][1] - F0[1]
i_pr = copy(pr, f, fdx, fdy)

def buy(src, parent, face, sel, splat, label, gem=None, dx=0.0, dy=0.0):
    """CONTRACT 3 price button: the flat box + Face / SelectedFace / OwnedFace / Splat / GemIcon / Label"""
    b = copy(src, parent, dx, dy, name="BuyBtn")
    fc = child(src["i"], "Face")
    E("L", "Face", b, fc["cx"], fc["cy"], fc["w"], fc["h"], tint=YEL, img=face)
    E("L", "SelectedFace", b, fc["cx"], fc["cy"], fc["w"], fc["h"], imgT=1, img=sel)
    E("L", "OwnedFace", b, fc["cx"], fc["cy"], fc["w"], fc["h"], v=0, tint=OWNED, img=face)
    E("L", "Splat", b, splat[0], splat[1], splat[2], splat[3], tint=YEL, imgT=1, r=splat[4], img="K_SPLAT")
    if gem:
        E("L", "GemIcon", b, gem["cx"], gem["cy"], gem["w"], gem["h"], v=0, img=gem["img"])
    copy(label, b)
    return b
buy(R[446], i_pr, "K_FACEF", "K_SELF", (-3.4, 36.8, 97.83, 95.69, -41.39), R[448],
    gem={"cx": 50, "cy": 35, "w": 40, "h": 40, "img": "R81"})
copy_tree(R[457], i_pr)                                            # OldPrice (Rotation -8) > Label, Strike
d = R[460]
i_d = copy(d, i_pr)                                                # Discount (Frame) > Shape, Label, both turned -2
st = R[461]
th = math.radians(st["r"])
for c in kids[461]:
    ox, oy = c["cx"] - st["w"] / 2, c["cy"] - st["h"] / 2
    cx = st["cx"] + ox * math.cos(th) - oy * math.sin(th)
    cy = st["cy"] + ox * math.sin(th) + oy * math.cos(th)
    copy(c, i_d, cx - c["cx"], cy - c["cy"], r=st["r"])
g = R[454]                                                         # GiftBtn: under Featured (CONTRACT), hidden
gx, gy = ABS[454][0] - F0[0], ABS[454][1] - F0[1]
i_g = E("B", "GiftBtn", f, gx + g["w"] / 2, gy + g["h"] / 2, g["w"], g["h"], v=0)
for c in kids[454]:
    copy(c, i_g)

# ---------------------------------------------------------------- the four card sections
SECTIONS = [("DailyDeals", 27, 28, 31, [(1017.6, 153)] * 0, [1017.6, 1311.6, 1605.6], 153, False),
            ("CratesBoosts", 102, 103, None, None, [1013.6, 1307.6, 1601.6], 578, False),
            ("GemPacks", 186, 187, None, None, [135.6, 429.6, 723.6, 1017.6, 1311.6], 1233, True),
            ("CoinPacks", 306, 307, None, None, [135.6, 429.6, 723.6, 1017.6, 1311.6], 1658, True)]
CW, CWW, CH = 258.4, 552.4, 345.12
SLOTS = {}
for name, si, hi, ri, _, xs, y, wide in SECTIONS:
    s = R[si]
    sx, sy = ABS[si]
    i_s = copy(s, content)
    copy_tree(R[hi], i_s)
    if ri:
        copy(R[ri], i_s)
    x0 = xs[0]
    x1 = xs[-1] + (CWW if wide else CW)
    i_c = E("F", "Cards", i_s, (x0 + x1) / 2 - sx, y + CH / 2 - sy, x1 - x0, CH)
    for n, x in enumerate(xs, 1):
        w = CWW if (wide and n == len(xs)) else CW
        SLOTS[(name, n)] = E("F", "Slot%d" % n, i_c, x - x0 + w / 2, CH / 2, w, CH)

# ============================================================= top level 3: board parts (first screen, 1080 space)
bb = R[24]
bx, by = ABS[24]
left = E("F", "Left", 0, bx + bb["w"] / 2, by + bb["h"] / 2, bb["w"], bb["h"])
copy_tree(bb, left, -bx, -by)
cn, gm = R[15], R[9]
(cx0, cy0), (gx0, gy0) = ABS[15], ABS[9]
x0, y0 = min(cx0, gx0), min(cy0, gy0)
x1, y1 = max(cx0 + cn["w"], gx0 + gm["w"]), max(cy0 + cn["h"], gy0 + gm["h"])
right = E("F", "Right", 0, (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0)
def counter(src, ox, oy, icon_box, holder_bottom):
    c = copy(src, right, ox - x0 - src["cx"] + src["w"] / 2, oy - y0 - src["cy"] + src["h"] / 2)
    for k2 in kids[src["i"]]:
        copy_tree(k2, c)
    gl = icon_box[0] + icon_box[2] * 0.2 - ox
    E("T", "Gain", c, gl + 70, holder_bottom + 6 + 31.19 / 2 - oy, 140, 31.19, v=0, ts=31.19, ax="L", t="+500")
    return c
counter(cn, cx0, cy0, (1414, 31, 49.5), 34.3 + 42.9)
counter(gm, gx0, gy0, (1640, 24, 61), 33.1 + 43.1)
sbar = R[21]
i_sb = copy(sbar, 0)
for c in kids[21]:
    copy(c, i_sb)
E("F", "FlyLayer", 0, 960, 540, 1920, 1080)
pop = E("F", "Pop", 0, 960, 540, 1920, 1080, v=0)
E("F", "Dim", pop, 960, 540, 1920, 1080, bg=[10, 4, 24, 1])
# --- GemConfirm (the panel box 640, 260, 640 x 560)
GC = (640.0, 260.0, 640.0, 560.0)
gc = E("F", "GemConfirm", pop, GC[0] + GC[2] / 2, GC[1] + GC[3] / 2, GC[2], GC[3])
o = (GC[0], GC[1])
def put(i, parent, origin, **over):
    return copy(R[i], parent, *rel(i, origin), **over)
def put_tree(i, parent, origin, **over):
    return copy_tree(R[i], parent, *rel(i, origin), **over)
put(468, gc, o)                                                    # Panel
put(469, gc, o)                                                    # Title
tile = put(470, gc, o)                                             # Tile > Plate (rounded square), Face, Item
copy(R[471], tile)
t = R[470]
E("F", "Face", tile, t["w"] / 2, t["h"] / 2, t["w"], t["h"], corner=16)
copy(R[472], tile)
put(473, gc, o)                                                    # Name
put(474, gc, o)                                                    # Sub (Figma's "Epic · Weapon Skin Crate")
put_tree(475, gc, o)                                               # Price > GemIcon, Label
od = put(478, gc, o)                                               # Odds > Title, List (rows from Templates.OddsRow)
copy(R[504], od)
rows = [R[i] for i in (479, 484, 489, 494, 499)]
ly0 = min(r["cy"] - r["h"] / 2 for r in rows)
ly1 = max(r["cy"] + r["h"] / 2 for r in rows)
E("F", "List", od, R[478]["w"] / 2, (ly0 + ly1) / 2, R[478]["w"], ly1 - ly0)
put_tree(505, gc, o)                                               # CancelBtn > Face, Label
put_tree(508, gc, o)                                               # BuyBtn > Face, GemIcon, Label
# --- GiftPicker (the panel box 650, 210, 620 x 660)
GP = (650.0, 210.0, 620.0, 660.0)
gp = E("F", "GiftPicker", pop, GP[0] + GP[2] / 2, GP[1] + GP[3] / 2, GP[2], GP[3])
o = (GP[0], GP[1])
put(514, gp, o)                                                    # Panel
put(515, gp, o)                                                    # Title
put(516, gp, o)                                                    # Sub ("Lotus · R$ 279")
se = put(517, gp, o)                                               # Search > Box (TextBox after the build), Icon
copy(R[518], se)
copy_tree(R[519], se)
pl = R[522]                                                        # the placeholder's text box -> Box's text area
rows = [R[i] for i in (523, 533, 543, 553)]
ry0 = min(r["cy"] - r["h"] / 2 for r in rows) + ABS[512][1] - o[1]
ry1 = max(r["cy"] + r["h"] / 2 for r in rows) + ABS[512][1] - o[1]
rx = R[523]["cx"] + ABS[512][0] - o[0]
E("F", "List", gp, rx, (ry0 + ry1) / 2, R[523]["w"], ry1 - ry0)
E("T", "Status", gp, rx, (ry0 + ry1) / 2, 520, 25.4, v=0, ts=25.4, color=[154, 154, 154, 0], t="No players found")
put_tree(561, gp, o)                                               # CancelBtn
# --- Toast (580, 880, 760 x 86)
TO = (580.0, 880.0, 760.0, 86.0)
to = E("F", "Toast", pop, TO[0] + TO[2] / 2, TO[1] + TO[3] / 2, TO[2], TO[3])
o = (TO[0], TO[1])
for i in (565, 566):
    put(i, to, o)
put(570, to, o)
put(571, to, o)
put_tree(567, to, o, name="ActionBtn")
# --- Bubble (1256.7, 782, 300 x 50)
BU = ABS[577] + (300.0, 50.0)
bu = E("F", "Bubble", pop, BU[0] + 150, BU[1] + 25, 300, 50)
o = (BU[0], BU[1])
put(578, bu, o)
put(579, bu, o)
# --- FocusRing: the Featured price box + 8 px, hidden, white 4 px ring + green glow + A / X / Y glyphs
fb = ABS[446]
ring = E("F", "FocusRing", 0, fb[0] - 8 + 271 / 2, fb[1] - 8 + 86 / 2, 271, 86, v=0, corner=16, stroke=[255, 255, 255, 0, 4, "O"])
E("F", "Glow", ring, 271 / 2, 86 / 2, 279, 94, corner=20, stroke=[73, 243, 101, 0.55, 10, "O"])
# the preview's pad glyphs (console.mp4): 40 px circles, A #3FB34F / X #3A7BD5 / Y #E2B100, white letters, a 3 px drop
for n, (glyph, colour) in enumerate((("A", [63, 179, 79]), ("X", [58, 123, 213]), ("Y", [226, 177, 0]))):
    gi = E("F", "Glyph" + glyph, ring, 271 + 30 + n * 48, 86 / 2, 40, 40, bg=colour + [0], corner=-1, shadows="{{0,3,0,0,0,0,0,0.55,0}}")
    E("T", "Label", gi, 20, 20, 30, 24, ts=24, t=glyph)

# ============================================================= top level 4: Templates (moved to Screen)
tp = E("F", "Templates", 0, 960, 540, 1920, 1080, v=0)
def card_template(name, src_i, plate_abs, size, plate_key, face_key, wide):
    """a card the binder clones into a slot: box = the plate (258.4 / 552.4 x 345.12)"""
    w = size
    c = E("F", name, tp, (180 if not wide else 760) + w / 2, 60 + CH / 2, w, CH)
    kit(plate_key, None, (0, 0), c, "Plate")
    fw = w - 2 * 3.835
    fc = E("F", "Face", c, 3.8 + (w - 7.67) / 2, 4.1 + 336.88 / 2, w - 7.67, 336.88)
    kit(face_key, None, (-3.8, -4.1), fc, "Art")
    src = R[src_i]
    sa = ABS[src_i]
    dx, dy = sa[0] - plate_abs[0], sa[1] - plate_abs[1]             # card group origin -> plate origin
    item = child(src_i, "Item")
    if item["k"] == "F":                                             # a flattened pile: Item = its Art picture
        art = kids[item["i"]][0]
        ia = ABS[art["i"]]
        E("L", "Item", fc, ia[0] - plate_abs[0] - 3.8 + art["w"] / 2, ia[1] - plate_abs[1] - 4.1 + art["h"] / 2, art["w"], art["h"], img=art["img"])
    else:
        copy(item, fc, dx - 3.8, dy - 4.1)
    tag = child(src_i, "Tag")
    st = tag
    while kids.get(st["i"]) and kids[st["i"]][0]["n"] in ("Inner", "Sticker"):
        st = kids[st["i"]][0]
    ta = ABS[tag["i"]]
    it = E("F", "Tag", c, ta[0] - plate_abs[0] + tag["w"] / 2, ta[1] - plate_abs[1] + tag["h"] / 2, tag["w"], tag["h"])
    for k2 in kids[st["i"]]:
        copy(k2, it)
    copy(child(src_i, "Name"), c, dx, dy)
    copy(child(src_i, "Sub"), c, dx, dy)
    b = child(src_i, "BuyBtn")
    gem = R[118]                                                     # the gem price's icon (Neon Arcade card)
    buy(b, c, "K_FACEC2", "K_SELC2", (-6.5, 25.1, 70, 73.02, -33.57), child(b["i"], "Label"),
        gem={"cx": gem["cx"], "cy": gem["cy"], "w": gem["w"], "h": gem["h"], "img": gem["img"]}, dx=dx, dy=dy)
    gb = child(src_i, "GiftBtn")
    i_g = E("B", "GiftBtn", c, gb["cx"] + dx, gb["cy"] + dy, gb["w"], gb["h"], v=0)
    for k2 in kids[gb["i"]]:
        copy(k2, i_g)
    # the x5 count splat (Quest Reroll), box relative to that card's plate (1601.6, 578)
    cs = R[183]
    ca = ABS[183]
    i_cs = E("F", "CountSplat", c, ca[0] - 1601.6 + cs["w"] / 2, ca[1] - 578 + cs["h"] / 2, cs["w"], cs["h"], v=0)
    a = R[184]
    E("L", "Shape", i_cs, a["cx"], a["cy"], a["w"], a["h"], tint=GREEN, r=-10.41, img="K_SPLAT")
    copy(R[185], i_cs, name="Label")
    return c
card_template("Card", 33, (1017.6, 153.0), CW, "K_Plate_Epic", "K_Face_Epic", False)
card_template("CardWide", 280, (1311.6, 1233.0), CWW, "K_PlateWide_Rare", "K_FaceWide_Rare", True)
# Rarities: five frames holding the four card pictures each (the binder copies Image) + Main / Back attributes
rr = E("F", "Rarities", tp, 960, 700, 1600, 360)
for n, r in enumerate(("Common", "Uncommon", "Rare", "Epic", "Legendary")):
    fr = E("F", r, rr, 160 + n * 320, 180, 300, 352)
    pics = [("K_Plate_" + r, "Plate"), ("K_Face_" + r, "Face"), ("K_PlateWide_" + r, "PlateWide"), ("K_FaceWide_" + r, "FaceWide")]
    for key, nm in pics:
        m = META[key]
        sc = min(1.0, 300 / m["w1"])
        E("L", nm, fr, 150, 176, m["w1"] * sc, m["h1"] * sc, img=key)
    if r == "Legendary":   # CardShine's white silhouettes of the Legendary faces (the soft shadow left out), same boxes
        for key, nm, img in (("K_Face_Legendary", "Shine", "K_ShineLegendary"), ("K_FaceWide_Legendary", "ShineWide", "K_ShineWideLegendary")):
            m = META[key]
            sc = min(1.0, 300 / m["w1"])
            E("L", nm, fr, 150, 176, m["w1"] * sc, m["h1"] * sc, img=img)
# Tags: EPIC, LEGENDARY, NEW, POPULAR, BEST VALUE (Shape + Label)
tg = E("F", "Tags", tp, 960, 940, 900, 60)
def tag_from(sticker_i, name, x):
    st = R[sticker_i]
    t_ = E("F", name, tg, x, 30, st["w"], st["h"])
    for k2 in kids[sticker_i]:
        copy(k2, t_)
    return t_
tag_from(54, "EPIC", 80)
leg = E("F", "LEGENDARY", tg, 250, 30, 121, 31)
kit("K_TagLegendary", None, (0, 0), leg, "Shape")
E("T", "Label", leg, 60.5, 15.5, 132.3, 23.1, ts=23.1, t="LEGENDARY")
tag_from(99, "NEW", 420)
tag_from(153, "POPULAR", 580)
tag_from(180, "BEST VALUE", 750)
# Piles (gem / coin pictures) and Items (crate / reroll pictures); attributes CardCenter / CardSize set after the build
FW, FWW, FH2 = 250.73, 544.73, 336.88
PILES = [("Gem", [198, 219, 240, 266, 287]), ("Coin", [318, 339, 360, 386, 407])]
PLATES = {"Gem": [(135.6 + 294 * k, 1233.0) for k in range(4)] + [(1311.6, 1233.0)],
          "Coin": [(135.6 + 294 * k, 1658.0) for k in range(4)] + [(1311.6, 1658.0)]}
def face_box(i, plate):
    a, pa = R[i], ABS[i]
    return pa[0] - plate[0] - 3.8 + a["w"] / 2, pa[1] - plate[1] - 4.1 + a["h"] / 2, a["w"], a["h"]
pl = E("F", "Piles", tp, 1100, 700, FW, FH2)
for kind, ids in PILES:
    for n, i in enumerate(ids, 1):
        cx, cy, w, h = face_box(i, PLATES[kind][n - 1])
        k = FW / FWW if n == 5 else 1.0          # the wide face's Scale values, in this small-face frame
        E("L", "%s%d" % (kind, n), pl, cx * k, cy, w * k, h, img=R[i]["img"])
it = E("F", "Items", tp, 1400, 700, FW, FH2)
for nm, i, plate in (("NeonArcade", 113, (1013.6, 578.0)), ("CosmicVault", 135, (1307.6, 578.0)), ("QuestReroll", 162, (1601.6, 578.0))):
    cx, cy, w, h = face_box(i, plate)
    E("L", nm, it, cx, cy, w, h, img=R[i]["img"])
E("L", "Gem", tp, 1300, 380, 49.8, 49.8, r=15.0, img=R[14]["img"])
E("L", "Coin", tp, 1400, 380, 49.6, 49.6, img=R[20]["img"])
# OddsRow (Dot, Rarity, Percent, Bar > Fill): the Common row; Bar = the track (Common's 134.6 px), Fill = 100 %
r1 = R[479]
orow = E("F", "OddsRow", tp, 1500, 460, r1["w"], r1["h"])
copy(R[480], orow)
copy(R[481], orow)
copy(R[482], orow)
bar = R[483]
ib = E("F", "Bar", orow, bar["cx"], bar["cy"], bar["w"], bar["h"], corner=5)
E("F", "Fill", ib, bar["w"] / 2, bar["h"] / 2, bar["w"], bar["h"], bg=[233, 233, 233, 0], corner=5)
# PlayerRow (ImageButton: Headshot, Name, Handle, Owned hidden, GiftPill, Pose): Figma's row 2 (the plain look)
r2 = R[533]
prow = E("B", "PlayerRow", tp, 1500, 560, r2["w"], r2["h"], bg=[255, 255, 255, 0.94], corner=12)
av = R[535]
E("L", "Headshot", prow, av["cx"], av["cy"], av["w"], av["h"], bg=[58, 168, 255, 0], corner=-1)
copy(R[538], prow)
copy(R[539], prow, name="Handle")
ow = R[560]
copy(ow, prow, v=0)
gpill = R[540]
i_gp = E("F", "GiftPill", prow, gpill["cx"], gpill["cy"], gpill["w"], gpill["h"])
for k2 in kids[540]:
    copy(k2, i_gp)

PLACE = {}
for kind, ids in PILES:
    for n, i in enumerate(ids, 1):
        a, pa, pl_ = R[i], ABS[i], PLATES[kind][n - 1]
        PLACE["Piles.%s%d" % (kind, n)] = [round(pa[0] - pl_[0] - 3.8 + a["w"] / 2, 2), round(pa[1] - pl_[1] - 4.1 + a["h"] / 2, 2), a["w"], a["h"]]
for nm, i, pl_ in (("NeonArcade", 113, (1013.6, 578.0)), ("CosmicVault", 135, (1307.6, 578.0)), ("QuestReroll", 162, (1601.6, 578.0))):
    a, pa = R[i], ABS[i]
    PLACE["Items." + nm] = [round(pa[0] - pl_[0] - 3.8 + a["w"] / 2, 2), round(pa[1] - pl_[1] - 4.1 + a["h"] / 2, 2), a["w"], a["h"]]
src = "{\n" + ",\n".join(out) + "\n}\n"
open("code/plan_template.lua", "w", encoding="utf-8").write(src)
data = src.encode("utf-8"); h = 0
for b in data:
    h = (h * 31 + b) % 2**32
keys = sorted(set(re.findall(r'img="([^"]+)"', src)))
json.dump({"slots": {"%s.Slot%d" % k: v for k, v in SLOTS.items()}, "keys": keys, "place": PLACE}, open("template_info.json", "w"), indent=1)
print("plan_template.lua:", len(out), "elements,", len(data), "bytes, checksum", h, "|", len(keys), "picture keys")
