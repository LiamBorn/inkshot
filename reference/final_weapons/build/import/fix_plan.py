"""plan_raw.lua (the planner's plan, hash-checked) -> plan_fixed.lua: the CONTRACT's template tree.

Changes (every part keeps its Figma board position unless noted):
 1. Board origin = Base Color: the planner measured top-level parts from the group (59 px further left); planlib moves
    them onto the board.
 2. Background (Pattern) = exactly the board, 0..1920 x 0..1080 (post_prepare.py composites Base Color #2FDD78 under
    the pattern picture, R1); post-build moves it from Board to Final (ScaleType Crop).
 3. Grid = the preview's grid view (BOARD.gridClip 40, 268, 640 x 690); Fade first and hidden (in Figma it lies
    under the opaque Base Color, so it draws nothing); SplatsBehind (Figma 1655:47's box) with SplatTR / SplatBR /
    SplatBL: one shared white splat picture S1 (the raw Map Voting splat c0c1118a, ALPHA mask) at the Figma centres,
    sizes and turns (Roblox Rotation = -Figma rotation). Cards keep Figma's z order: Card2, Card3, Card4, Card1 (Card1's
    name tag hangs over Card4).
 4. Cards: Card1's button box = its plate (61, 287, 200 x 217, the Selected look); Tag = the dark tag picture holding
    Label (the Tag EPIC / Featured wrappers removed); Card1 NameTag = the cyan tag picture holding Label; Card1 Edge
    (new, under Plate) = the white 3 px outline, split from the plate picture by post_prepare.py (E1), and Plate = the
    plate's fill only, white (R30 cropped to the plate + 1 px), tint #4D4D4D; Faces are white + black shadow
    (post_prepare.py), tinted with the rarity face colour; Lock (Card3, Card4) = a Frame the size of the card holding
    Shade, Icon, Price, Coin; Price loses its 1 px drop shadow (it hides under the black outline) so it stays one
    TextLabel.
 5. Tabs = the four tab shapes' box (72, 217, 627 x 47). Each tab ImageButton IS its white tab-shape picture (tinted:
    PRIMARY #FFFFFF, the others #171513), holding Label (+ PRIMARY: Splat first = lowest child, then Texture).
 6. TestBtn IS the white TEST shape, holding Splat (hidden, first), Texture, Label. BackBtn IS the red shape. Side's
    SkinsBtn / PassivesBtn / BuyBtn ARE their shapes (BuyBtn hidden, Coin then Label); PlusBtn (Coins, Gems) IS its
    picture.
 7. Stats: BorderSplat (S1, Rotation 40) first, then PanelLeft, PanelRight, Stat1-6. Stats moves to its Figma z spot
    (after Tabs, before Stage).
 8. Text boxes widened for the game's longer texts, glyphs where Figma draws them:
    Title 683 wide from its left (the preview's roll box); ItemName 448 centred (the preview's name box); tab labels
    130 centred; BACK 200; TEST 200; Kills Caption left-aligned at 947, 125 wide; Count 82.5 centred; SKINS /
    PASSIVES 150 centred; BUY label 100 from its left; Message 212 centred on Side; stat Labels centred, 180 wide
    (the left-aligned ones re-centred along their 2.5 deg slant); stat Values centred on their Figma box, 197 wide.
"""
import math, sys
sys.path.insert(0, ".")
from planlib import Plan

P = Plan("plan_raw.lua")
F = P.find
WHITE = [255, 255, 255]

# ---------------------------------------------------------------- 2. Background
bg = F("Background")
P.set_box(bg, 0, 0, 1920, 1080)

# ---------------------------------------------------------------- 3. Grid, Fade, SplatsBehind
grid = F("Grid")
P.set_box(grid, 40, 268, 640, 690)
fade = F("Grid/Fade")
fade["v"] = 0
P.move_first(fade, grid)


