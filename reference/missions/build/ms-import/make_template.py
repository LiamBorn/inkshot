"""Generate template.lua: the runtime template StarterGui.UI.Drafts.PassScreen_Missions (CONTRACT section 2).

Every box comes from the import's plan (plan_fixed.lua: board px, origin = FinalChallanges' Base Color) or from
the plan's numbers (PLAN.md section 5d splats, the preview's BOARD), every picture from uploads.json (the import's
R-pictures and the kit's T-pictures, make_kit_art.py). The Board is 1920 x 1080 offset px under a UIScale "Fit"
(MissionsLayout sets it); every other GuiObject is AnchorPoint 0.5, 0.5 with a Scale size of its parent.

run: python3 make_template.py  -> template.lua (+ prints its size and checksum, h = (h * 31 + byte) % 2^32)
"""
import json, re

PLAN = [l.strip().rstrip(",") for l in open("plan_fixed.lua", encoding="utf-8") if l.strip()]
UP = json.load(open("uploads.json"))
ASSETS = json.load(open("assets.json"))          # every R key (merged ones too) -> id
KIT = json.load(open("kit/kit_art.json"))
SPLAT_IMG = "rbxassetid://104354803303416"        # MapVotingScreen.Screen.Templates.VoterSplat.Splat (white)

GREEN, RED, PINK = (73, 243, 101), (255, 61, 94), (243, 73, 110)


# ------------------------------------------------------------------ the plan, with absolute board boxes
def num(l, k):
    m = re.search(r"[{,]" + k + r"=([-\d.]+)", l)
    return float(m.group(1)) if m else None


def strf(l, k):
    m = re.search(r"[{,]" + k + r"=\"((?:[^\"\\]|\\.)*)\"", l)
    return m.group(1) if m else None


def nums(l, k):
    m = re.search(r"[{,]" + k + r"=\{([-\d.,]+)\}", l)
    return [float(v) for v in m.group(1).split(",")] if m else None


E = {}
for l in PLAN:
    e = {"i": int(num(l, "i")), "p": int(num(l, "p")), "k": strf(l, "k"), "n": strf(l, "n"),
         "cx": num(l, "cx"), "cy": num(l, "cy"), "w": num(l, "w"), "h": num(l, "h"), "r": num(l, "r") or 0,
         "img": strf(l, "img"), "tint": nums(l, "tint"), "t": strf(l, "t"), "ts": num(l, "ts"), "ax": strf(l, "ax") or "C",
         "color": nums(l, "color"), "imgT": num(l, "imgT") or 0}
    par = E.get(e["p"])
    px, py = (par["x"], par["y"]) if par else (0.0, 0.0)
    e["x"], e["y"] = px + e["cx"] - e["w"] / 2, py + e["cy"] - e["h"] / 2
    E[e["i"]] = e


def box(i):
    e = E[i]
    return [e["x"], e["y"], e["w"], e["h"]]


def grow(b, d, dy=0.0):
    return [b[0] - d, b[1] - d + dy, b[2] + 2 * d, b[3] + 2 * d]


def centred(cx, cy, w, h):
    return [cx - w / 2, cy - h / 2, w, h]


def rid(key):
    if key in UP:
        return UP[key]
    return ASSETS[key]


# ------------------------------------------------------------------ the node list
N, BY = [], {}
BOARD = [0.0, 0.0, 1920.0, 1080.0]


def node(path, cls, b=None, scale=None, **props):
    """b: absolute board box [x, y, w, h]; scale: explicit (px, py, sx, sy) of the parent instead."""
    n = {"path": path, "cls": cls, "box": b, "scale": scale, "props": props, "deco": []}
    N.append(n)
    BY[path] = n
    return n


def deco(path, cls, **props):
    BY[path]["deco"].append((cls, props))


def text_from(i, **over):
    e = E[i]
    p = {"Text": e["t"], "ax": e["ax"], "color": tuple(int(c) for c in e["color"][:3]) if e["color"] else (255, 255, 255),
         "TextTransparency": e["color"][3] if e["color"] else 0, "FitLine": True}
    p.update(over)
    return p


