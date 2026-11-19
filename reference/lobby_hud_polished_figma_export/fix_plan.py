"""plan_raw.lua -> plan_fixed.lua (+ rects_raw.txt -> rects.txt) for the LobbyHUDNewPolished import (Figma 1256:83).
Changes (2026-11-02, lhp-import):
- Hotbar's flattened "Art" (Bar + Halftone + Grain + Bar Edge) is renamed "Plate" (CONTRACT §2) and moved 4 px down:
  the planner measured it on a clone without the tab buttons (box top = the bar, y 954) but placed it in the whole
  group's box (top y 950, set by the badges).
- Native parts instead of pictures (their sheet pictures are dropped from rects.txt, so nothing is uploaded for them):
  * the five badge Dots: Frame #FF3333, round (UICorner 0.5), a 2.19 px #0A0712 centre stroke, at the vector's own
    28.44 px box (the planner had the 35 px Glyph frame's render);
  * the dim tabs' badges (Figma 27 %): no CanvasGroup; the 27 % goes onto the Dot / Count colours and strokes
    (the template applies ★ D3, full strength);
  * Coins / Gems Holder: Frame #0E0E0E at 90 %, corner 3.13;
  * Party: the dark square IS Me / InviteBtn (Frame / ImageButton #1A1A1A, corner 5, 2 px #666666 inside stroke,
    drop shadow 0 7 r5 35 %); the Panel pictures are dropped (post_build.lua fades the stroke in from the top with a
    UIGradient, as Figma's gradient stroke does);
  * TopBar Pill: Frame #121418 at 95 %, a full pill corner (17), drop shadow 0 1.92 r3.84 40 %;
  * the six Hover circles: Frame #C9C9C9 at 75 %, round (only SettingsBtn's shows, as drawn).
- Coins / Gems AddBtn: the tile picture is the button's own Image (the Tile part is dropped; its sheet cut is the
  exact 42 px node box, no 1 px margin).
- LoadoutBtn Icon: Figma's image drop shadow (0 3 r2, 45 %) is a black copy "IconShadow" under the icon, 3 px down
  (a UIShadow would draw a box).
- Tab titles (★ D4): FredokaOne 18 px (TextSize 20.79) for all five, centred on the preview's label centres
  (x 730.9 / 858.66 / 960.94 / 1078.16 / 1195.87, y 1040.1 = LOADOUT's line centre), boxes fitted to each word.
- Badge Count: centred on its dot, 26 px wide (1-9, "9+").
- SPAWN Title: 192 px wide, same centre (SPAWNING... / other states shrink to fit).
- Players: Header Title 182 px (left edge kept), PlayerName 174 px (left edge kept), Wins 50 px (centre kept).
- Players Arrow: an ImageButton.
- TopBar: SettingsBtn, CodesBtn and PlaytimeRewardsBtn get the same 30 x 30 box as the others, centred on their hover
  circles (Figma's Settings group also held the name pill; Codes / Playtime groups were their icons' size).
"""
import re
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, get, sub, align, kind, widen

lines = load("plan_raw.lua")
L = {}
order = []
for l in lines:
    i, p, k, n = head(l)
    L[i] = l
    order.append(i)


def par(i):
    return head(L[i])[1]


def top_left(i):
    """absolute top-left of element i (design px), ignoring rotation"""
    if i == 0:
        return (0.0, 0.0)
    px, py = top_left(par(i))
    l = L[i]
    return (px + get(l, "cx") - get(l, "w") / 2, py + get(l, "cy") - get(l, "h") / 2)


def setf(l, key, value):
    if re.search(r"[{,]" + key + r"=", l):
        return sub(l, key, value)
    return l[:-1] + ",%s=%s}" % (key, value)


def drop(l, key):
    """remove a field (scalar, string or table)"""
    l2 = re.sub(r",%s=(\{(?:[^{}]|\{[^{}]*\})*\}|\"[^\"]*\"|[-\d.]+)" % key, "", l, count=1)
    return l2


