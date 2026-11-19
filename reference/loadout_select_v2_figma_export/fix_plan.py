"""plan_raw.lua -> plan_fixed.lua for the LoadoutSelectNew import (Figma 1319:24).

Changes:
- F1 every card's Title is widened to 117 px, centred where it was, so longer item names ("INK TEMPEST", "BURST
  RIFLE") keep the design's text size instead of shrinking under TextScaled.
"""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, names, widen

lines = load("plan_raw.lua")
nm = names(lines)
out = []
for line in lines:
    i, p, k, n = head(line)
    if k == "T" and n == "Title" and nm[p][0].startswith("Card"):
        line = widen(line, 117, keep="C")
    out.append(line)
save("plan_fixed.lua", out)
print("plan_fixed.lua:", len(out), "lines")