def pic(i, **over):
    e = E[i]
    p = {"Image": rid(e["img"])}
    if e["tint"]:
        p["ImageColor3"] = tuple(int(c) for c in e["tint"])
    if e["imgT"]:
        p["ImageTransparency"] = e["imgT"]
    if e["r"]:
        p["Rotation"] = e["r"]
    p.update(over)
    return p


def splat(path, cx, cy, w, h, figma_turn, colour=GREEN, crop=False, **over):
    p = {"Image": SPLAT_IMG, "ImageColor3": colour, "Rotation": -figma_turn}
    if crop:
        p["ScaleType"] = "Crop"
    p.update(over)
    return node(path, "ImageLabel", centred(cx, cy, w, h), **p)


M = "Missions"
B = M + ".Board"
node(M, "Frame", scale=(0.5, 0.5, 1, 1))
node(M + ".Background", "Frame", scale=(0.5, 0.5, 1, 1), BackgroundColor3=(255, 200, 92), BackgroundTransparency=0)
node(M + ".Background.Pattern", "ImageLabel", scale=(0.5, 0.5, 1, 1), Image=UP["Pattern"], ImageColor3=(0, 0, 0), ScaleType="Crop")
node(B, "Frame", b=BOARD)                                    # offset 1920 x 1080 (special-cased in Lua)
deco(B, "UIScale", Name="Fit", Scale=1)
deco(B, "UIAspectRatioConstraint", AspectRatio=16 / 9)

# --- corner splats behind the list (PLAN 5d; FinalChallanges ids 1598:499 / 502 / 505)
node(B + ".SplatsBehind", "Frame", b=BOARD)
splat(B + ".SplatsBehind.SplatTL", 674.7, 252.7, 190, 190, -18)
splat(B + ".SplatsBehind.SplatTR", 1650, 246, 130, 130, 75)
splat(B + ".SplatsBehind.SplatBR", 1806.5, 981, 159.1, 149.9, 28.6, crop=True)

