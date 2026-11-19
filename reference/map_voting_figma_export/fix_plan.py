"""plan_raw.lua -> plan_fixed.lua for the MapVoting import (Figma 1259:419), 2026-10-22.
Changes:
- MapName (each card): 360 px wide, centred on the card (real map names are longer than "Map 1": "Tidewater Plaza").
- ModeTag (each card): 120 px wide, left edge kept ("CTF" / "TDM" / "FFA"; room for a longer short name).
- Label ("VOTING"): 300 px wide, centred (the reveal swaps it to "NEXT!").
- Version: 520 px wide, centred (country names and ping vary).
- Card border: Figma draws a frame's stroke ABOVE its children, Roblox draws a UIStroke under them, and the map Picture
  covers the whole card. The card's stroke (3 px inside, black 85 %) moves to a transparent `Border` Frame appended as
  each card's last child, with the card's corner radius (skill gotcha 2026-10-19).
"""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, sub, align, widen, get
import re

lines = load("plan_raw.lua")
fixed, cards = [], []
for l in lines:
    i, p, k, n = head(l)
    if n == "MapName":
        l = widen(l, 360, keep="C")
    elif n == "ModeTag":
        l = widen(l, 120, keep="L")
    elif n == "Label":
        l = widen(l, 300, keep="C")
    elif n == "Version":
        l = widen(l, 520, keep="C")
    elif re.fullmatch(r"Card\d", n):
        m = re.search(r',stroke=(\{[^}]*\})', l)
        cards.append((i, get(l, "w"), get(l, "h"), m.group(1)))
        l = l.replace(",stroke=" + m.group(1), "")
    fixed.append(l)
next_i = max(head(l)[0] for l in fixed) + 1
for (ci, w, h, stroke) in cards:
    fixed.append('{i=%d,p=%d,k="F",n="Border",cx=%g,cy=%g,w=%g,h=%g,stroke=%s,corner=8}' % (next_i, ci, w / 2, h / 2, w, h, stroke))
    next_i += 1
save("plan_fixed.lua", fixed)
print("plan_fixed.lua:", len(fixed), "lines;", len(cards), "borders")