def splat(after, parent, name, cx, cy, w, h, r, visible=True):
    e = P.new(after, parent, k="L", n=name, img="S1", tint=WHITE)
    if not visible:
        e["v"] = 0
    e["X"], e["Y"], e["w"], e["h"] = cx - w / 2, cy - h / 2, w, h
    e["r"] = r
    return e


behind = P.new(fade, grid, k="F", n="SplatsBehind")
behind["X"], behind["Y"], behind["w"], behind["h"] = 6.1, 232.8, 727.1, 557.9
tr = splat(behind, behind, "SplatTR", 668.05, 298.05, 110, 110, -12)
br = splat(tr, behind, "SplatBR", 250.0, 702.95, 159, 150, -10)   # FILL on 159 x 150: post-build sets ScaleType Crop
bl = splat(br, behind, "SplatBL", 88.0, 687.0, 130, 130, 18)

# ---------------------------------------------------------------- 4. cards
for name in ("Card2", "Card3", "Card4", "Card1"):
    card = F("Grid/" + name)
    tag = P.find("Tag", card["i"])
    epic = P.find("TagEPIC", tag["i"])
    feat = P.find("Featured", epic["i"])
    panel = P.find("TagPanel", feat["i"])
    label = P.find("Label", feat["i"])
    label["p"] = tag["i"]
    P.absorb(tag, panel, kind="L")
    P.delete(feat)
    P.delete(epic)
    face = P.find("Face", card["i"])
    plate = P.find("Plate", card["i"])
    if name in ("Card3", "Card4"):
        kids = [e for e in P.children(card["i"]) if e["n"] in ("Shade", "Icon", "Price", "Coin")]
        lock_shade = [e for e in kids if e["n"] == "Shade"][-1]   # the card-sized one (after the face Shade)
        parts = [lock_shade] + [e for e in kids if e["n"] in ("Icon", "Price", "Coin")]
        lock = P.new(P.subtree(tag)[-1], card, k="F", n="Lock")       # after the Tag and its Label
        lock["X"], lock["Y"], lock["w"], lock["h"] = card["X"], card["Y"], card["w"], card["h"]
        anchor = lock
        for part in parts:
            part["p"] = lock["i"]
            P.move_after(part, anchor)
            anchor = part
            if part["n"] == "Price":
                part.pop("tshadow", None)

# Card1: the Selected look
c1 = F("Grid/Card1")
P.set_box(c1, 61, 287, 200, 217)
name_tag = P.find("NameTag", c1["i"])
P.absorb(name_tag, P.find("Button", name_tag["i"]), kind="L")
# z: Edge, Plate, Face, Shade, Texture, Render, Tag, NameTag (the contract's order; NameTag over the gun picture)
P.move_after(name_tag, P.find("Tag", c1["i"]))
plate1 = P.find("Plate", c1["i"])
edge = P.new(c1, c1, k="L", n="Edge", img="E1", tint=WHITE)          # first child = lowest
edge["X"], edge["Y"], edge["w"], edge["h"] = plate1["X"], plate1["Y"], plate1["w"], plate1["h"]
P.set_box(plate1, plate1["X"] + 3, plate1["Y"] + 3, plate1["w"] - 6, plate1["h"] - 6)   # the fill + 1 px (R30 cropped)
plate1["tint"] = [77, 77, 77]
FACE = {"Card1": [233, 233, 233], "Card2": [1, 245, 17], "Card3": [1, 146, 245], "Card4": [188, 1, 245]}
for name, col in FACE.items():
    P.find("Face", F("Grid/" + name)["i"])["tint"] = col

# ---------------------------------------------------------------- 5. Tabs
tabs = F("Tabs")
P.set_box(tabs, 72, 217, 627, 47)
for name in ("PrimaryTab", "SecondaryTab", "UtilityTab", "AbilityTab"):
    t = P.find(name, tabs["i"])
    P.absorb(t, P.find("Panel", t["i"]), kind="B")
    lab = P.find("Label", t["i"])
    cx = lab["X"] + lab["w"] / 2
    lab["X"], lab["w"] = cx - 65, 130