# --- the left column
L = B + ".Left"
node(L, "Frame", b=BOARD)
node(L + ".RewardPanel", "ImageLabel", box(9), **pic(9))
splat(L + ".SplatBL", 675.5, 983.5, 120, 120, -40)
node(L + ".Rail", "Frame", [0, 0, 440, 1080], ClipsDescendants=True)
splat(L + ".Rail.DailySplat", 34, 781, 147, 147, 9)
node(L + ".NextLabel", "TextLabel", box(13), **text_from(13))
node(L + ".NextName", "TextLabel", box(14), **text_from(14))
ring = box(15)
R = L + ".Ring"
node(R, "Frame", ring)
node(R + ".Glow", "ImageLabel", grow(ring, KIT["RingGlow"]["pad"]), Image=UP["RingGlow"], ImageColor3=PINK, ImageTransparency=0.4)
node(R + ".Track", "ImageLabel", box(16), **pic(16))
half_w = ring[2] / 2
P18 = 18 / 19
node(R + ".ArcLeft", "Frame", [ring[0], ring[1], half_w, ring[3]], ClipsDescendants=True)
node(R + ".ArcLeft.Half", "ImageLabel", scale=(1, 0.5, 2, 1), Image=UP["RingArc"])
deco(R + ".ArcLeft.Half", "UIGradient", Rotation=round(180 + 180 * min(1, max(0, 2 * P18 - 1)), 2), Cut=True)
node(R + ".ArcRight", "Frame", [ring[0] + half_w, ring[1], half_w, ring[3]], ClipsDescendants=True)
node(R + ".ArcRight.Half", "ImageLabel", scale=(0, 0.5, 2, 1), Image=UP["RingArc"])
deco(R + ".ArcRight.Half", "UIGradient", Rotation=round(180 * min(1, max(0, 2 * P18)), 2), Cut=True)
node(R + ".Portrait", "ImageLabel", box(18), **pic(18))
deco(R + ".Portrait", "UICorner", CornerRadius=("scale", 0.5))
node(R + ".PortraitRing", "Frame", box(19))
deco(R + ".PortraitRing", "UICorner", CornerRadius=("scale", 0.5))
deco(R + ".PortraitRing", "UIStroke", Color=(255, 255, 255), Thickness=3.84, Position="Inner")
pill = box(20)
node(L + ".CountPill", "Frame", pill)
node(L + ".CountPill.Art", "ImageLabel", box(21), **pic(21))
node(L + ".CountPill.Label", "TextLabel", box(22), **text_from(22))
tag = box(23)
node(L + ".ClaimableTag", "Frame", tag)
node(L + ".ClaimableTag.Glow", "ImageLabel", grow(tag, KIT["ClaimableGlow"]["pad"]), Image=UP["ClaimableGlow"], ImageColor3=GREEN, ImageTransparency=0.61)
node(L + ".ClaimableTag.Art", "ImageLabel", box(25), **pic(25))
node(L + ".ClaimableTag.Label", "TextLabel", box(26), **text_from(26))
daily = box(28)
D = L + ".DailyBtn"
node(D, "ImageButton", daily)
node(D + ".Glow", "ImageLabel", grow(daily, KIT["DailyGlow"]["pad"]), Image=UP["DailyGlow"], ImageColor3=GREEN, ImageTransparency=0.61)
node(D + ".Art", "ImageLabel", daily, Image=UP["DailyArt"], ImageColor3=GREEN)
node(D + ".Texture", "ImageLabel", box(30), **pic(30))
node(D + ".Label", "TextLabel", box(31), **text_from(31))
node(D + ".TimerPill", "Frame", box(32), BackgroundColor3=(19, 19, 19), BackgroundTransparency=0)
deco(D + ".TimerPill", "UICorner", CornerRadius=("scale", 0.5))
node(D + ".TimerPill.Clock", "ImageLabel", box(34), **pic(34))
node(D + ".TimerPill.Time", "TextLabel", box(35), **text_from(35))
RS = L + ".ResetBtn"
node(RS, "ImageButton", box(36))
node(RS + ".Art", "ImageLabel", box(37), **pic(37))
node(RS + ".Label", "TextLabel", box(38), **text_from(38))
node(RS + ".Sure", "Frame", box(39), Visible=False)
node(RS + ".Sure.Art", "ImageLabel", box(40), **pic(40))
node(RS + ".Sure.Label", "TextLabel", box(41), **text_from(41))
node(RS + ".TimerPill", "Frame", box(42), BackgroundColor3=(19, 19, 19), BackgroundTransparency=0)
deco(RS + ".TimerPill", "UICorner", CornerRadius=("scale", 0.5))
node(RS + ".TimerPill.Clock", "ImageLabel", box(44), **pic(44))
node(RS + ".TimerPill.Time", "TextLabel", box(45), **text_from(45))
back = box(239)
BK = L + ".BackBtn"
node(BK, "ImageButton", back)
node(BK + ".Glow", "ImageLabel", grow(box(240), KIT["BackGlow"]["pad"]), Image=UP["BackGlow"], ImageColor3=RED, ImageTransparency=0.61)
node(BK + ".Art", "ImageLabel", box(240), **pic(240))
node(BK + ".Label", "TextLabel", box(241), **text_from(241))

# --- the centre: sub tabs + the list
C = B + ".Centre"
node(C, "Frame", b=BOARD)
S = C + ".SubTabs"
node(S, "Frame", box(46))
splat(S + ".TabSplat", 1244 + 8, 95 + 34, 120, 120, 9)        # BOARD.sub.splat: the open tab's left end
texture = box(50)                                             # 1243.1, 94.15: the open tab's halftone
artoff = box(53)                                              # 909.05, 97.1: REWARDS' dark panel (+ its shadow)
for name, x, open_ in (("RewardsBtn", 916.0, False), ("ChallengesBtn", 1244.0, True)):
    tb = [x, 95.0, 306.0, 75.0]                               # BOARD.sub.act: every tab keeps the open box
    T = S + "." + name
    node(T, "ImageButton", tb)
    node(T + ".Glow", "ImageLabel", grow(tb, KIT["SubGlow"]["pad"]), Image=UP["SubGlow"], ImageColor3=GREEN, ImageTransparency=0.61 if open_ else 1)
    node(T + ".ArtOff", "ImageLabel", [x + (artoff[0] - 916.05), artoff[1], artoff[2], artoff[3]], Image=rid("R22"), ImageTransparency=1 if open_ else 0)
    node(T + ".ArtOn", "ImageLabel", tb, Image=UP["SubArt"], ImageColor3=GREEN, ImageTransparency=0 if open_ else 1)
    node(T + ".Texture", "ImageLabel", [x + (texture[0] - 1244.0), texture[1], texture[2], texture[3]], Image=rid("R21"), ImageTransparency=0 if open_ else 1)
    if open_:
        node(T + ".Label", "TextLabel", box(51), **text_from(51))
    else:
        node(T + ".Label", "TextLabel", box(54), **text_from(54))
