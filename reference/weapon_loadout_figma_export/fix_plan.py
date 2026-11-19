"""plan_raw.lua -> plan_fixed.lua for the WEAPONS import (2026-11-17).

Changes (the runtime swaps these texts, so each box gets the room it really has):
- Row names (Row1 selected, Row2-4 rest): centred, 248 / 236 px (the plan's §3 fit widths; "ROCKET LAUNCHER" shrinks).
- Title card: WeaponName centred, 330 px ("INK BURST RIFLE"); Description 340 px wide, left edge kept (it wraps).
- Mastery: Tier centred 120 px; KillsNow 120 px left; KillsGoal right-aligned at the Figma text's right edge, 120 px.
- Stats: labels 220 px from their left edge (PER TANK, COOLDOWN, RELOAD TIME); values right-aligned at the Figma right edge,
  160 px ("21 ×8", "0.95 s").
- List header: 320 px, centred ("SECONDARY").
- Tab numbers, bar labels: centred on their Figma centre.
- SkinsBtn / CharmsBtn / WrapsBtn (groups) and FavoriteBtn (a picture) become ImageButtons.
- Row fills: ONE white picture (R17, whitened after prepare.py) shared by the three rows, each coloured by a top-down
  UIGradient sampled from its Figma fill (green / teal / purple), so the binder recolours rows by rarity.
"""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
sys.path.append("/Users/liamsantos/Library/Python/3.9/lib/python/site-packages")
from plan_tools import load, save, head, get, sub, align, kind, widen

lines = load("plan_raw.lua")
by = {head(l)[0]: idx for idx, l in enumerate(lines)}

def edit(i, fn):
    lines[by[i]] = fn(lines[by[i]])

def real_right(line):
    """the Figma text's right edge for a planner L-aligned box (w = width * 1.06 + 4)"""
    cx, w = get(line, "cx"), get(line, "w")
    return cx - w / 2 + (w - 4) / 1.06

def right_box(line, w):
    r = real_right(line)
    line = align(line, "R")
    return sub(sub(line, "cx", "%g" % round(r - w / 2, 2)), "w", "%g" % w)

# rows
edit(58, lambda l: align(widen(l, 248, "C"), "C"))
for i in (64, 70, 77):
    edit(i, lambda l: align(widen(l, 236, "C"), "C"))
# title card
edit(84, lambda l: align(widen(l, 330, "C"), "C"))
edit(85, lambda l: widen(l, 340, "L"))
# mastery
edit(91, lambda l: align(widen(l, 120, "C"), "C"))
edit(92, lambda l: widen(l, 120, "L"))
edit(93, lambda l: right_box(l, 120))
# stats
for i in (105, 108, 111, 114, 117):
    edit(i, lambda l: widen(l, 220, "L"))
for i in (106, 109, 112, 115, 118):
    edit(i, lambda l: right_box(l, 160))
# list header
edit(51, lambda l: widen(l, 320, "C"))
edit(52, lambda l: align(sub(sub(l, "cx", "160"), "w", "320"), "C"))
# centred labels
for i in (12, 15, 18, 21, 137, 141, 145):
    edit(i, lambda l: align(l, "C"))
# buttons
for i in (134, 138, 142, 86):
    edit(i, lambda l: kind(l, "B"))

# row fills: one white picture + a per-row top-down gradient = the plan's §5d rarity colours, measured from the frame's fills
# (green #2F8F50 -> #25813F, teal #1F7A92 -> #1A6B86, purple #8A1D90 -> #771A86; their 1 px anti-aliased top edge is not kept)
def hx(h):
    return tuple(int(h[k:k + 2], 16) for k in (0, 2, 4))
for i, top, bot in ((62, "2F8F50", "25813F"), (68, "1F7A92", "1A6B86"), (74, "8A1D90", "771A86")):
    grad = "grad={rot=90,keys={{0,%d,%d,%d,0},{1,%d,%d,%d,0}}}" % (*hx(top), *hx(bot))
    def f(l, grad=grad):
        l = sub(l, "img", '"R17"')
        return l[:-1] + "," + grad + "}"
    edit(i, f)
    print("row fill", i, top, "->", bot)

save("plan_fixed.lua", lines)
print("plan_fixed.lua:", len(lines), "lines")
