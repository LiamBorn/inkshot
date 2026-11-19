"""Gamemodes plan fixes (plan_raw.lua -> plan_fixed.lua, before prepare.py). Figma 962:26, 2026-10-19.
- LineLeft (both headers): Figma rotated the left line 180 degrees to flip its fade; here it stays upright and its
  UIGradient turns 180 instead (same look, no rotated frame).
- Card borders: Figma draws a frame's stroke ABOVE its children (the 1v1 picture reaches the card's right edge and
  the 3 px border still shows over it), Roblox draws a UIStroke under them. Each card's stroke moves to a new
  "Border" frame (transparent, same stroke, corner 8) laid on top as the card's last child.
- Gloss / BottomShade / LockShade / CheckerFade touch the cards' rounded corners: they get the card's corner (8),
  else their square corners poke out (ClipsDescendants ignores UICorner). BackBtn's Gloss gets the button's 4.
- Party: the four slot plates were skipped by the planner (rotated 90 degrees, gradient stroke). Each slot gets a
  native "Plate" as its first child: top-light gradient #262626 -> #0B0B0B, 3 px inside stroke #666 (post_build
  adds the stroke's fade: transparent at the top, full at the bottom, as Figma), corner 5.
  Invite1-3 become ImageButtons (the "+" slots are tappable); Me stays a Frame.
- Version: 520 px wide, centred (country names and the ping change its length)."""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, get, sub, align, kind, widen
import re

lines = load("plan_raw.lua")
CARDS = {"RankedCard", "Duel1v1Card", "Duo2v2Card", "Trio3v3Card", "Squad4v4Card", "GunGameCard",
         "TeamDeathmatchCard", "FreeForAllCard"}
byi = {head(l)[0]: l for l in lines}
cards = {head(l)[0]: l for l in lines if head(l)[3] in CARDS}
last_child = {}
for l in lines:
    i, p, k, n = head(l)
    if p in cards:
        last_child[p] = i

def drop(line, key):
    return re.sub(r"," + key + r"=(\"[^\"]*\"|\{[^{}]*(\{[^{}]*\}[^{}]*)*\}|[-\d.]+)", "", line, count=1)

def stroke_of(line):
    m = re.search(r",stroke=(\{[^{}]*\})", line)
    return m.group(1)

PLATE = ('{i=%d,p=%d,k="F",n="Plate",cx=47.5,cy=47.5,w=95,h=95,grad={rot=90,keys={{0,38,38,38,0},{1,11,11,11,0}}},'
         'stroke={102,102,102,0,3,"I"},corner=5}')
next_i = max(byi) + 1
out, changes = [], []
for line in lines:
    old = line
    i, p, k, n = head(line)
    extra = []
    if n == "LineLeft":
        line = drop(line, "r").replace("grad={rot=0,", "grad={rot=180,", 1)
    elif n in CARDS:
        border = stroke_of(line)
        line = drop(line, "stroke")
        cards[i] = (border, get(line, "w"), get(line, "h"))
    elif n in ("Gloss", "BottomShade", "LockShade", "CheckerFade") and p in cards:
        assert ",corner=" not in line, line
        line = line[:-1] + ",corner=8}"
    elif n == "Gloss" and byi[p].find('n="BackBtn"') >= 0:
        line = line[:-1] + ",corner=4}"
    elif n == "Version":
        line = widen(line, 520, keep="C")
    elif n in ("Invite1", "Invite2", "Invite3"):
        line = kind(line, "B")
    out.append(line)
    if line != old:
        changes.append("~ " + line[:140])
    if n in ("Me", "Invite1", "Invite2", "Invite3"):
        plate = PLATE % (next_i, i)
        next_i += 1
        out.append(plate)
        changes.append("+ " + plate)
    if p in cards and last_child.get(p) == i:
        border, w, h = cards[p]
        b = '{i=%d,p=%d,k="F",n="Border",cx=%g,cy=%g,w=%g,h=%g,stroke=%s,corner=8}' % (next_i, p, w / 2, h / 2, w, h, border)
        next_i += 1
        out.append(b)
        changes.append("+ " + b)

save("plan_fixed.lua", out)
print("plan_fixed.lua:", len(out), "lines,", len(changes), "changes")
for c in changes:
    print(" ", c)