LS = C + ".List"
node(LS, "Frame", [646, 190, 1205, 890], ClipsDescendants=True)   # the preview's clip: list x - 30, 190 .. 1080
for name, vis in (("Challenges", True), ("Rewards", False)):
    node(LS + "." + name, "ScrollingFrame", scale=(0.5, 0.5, 1, 1), Visible=vis)

# --- the right: coins + gems
RT = B + ".Right"
node(RT, "Frame", b=BOARD)
for name, base, holder, plus, plus_holder, plus_icon, amount, icon in (
        ("Coins", 249, 250, 251, 252, 253, 254, 255), ("Gems", 242, 243, 244, 245, 246, 247, 248)):
    G = RT + "." + name
    node(G, "Frame", box(base))
    node(G + ".Holder", "ImageLabel", box(holder), **pic(holder))
    node(G + ".PlusBtn", "ImageButton", box(plus))
    node(G + ".PlusBtn.Holder", "ImageLabel", box(plus_holder), **pic(plus_holder))
    node(G + ".PlusBtn.Icon", "ImageLabel", box(plus_icon), **pic(plus_icon))
    node(G + ".Amount", "TextLabel", box(amount), **text_from(amount))
    node(G + ".Icon", "ImageLabel", box(icon), **pic(icon))

# --- layers
node(B + ".FlyLayer", "Frame", b=BOARD)
claim0 = box(121)
fr = grow(claim0, 6)
node(B + ".FocusRing", "Frame", fr, Visible=False)
deco(B + ".FocusRing", "UICorner", CornerRadius=("offset", 8))
deco(B + ".FocusRing", "UIStroke", Color=(255, 255, 255), Thickness=4, Position="Outer")
node(B + ".FocusRing.Glow", "ImageLabel", grow(fr, 12), Image=UP["FocusGlow"], ImageColor3=GREEN, ImageTransparency=0.3,
     ScaleType="Slice", SliceCenter=tuple(KIT["FocusGlow"]["slice"]), SliceScale=0.5)

# --- templates (cloned by the binder)
TP = B + ".Templates"
node(TP, "Frame", b=BOARD, Visible=False)
st = box(57)                                                  # SPECIAL CHALLENGES: 671.1, 199.05, 289 x 40.1
node(TP + ".SectionTag", "Frame", st)
# ArtDaily and Glow are in Scale of the DAILY tag (287 x 38): the binder sizes SectionTag per kind (BOARD.list.heads)
gp = KIT["TagDailyGlow"]["pad"]
node(TP + ".SectionTag.Glow", "ImageLabel", scale=(0.5, 0.5, 1 + 2 * gp / 287, 1 + 2 * gp / 38), Image=UP["TagDailyGlow"], ImageColor3=GREEN, ImageTransparency=1)
node(TP + ".SectionTag.Art", "ImageLabel", box(58), **pic(58))
node(TP + ".SectionTag.ArtDaily", "ImageLabel", scale=(0.5, 0.5, 1, 1), Image=UP["TagDailyArt"], ImageColor3=GREEN, Visible=False)
node(TP + ".SectionTag.Label", "TextLabel", box(59), **text_from(59))
card = box(106)
CD = TP + ".Card"
node(CD, "Frame", card)
node(CD + ".Shadow", "ImageLabel", grow(card, KIT["CardShadow"]["pad"], KIT["CardShadow"]["offsetY"]), Image=UP["CardShadow"],
     ImageColor3=(0, 0, 0), ImageTransparency=0.7, ScaleType="Slice", SliceCenter=tuple(KIT["CardShadow"]["slice"]), SliceScale=0.5)
