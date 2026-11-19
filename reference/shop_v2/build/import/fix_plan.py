"""plan_raw.lua -> plan_fixed.lua for the Shop v2 raw import (ShopScreen_PageImport). Text boxes only.
The planner sizes each label to its sample words (Figma auto-width x 1.06 + 4) and left-aligns Figma's LEFT texts.
- card Name / Sub on the small cards: Figma places these auto-width texts centred in the card, so they become centred
  labels on their own Figma centre, 230 wide (a longer item name stays centred, as 11-05);
- wide cards (Best Value): Name / Sub centred on their Figma centre (x 423.8 of the 552.4 card), 248 wide;
- card price labels 140 centred (163.2 button); Featured price 220 centred; section headers 260 centred; BACK 200;
- Featured: Title 420, Subtitle / Includes 380, Timer label 160 (left edges kept);
- pop-ups: titles / sub lines that Figma centres in the panel -> centred labels (400); button labels CANCEL / OPEN /
  GIFT centred on their button; names, handles, toast lines, search placeholder widened to their room (left kept);
  the bubble's "Need 300 more gems" centred (280)."""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, get, sub, align, widen

lines = load("plan_raw.lua")
by = {head(l)[0]: k for k, l in enumerate(lines)}
info = {head(l)[0]: (head(l), l) for l in lines}
changes = []

def centre_on(line, w, cx=None):
    """a LEFT label -> centred on its Figma text centre (or on cx), w px wide"""
    if cx is None:
        left = get(line, "cx") - get(line, "w") / 2
        node_w = (get(line, "w") - 4) / 1.06
        cx = left + node_w / 2
    line = align(line, "C")
    return sub(sub(line, "cx", "%g" % round(cx, 2)), "w", "%g" % w)

def W(i, w, keep):
    lines[by[i]] = widen(lines[by[i]], w, keep); changes.append(i)

def C(i, w, cx=None):
    lines[by[i]] = centre_on(lines[by[i]], w, cx); changes.append(i)

# card names / sub lines and price labels
for k, l in enumerate(lines):
    i, p, kind, n = head(l)
    if kind != "T" or p not in info:
        continue
    (pi, pp, pk, pn), pl = info[p]
    if pn.startswith("Card") and n in ("Name", "Sub"):
        if get(pl, "w") >= 500:
            lines[k] = centre_on(l, 248)      # the wide card's name / sub: centred on Figma's text centre (x 423.8)
        else:
            lines[k] = centre_on(l, 230)
        changes.append(i)
    elif pn == "BuyBtn" and n == "Label" and get(l, "w") < 130 and "GemIcon" not in "".join(
            head(x)[3] for x in lines if head(x)[1] == p):
        lines[k] = widen(l, 140, "C"); changes.append(i)

# headers, BACK, Featured
for i in (30, 105, 189, 309):
    W(i, 260, "C")
W(26, 200, "C")
W(434, 420, "L"); W(435, 380, "L"); W(440, 380, "L"); W(444, 160, "L")
W(448, 220, "C")
# Gem Confirm
C(469, 400); W(473, 400, "L"); W(474, 400, "L"); C(507, 200, 125); W(511, 120, "L")
# Gift Picker
C(515, 400); C(516, 400); W(522, 400, "L")
for i in (528, 538, 548, 558):
    W(i, 300, "L")
for i in (529, 539, 549, 559):
    W(i, 330, "L")
for i in (532, 542, 552):
    C(i, 100, 58)
C(563, 200, 125)
# toasts, bubble
for i in (570, 571, 575, 576):
    W(i, 480, "L")
C(569, 120, 70)
C(579, 280, 150)
save("plan_fixed.lua", lines)
print("plan_fixed.lua:", len(lines), "lines,", len(changes), "labels changed")
