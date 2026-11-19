"""plan_raw.lua -> plan_fixed.lua for the FinalChallanges import.

Changes (and why):
1. The board origin is FinalChallanges' `Base Color` rect (D21), not the group's corner: the group is 1922 x 1106
   because the Reward Panel's art spills 2 px left, 5 px up and 21 px down. Every top-level part (p=0) moves by
   (-2, -5); children are relative to their parents and stay.
2. Card titles are sized to their sample words; real quest lines are longer ("SPLAT 10 ENEMIES WITH THE INK AK").
   Each Title keeps its left edge and gets the room up to the reward chips: 750 px (the preview's titleMax,
   chipPosReady 1479 - card 675.8 - 28 - 14 = 761, rounded down).
3. Counts ("15/15", "135/1,000") keep their left edge and get 130 px (to the chips' left).
4. Chip amounts keep their left edge: gem amounts 44 px (to the coin icon), coin amounts 64 px.
Nothing else changes: every other box is the Figma box.
"""
import re
import sys

sys.path.insert(0, __import__("os").path.expanduser("~/.claude/skills/figma-roblox-ui-import/scripts"))

lines = [l.strip().rstrip(",") for l in open("plan_raw.lua", encoding="utf-8") if l.strip()]
by_i = {}
for l in lines:
    i = int(re.search(r"\{i=(\d+),", l).group(1))
    by_i[i] = l


def num(l, k):
    m = re.search(r"[{,]" + k + r"=([-\d.]+)", l)
    return float(m.group(1)) if m else None


def setnum(l, k, v):
    v = round(v * 10) / 10
    s = ("%d" % v) if v == int(v) else ("%.1f" % v)
    return re.sub(r"([{,]" + k + r"=)[-\d.]+", lambda m: m.group(1) + s, l, count=1)


def field(l, k):
    m = re.search(r"[{,]" + k + r"=\"([^\"]*)\"", l)
    return m.group(1) if m else None


def widen_left(l, w):
    left = num(l, "cx") - num(l, "w") / 2
    l = setnum(l, "w", w)
    return setnum(l, "cx", left + w / 2)


changes = {"shift": 0, "title": 0, "count": 0, "amount": 0}
out = []
for l in lines:
    p = int(re.search(r",p=(\d+),", l).group(1))
    n = field(l, "n")
    parent = by_i.get(p, "")
    pn = field(parent, "n") if parent else None
    if p == 0:
        l = setnum(setnum(l, "cx", num(l, "cx") - 2), "cy", num(l, "cy") - 5)
        changes["shift"] += 1
    elif n == "Title" and pn and pn.startswith(("SpecialRow", "DailyRow")):
        l = widen_left(l, 750)
        changes["title"] += 1
    elif n == "Count" and pn == "Progress":
        l = widen_left(l, 130)
        changes["count"] += 1
    elif n == "Amount" and pn in ("Gem", "Coin"):
        l = widen_left(l, 44 if pn == "Gem" else 64)
        changes["amount"] += 1
    out.append(l)
open("plan_fixed.lua", "w", encoding="utf-8").write(",\n".join(out) + "\n")
print("plan_fixed.lua", len(out), "elements", changes)