node(CD + ".Face", "ImageLabel", card, Image=UP["CardFace"], ImageColor3=(40, 40, 40), ScaleType="Slice",
     SliceCenter=tuple(KIT["CardFace"]["slice"]), SliceScale=0.5)
node(CD + ".Stripe", "Frame", box(108), BackgroundColor3=GREEN, BackgroundTransparency=0)
node(CD + ".Title", "TextLabel", box(109), **text_from(109))
node(CD + ".Bar", "Frame", box(111), BackgroundColor3=(21, 21, 21), BackgroundTransparency=0)
deco(CD + ".Bar", "UICorner", CornerRadius=("offset", 1.92))
node(CD + ".Bar.Fill", "Frame", scale=(0.5, 0.5, 1, 1), BackgroundColor3=(255, 255, 255), BackgroundTransparency=0)
deco(CD + ".Bar.Fill", "UICorner", CornerRadius=("offset", 1.92))
deco(CD + ".Bar.Fill", "UIGradient", Colors=((0, (174, 255, 187)), (1, (73, 243, 101))), Rotation=0)
deco(CD + ".Bar.Fill", "UIShadow", Name="FullGlow", BlurRadius=8, Color=GREEN, Transparency=0.5)
node(CD + ".Count", "TextLabel", box(113), **text_from(113))
node(CD + ".Chips", "Frame", box(114))
node(CD + ".Chips.Gem", "Frame", box(118))
node(CD + ".Chips.Gem.Icon", "ImageLabel", box(120), **pic(120))
node(CD + ".Chips.Gem.Amount", "TextLabel", box(119), **text_from(119))
node(CD + ".Chips.Coin", "Frame", box(115))
node(CD + ".Chips.Coin.Icon", "ImageLabel", box(117), **pic(117))
node(CD + ".Chips.Coin.Amount", "TextLabel", box(116), **text_from(116))
CB = CD + ".ClaimBtn"
node(CB, "ImageButton", claim0)
node(CB + ".Glow", "ImageLabel", grow(claim0, KIT["ClaimGlow"]["pad"]), Image=UP["ClaimGlow"], ImageColor3=GREEN, ImageTransparency=0.61)
node(CB + ".Art", "ImageLabel", claim0, Image=UP["ClaimArt"], ImageColor3=GREEN)
node(CB + ".Label", "TextLabel", box(123), **text_from(123))
node(CB + ".Claimed", "Frame", box(124), Visible=False)
node(CB + ".Claimed.Art", "ImageLabel", box(125), **pic(125))
node(CB + ".Claimed.Label", "TextLabel", box(126), **text_from(126))
node(CB + ".Claimed.Check", "ImageLabel", box(127), **pic(127))
splat(CB + ".Splat", claim0[0] + 2.8, claim0[1] + 28.1, 59.9, 57.1, 29.2, crop=True, Visible=False)
node(TP + ".Splat", "ImageLabel", [0, 0, 100, 100], Image=SPLAT_IMG, ScaleType="Fit")
node(TP + ".Drop", "ImageLabel", [0, 0, 12, 12], Image=UP["Drop"])
node(TP + ".FlyCoin", "ImageLabel", [0, 0, 23, 23], Image=rid("R25"))
node(TP + ".FlyGem", "ImageLabel", [0, 0, 23, 23], Image=rid("R32"), Rotation=15)

# ------------------------------------------------------------------ parent-relative Scale
for n in N:
    if n["scale"] is not None:
        continue
    parent = n["path"].rsplit(".", 1)[0] if "." in n["path"] else None
    pb = BY[parent]["box"] if parent and BY[parent]["box"] is not None else BOARD
    if n["path"] == B:
        continue
    x, y, w, h = n["box"]
    n["scale"] = ((x + w / 2 - pb[0]) / pb[2], (y + h / 2 - pb[1]) / pb[3], w / pb[2], h / pb[3])
# board-px boxes of the templates (the binder sets Size / Position when it places a clone)
for path in (TP + ".SectionTag", CD, TP + ".Splat", TP + ".Drop", TP + ".FlyCoin", TP + ".FlyGem", B + ".FocusRing", LS):
    x, y, w, h = BY[path]["box"]
    BY[path]["props"]["Box"] = (round(x, 2), round(y, 2), round(x + w, 2), round(y + h, 2))


