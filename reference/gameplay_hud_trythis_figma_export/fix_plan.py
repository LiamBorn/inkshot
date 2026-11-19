"""plan_raw.lua -> plan_fixed.lua for the Trythis import (Figma 1059:1884).

Texts are sized to their sample words; these get the room they really have so longer values don't shrink:
- Time ("2:14"): 116.4 -> 132 px, centred (wide digits like "8:08" or "10:00").
- Score pills ("43" / "75"): 50.6 / 46.4 -> 88 px, centred (three digits fit inside the 104 px pill).
- Rank ("#1".."#10"): every card 27 px, centred on the same spot (ranks move between cards at runtime).
- Kills ("31"): 22 -> 36 px, centred (three digits).
Nothing is tappable on a HUD, so no part changes kind.
"""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, widen

lines = load("plan_raw.lua")
changed = {}
out = []
for line in lines:
    i, p, k, n = head(line)
    if k == "T" and n == "Time":
        line = widen(line, 132, "C")
    elif k == "T" and n == "Score":
        line = widen(line, 88, "C")
    elif k == "T" and n == "Rank":
        line = widen(line, 27, "C")
    elif k == "T" and n == "Kills":
        line = widen(line, 36, "C")
    else:
        out.append(line)
        continue
    changed[n] = changed.get(n, 0) + 1
    out.append(line)
save("plan_fixed.lua", out)
print("plan_fixed.lua:", len(out), "elements; widened", changed)