def set_abs(i, x, y, w, h):
    """move element i to an absolute box, keeping its children where they are"""
    kids = [c for c in order if par(c) == i]
    keep = {c: top_left(c) for c in kids}
    px, py = top_left(par(i))
    l = L[i]
    l = sub(l, "cx", "%g" % round(x + w / 2 - px, 2))
    l = sub(l, "cy", "%g" % round(y + h / 2 - py, 2))
    l = sub(l, "w", "%g" % w)
    l = sub(l, "h", "%g" % h)
    L[i] = l
    for c in kids:
        cx0, cy0 = keep[c]
        cl = L[c]
        cl = sub(cl, "cx", "%g" % round(cx0 + get(cl, "w") / 2 - x, 2))
        cl = sub(cl, "cy", "%g" % round(cy0 + get(cl, "h") / 2 - y, 2))
        L[c] = cl


def native(i, name, x, y, w, h, extra):
    """turn picture element i into a native Frame at an absolute box; extra = Lua fields to add"""
    l = L[i]
    l = drop(drop(drop(drop(l, "img"), "imgT"), "tint"), "fill")
    l = kind(l, "F")
    l = sub(l, "n", '"%s"' % name)
    L[i] = l[:-1] + "," + extra + "}"
    set_abs(i, x, y, w, h)


def find(name, parent=None):
    out = [i for i in order if head(L[i])[3] == name and (parent is None or par(i) == parent)]
    return out


dropped_rects = set()
recut = {}
removed = set()

# --- Hotbar --------------------------------------------------------------------------------------------------------
plate = find("Art")[0]
L[plate] = sub(L[plate], "n", '"Plate"')
# planner flatten offset: the Art picture is measured on a clone of Group 522 WITHOUT the tab buttons, whose box starts
# at the bar's top (y 954), but placed in the full group's box, which starts 4 px higher (950, the badges): move it down
L[plate] = sub(L[plate], "cy", "%g" % round(get(L[plate], "cy") + 4, 2))
HB = find("Hotbar")[0]
TABS = [("LoadoutBtn", 730.9), ("InventoryBtn", 858.66), ("ShopBtn", 960.94), ("GamemodesBtn", 1078.16), ("PassBtn", 1195.87)]
EM = 20.79 / 1.21  # FredokaOne: TextSize is the line height (1.21 em)
ADV = {"LOADOUT": 5.08, "INVENTORY": 5.95, "SHOP": 2.69, "GAMEMODES": 6.56, "PASS": 2.56}  # advance / em (FredokaOne)
for name, lx in TABS:
    b = find(name, HB)[0]
    title = find("Title", b)[0]
    t = re.search(r',t="([^"]*)"', L[title]).group(1)
    w = round(ADV[t] * EM * 1.06 + 4, 1)
    l = drop(L[title], "font")
    l = sub(sub(l, "ts", "20.79"), "h", "20.79")
    l = align(l, "C")
    L[title] = l
    set_abs(title, lx - w / 2, 1040.1 - 20.79 / 2, w, 20.79)
    badge = find("Badge", b)[0]
    dim = get(L[badge], "op") is not None
    if dim:
        L[badge] = drop(L[badge], "op")
    a = 0.73 if dim else 0
    bx, by = top_left(badge)
    dot = find("Dot", badge)[0]
    dropped_rects.add(re.search(r'img="(R\d+)"', L[dot]).group(1))
    native(dot, "Dot", bx + 3.28, by + 3.28, 28.44, 28.44, "bg={255,51,51,%g},corner=-1,stroke={10,7,18,%g,2.19,\"C\"}" % (a, a))
    count = find("Count", badge)[0]
    l = align(L[count], "C")
    if dim:
        l = setf(l, "color", "{255,255,255,0.73}")
        l = re.sub(r"tstroke=\{[^}]*\}", "tstroke={10,7,18,0.73,1.5}", l)
    L[count] = l
    set_abs(count, bx + 17.5 - 13, by + 18 - get(l, "h") / 2, 26, get(l, "h"))

# LoadoutBtn icon shadow: a black copy 3 px down, under the icon
lo = find("LoadoutBtn", HB)[0]
icon = find("Icon", lo)[0]
L[icon] = drop(L[icon], "shadows")
il = L[icon]
shadow_line = il.replace('n="Icon"', 'n="IconShadow"', 1)
shadow_line = re.sub(r"^\{i=\d+,", "{i=128,", shadow_line)
shadow_line = sub(shadow_line, "cy", "%g" % round(get(il, "cy") + 3, 2))
shadow_line = shadow_line[:-1] + ",imgT=0.55,tint={0,0,0}}"
L[128] = shadow_line
order.insert(order.index(icon), 128)