# ------------------------------------------------------------------ Lua
def lv(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(round(v, 5)) if isinstance(v, float) else str(v)
    if isinstance(v, str):
        return '"%s"' % v.replace("\\", "\\\\").replace('"', '\\"')
    raise TypeError(v)


def c3(t):
    return "Color3.fromRGB(%d, %d, %d)" % tuple(int(round(c)) for c in t)


def props_lua(p):
    out = []
    for k, v in p.items():
        if k in ("ax", "color", "FitLine", "Box"):
            continue
        if k in ("ImageColor3", "BackgroundColor3"):
            out.append("%s = %s" % (k, c3(v)))
        elif k == "ScaleType":
            out.append("ScaleType = Enum.ScaleType.%s" % v)
        elif k == "SliceCenter":
            out.append("SliceCenter = Rect.new(%d, %d, %d, %d)" % tuple(v))
        else:
            out.append("%s = %s" % (k, lv(v)))
    if "Text" in p:
        out.append("TextColor3 = %s" % c3(p["color"]))
        out.append("TextXAlignment = Enum.TextXAlignment.%s" % {"L": "Left", "R": "Right", "C": "Center"}[p["ax"]])
    return "{ " + ", ".join(out) + " }"


def attrs_lua(p):
    a = []
    if p.get("FitLine"):
        a.append("FitLine = true")
    if "Box" in p:
        a.append("Box = Rect.new(%s, %s, %s, %s)" % tuple(lv(float(v)) for v in p["Box"]))
    return "{ " + ", ".join(a) + " }"


def deco_lua(cls, p):
    if cls == "UICorner":
        kind, v = p["CornerRadius"]
        return 'D("UICorner", { CornerRadius = %s })' % ("UDim.new(%s, 0)" % lv(v) if kind == "scale" else "UDim.new(0, %s)" % lv(v))
    if cls == "UIStroke":
        return ('D("UIStroke", { Color = %s, Thickness = %s, LineJoinMode = Enum.LineJoinMode.Round, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, "%s")'
                % (c3(p["Color"]), lv(float(p["Thickness"])), p["Position"]))
    if cls == "UIGradient":
        if p.get("Cut"):
            return 'D("UIGradient", { Transparency = CUT, Rotation = %s })' % lv(float(p["Rotation"]))
        keys = ", ".join("ColorSequenceKeypoint.new(%s, %s)" % (lv(float(t)), c3(c)) for t, c in p["Colors"])
        return 'D("UIGradient", { Color = ColorSequence.new({ %s }), Rotation = %s })' % (keys, lv(float(p["Rotation"])))
    if cls == "UIShadow":
        return ('D("UIShadow", { Name = "%s", BlurRadius = UDim.new(0, %d), Color = %s, Transparency = %s })'
                % (p["Name"], p["BlurRadius"], c3(p["Color"]), lv(float(p["Transparency"]))))
    if cls == "UIScale":
        return 'D("UIScale", { Name = "%s", Scale = %s })' % (p["Name"], lv(float(p["Scale"])))
    if cls == "UIAspectRatioConstraint":
        return 'D("UIAspectRatioConstraint", { AspectRatio = 16 / 9 })'
    raise ValueError(cls)


rows = []
for n in N:
    if n["path"] == B:
        rows.append('B("%s")' % n["path"])
    else:
        sx = n["scale"]
        rows.append('N("%s", "%s", %s, %s, %s, %s, %s, %s)' % (n["path"], n["cls"], *(lv(round(float(v), 6)) for v in sx),
                                                             props_lua(n["props"]), attrs_lua(n["props"])))
    for cls, p in n["deco"]:
        rows.append(deco_lua(cls, p))
body = "\n".join(rows)
src = open("template_head.lua", encoding="utf-8").read().replace("__NODES__", body)
open("template.lua", "w", encoding="utf-8").write(src)
data = src.encode("utf-8")
h = 0
for b in data:
    h = (h * 31 + b) % 2 ** 32
print("template.lua", len(data), "bytes, checksum", h, "|", len(N), "nodes")
