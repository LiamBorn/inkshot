"""plan_raw.lua -> plan_fixed.lua for the WeaponSlots import (Figma 1098:2766).

- Title (card titles, Figma Titan One): Roblox has no Titan One (not built in, not in the Creator Store font
  library: checked 2026-10-19), so FredokaOne at the Fredoka size factor (1.155 x Figma px): 11.13 -> 12.86 px
  (square cards), 9.45 -> 10.91 px (held card). The boxes get the card's room so a longer skin or gun name only
  shrinks when it must: 92 px on a 100 px card, 100 px on the held card, centred.
- Key (badge numbers "1"-"3"): 12.5 -> 22 px, centred (the gamepad's d-pad arrows are wider than a digit).
- Top-level parts move by (+1338, +882): the planner's root is the WeaponSlots group (553 x 134), the builder places
  sections on a 1920 x 1080 design, and the group sits at (1338, 882) in the Trythis frame (1920 x 1080).
Nothing else: the name states, faces and badges stay as drawn.
"""
import re
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, widen, get, sub

lines = load("plan_raw.lua")
changed = {}
out = []
for line in lines:
    i, p, k, n = head(line)
    if k == "T" and n == "Title":
        held = get(line, "w") > 80
        ts = 10.91 if held else 12.86
        line = line.replace(',font="Other:Titan One:Regular"', "")
        cy = get(line, "cy")
        line = sub(sub(line, "ts", "%g" % ts), "h", "%g" % ts)
        line = widen(line, 100 if held else 92, "C")
    elif k == "T" and n == "Key":
        line = widen(line, 22, "C")
    elif p == 0:
        line = sub(sub(line, "cx", "%g" % round(get(line, "cx") + 1338, 2)), "cy", "%g" % round(get(line, "cy") + 882, 2))
    else:
        out.append(line)
        continue
    changed[n] = changed.get(n, 0) + 1
    out.append(line)
save("plan_fixed.lua", out)
print("plan_fixed.lua:", len(out), "elements; changed", changed)
for l in out:
    if '"Title"' in l or '"Key"' in l:
        print(l)