# --- SPAWN ---------------------------------------------------------------------------------------------------------
sp = find("SpawnBtn")[0]
st = find("Title", sp)[0]
L[st] = widen(L[st], 192, keep="C")

# --- Players -------------------------------------------------------------------------------------------------------
PL = find("Players")[0]
hdr = find("Header", PL)[0]
ht = find("Title", hdr)[0]
L[ht] = widen(L[ht], 182, keep="L")
for i in order:
    n = head(L[i])[3]
    if n == "PlayerName":
        L[i] = widen(L[i], 174, keep="L")
    elif n == "Wins":
        L[i] = widen(L[i], 50, keep="C")
arrow = find("Arrow", PL)[0]
L[arrow] = kind(L[arrow], "B")

# --- TopBar --------------------------------------------------------------------------------------------------------
TB = find("TopBar")[0]
pill = find("Pill", TB)[0]
dropped_rects.add(re.search(r'img="(R\d+)"', L[pill]).group(1))
native(pill, "Pill", 1647, 29, 194, 34, "bg={18,20,24,0.05},corner=17,shadows={{0,1.92,3.84,0,0,0,0,0.6,0}}")
HOVER = {"SettingsBtn": 1777, "CloseBtn": 1809, "NewsBtn": 1745, "DailyRewardsBtn": 1713, "CodesBtn": 1681, "PlaytimeRewardsBtn": 1649}
for name, hx in HOVER.items():
    b = find(name, TB)[0]
    set_abs(b, hx, 31, 30, 30)
    h = find("Hover", b)[0]
    dropped_rects.add(re.search(r'img="(R\d+)"', L[h]).group(1))
    native(h, "Hover", hx, 31, 30, 30, "bg={201,201,201,0.25},corner=-1")

# --- Party ---------------------------------------------------------------------------------------------------------
SQUARE = "bg={26,26,26,0},corner=5,stroke={102,102,102,0,2,\"I\"},shadows={{0,7,5,0,0,0,0,0.65,0}}"
for name in ("Me", "InviteBtn"):
    sq = find(name)[0]
    L[sq] = L[sq][:-1] + "," + SQUARE + "}"
    panel = find("Panel", sq)[0]
    dropped_rects.add(re.search(r'img="(R\d+)"', L[panel]).group(1))
    removed.add(panel)

# --- Currency ------------------------------------------------------------------------------------------------------
for name, (hx, hy) in (("Coins", (56, 902)), ("Gems", (56, 978))):
    g = find(name)[0]
    hold = find("Holder", g)[0]
    dropped_rects.add(re.search(r'img="(R\d+)"', L[hold]).group(1))
    native(hold, "Holder", hx, hy, 233, 52, "bg={14,14,14,0.1},corner=3.13")
    add = find("AddBtn", g)[0]
    tile = find("Tile", add)[0]
    key = re.search(r'img="(R\d+)"', L[tile]).group(1)
    L[add] = L[add][:-1] + ',img="%s"}' % key
    recut[key] = (get(L[add], "w"), get(L[add], "h"))  # the node's own size (the gem tile is 41.4)
    removed.add(tile)

# --- write ---------------------------------------------------------------------------------------------------------
out = [L[i] for i in order if i not in removed]
save("plan_fixed.lua", out)

rects = []
for entry in open("rects_raw.txt").read().strip().split(";"):
    k, x, y, w, h = entry.split()
    if k in dropped_rects:
        continue
    if k in recut:  # the exact node box: the raster cut had a 1 px margin round it
        x, y, (w, h) = float(x) + 1, float(y) + 1, recut[k]
        entry = "%s %g %g %g %g" % (k, x, y, w, h)
    rects.append(entry)
open("rects.txt", "w").write(";".join(rects))
print("plan_fixed.lua:", len(out), "lines; rects.txt:", len(rects), "pictures; dropped", sorted(dropped_rects, key=lambda k: int(k[1:])), "recut", sorted(recut))
for i in order:
    if i in removed:
        continue
    n = head(L[i])[3]
    if n in ("Plate", "Dot", "Count", "Title", "IconShadow", "Holder", "Pill", "Hover", "Me", "InviteBtn", "AddBtn", "Arrow", "PlayerName", "Wins") or n.endswith("Btn"):
        x, y = top_left(i)
        print("  %-4d %-14s abs %.1f,%.1f %sx%s | %s" % (i, n, x, y, get(L[i], "w"), get(L[i], "h"), L[i][:150]))
