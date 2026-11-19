"""plan_raw.lua -> plan_fixed.lua for the Top3 import (Figma 1217:883).
Changes:
- Each Plate's flattened "Art" picture (Outline + Body + Bar + Waves + Bar Line + Gloss) is renamed "Goo" and moved after
  Drop5, so the droplets draw BEHIND the goo as in Figma (Figma lists Droplet 1-5 first, under the plate).
  Its cy is moved down 10 px (45.5 -> 55.5): the planner measured the flattened plate GROUP after the droplets were
  taken out of the clone, and a Figma group shrinks to its remaining children (top 791 -> 801, measured 9.9995 px for
  all three plates), but placed the picture in the full group's space (skill planner bug, see README).
- "Splatters" / "Lifetime": centred (ax C) on their Figma centres (183.5 / 182.5 px into the 375 px place section,
  the plate outline's centre is 183.6), 360 px wide: counts grow ("1,234 Splatters", "1,234,567 Lifetime").
- "PlayerName": 220 px wide, left edge kept (names grow to the right, up to the bar's right end at x 355); the "Title"
  row is widened to hold it (left edge kept). The binder can re-centre PlaceWord + PlayerName by TextBounds.
- "Weapon": 220 px wide, left edge kept (gun / skin names vary); the "Using" row is widened to hold it (left edge kept,
  right edge x 368 of 375). The binder can re-centre Label + Weapon by TextBounds.
- "Version": 520 px wide, centred (country names and ping vary).
PlaceWord ("1st" / "2nd" / "3rd") stays as drawn.
"""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, sub, align, widen, get

lines = load("plan_raw.lua")
info = {head(l)[0]: head(l) for l in lines}            # i -> (i, p, k, n)

def parent_name(l):
    return info[head(l)[1]][3] if head(l)[1] else "Screen"

fixed = []
for l in lines:
    i, p, k, n = head(l)
    if n == "Art":
        l = sub(sub(l, "n", '"Goo"'), "cy", "%g" % round(get(l, "cy") + 10, 1))
    elif n == "Splatters":
        l = align(sub(sub(l, "cx", "183.5"), "w", "360"), "C")
    elif n == "Lifetime":
        l = align(sub(sub(l, "cx", "182.5"), "w", "360"), "C")
    elif n in ("PlayerName", "Weapon"):
        l = widen(l, 220, keep="L")
    elif n == "Version":
        l = widen(l, 520, keep="C")
    fixed.append(l)

# rows widened to hold the widened label (left edge kept): Title holds PlayerName, Using holds Weapon
by_i = {head(l)[0]: idx for idx, l in enumerate(fixed)}
for idx, l in enumerate(fixed):
    i, p, k, n = head(l)
    if n in ("Title", "Using"):
        kid = next(c for c in fixed if head(c)[1] == i and head(c)[3] in ("PlayerName", "Weapon"))
        right = get(kid, "cx") + get(kid, "w") / 2              # in the row's box (px from its left edge)
        fixed[idx] = widen(l, round(right, 2), keep="L")

# Goo after Drop5 inside each Plate (z order: later siblings draw on top)
out = []
pending = {}
for l in fixed:
    i, p, k, n = head(l)
    if n == "Goo":
        pending[p] = l
        continue
    out.append(l)
    if n == "Drop5":
        out.append(pending.pop(p))
assert not pending, pending
assert len(out) == len(lines)
save("plan_fixed.lua", out)
print("plan_fixed.lua:", len(out), "lines")
for l in out:
    i, p, k, n = head(l)
    if n in ("Goo", "Drop5", "Splatters", "Lifetime", "Title", "PlayerName", "Using", "Weapon", "Version"):
        print(" ", l[:140])