prim = P.find("PrimaryTab", tabs["i"])
splat(prim, prim, "Splat", 50.65, 241.65, 110.02, 110.02, -5.16)       # first child: under Texture and Label

# ---------------------------------------------------------------- 6. buttons
test = F("TestBtn")
P.absorb(test, P.find("Panel", test["i"]), kind="B")
splat(test, test, "Splat", 870.25, 885.25, 194.04, 194.04, -5.16, visible=False)
back = F("BackBtn")
P.absorb(back, P.find("Panel", back["i"]), kind="B")
side = F("Side")
for name in ("SkinsBtn", "PassivesBtn", "BuyBtn"):
    b = P.find(name, side["i"])
    P.absorb(b, P.find("Panel", b["i"]), kind="B")
buy = P.find("BuyBtn", side["i"])
P.move_first(P.find("Coin", buy["i"]), buy)
for sec in ("Coins", "Gems"):
    plus = P.find(sec + "/PlusBtn")
    P.absorb(plus, P.find("Art", plus["i"]), kind="B")

# ---------------------------------------------------------------- 7. Stats
stats = F("Stats")
splat(stats, stats, "BorderSplat", 1845.95, 667.95, 104, 104, 40)
P.move_after(stats, tabs)

# ---------------------------------------------------------------- 8. texts


def widen_keep_left(e, w):
    e["w"] = w


def widen_keep_centre(e, w):
    cx = e["X"] + e["w"] / 2
    e["X"], e["w"] = cx - w / 2, w


def node_width(e):
    return (e["w"] - 4) / 1.06          # the planner's one-line box: node width x 1.06 + 4


widen_keep_left(F("Title"), 683)
widen_keep_centre(F("ItemName"), 448)
widen_keep_centre(F("BackBtn/Label"), 200)
widen_keep_centre(F("TestBtn/Label"), 200)
cap = F("Kills/Caption")
cap["ax"] = "L"
cap["X"], cap["w"] = 947, 125
widen_keep_centre(F("Kills/Count"), 82.5)
for name in ("SkinsBtn", "PassivesBtn"):
    lab = F("Side/%s/Label" % name)
    cx = lab["X"] + node_width(lab) / 2
    lab.pop("ax", None)
    lab["X"], lab["w"] = cx - 75, 150
widen_keep_left(F("Side/BuyBtn/Label"), 100)
msg = F("Side/Message")
cx = msg["X"] + node_width(msg) / 2
msg.pop("ax", None)
msg["X"], msg["w"] = cx - 106, 212
for i in range(1, 7):
    st = F("Stats/Stat%d" % i)
    lab = P.find("Label", st["i"])
    if lab.get("ax") == "L":   # re-centre on the Figma text box, along the slant
        d = (node_width(lab) - lab["w"]) / 2
        r = math.radians(lab.get("r", 0))
        lab["X"] += d * math.cos(r)
        lab["Y"] += d * math.sin(r)
        lab.pop("ax")
    widen_keep_centre(lab, 180)
    val = P.find("Value", st["i"])
    assert val.get("ax") == "L"
    cx = val["X"] + node_width(val) / 2
    val.pop("ax")
    val["X"], val["w"] = cx - 98.5, 197

P.save("plan_fixed.lua")
print("plan_fixed.lua:", len(P.els), "parts")
for e in P.els:
    depth, q = 0, e
    while q["p"]:
        q = P.by[q["p"]]
        depth += 1
    print("  " * depth + "%s %s [%.1f, %.1f, %.1f x %.1f]%s%s%s" % (e["n"], e["k"], e["X"], e["Y"], e["w"], e["h"],
          " img=" + e["img"] if "img" in e else "", " r=%g" % e["r"] if e.get("r") else "", " HIDDEN" if e.get("v") == 0 else ""))
