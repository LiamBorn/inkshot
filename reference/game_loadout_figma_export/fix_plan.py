"""plan_raw.lua -> plan_fixed.lua for the GameLoadout import (Figma 1848:98).

Changes:
- F1 MapName and Subtitle centred on the Title's centre with room for long names ("Map: Tidewater Plaza"). In Figma both
  are left-aligned boxes; the subtitle sat 11 px right of the title's centre.
- F2 every card Name centred on its card, 165 px wide (longer item names keep the design's size).
- F3 SlotType widened to 110 px, still left-aligned ("Secondary" is wider than "Primary").
- F4 Glow: a white picture + ImageColor3 (its design colour #BEA0FA), so the game can recolour it per rarity
  (after_prepare.py makes R1 white; the alpha keeps the blur and the 56 % fill).
"""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, names, sub, align, widen, get

lines = load("plan_raw.lua")
nm = names(lines)
out = []
for line in lines:
    i, p, k, n = head(line)
    parent = nm[p][0] if p else ""
    if n == "MapName":
        line = sub(sub(align(line, "C"), "cx", "128.5"), "w", "700")
    elif n == "Subtitle":
        line = sub(sub(align(line, "C"), "cx", "128.5"), "w", "320")
    elif n == "Name" and parent.startswith("Card"):
        line = sub(sub(align(line, "C"), "cx", "87.5"), "w", "165")
    elif n == "SlotType":
        line = widen(line, 110, keep="L")
    elif n == "Glow":
        assert ',img="R1"' in line
        line = line.replace(',img="R1"', ',tint={190,160,250},img="R1"', 1)
    out.append(line)
save("plan_fixed.lua", out)
print("plan_fixed.lua:", len(out), "lines")
