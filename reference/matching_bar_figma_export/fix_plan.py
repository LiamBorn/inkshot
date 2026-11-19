"""plan_raw.lua -> plan_fixed.lua for the Matching Bar import (2026-11-02, lhp-matchbar).

Changes (texts are sized to their sample words; the game writes other words into them):
- Mode: box widened 87.7 -> 114 px, left edge kept (D27: a longer mode keeps "1v1"'s left edge and grows right up to
  100 px of ink = 109.2 px of FredokaOne advance, plus room for the side bearings).
- Status: kept (159.8 px from x 928: "Match found!" / "Teleporting..." fit the plan's 154 px of ink = 157.4 advance).
- Clock: widened 84.6 -> 110 px, centre kept (10:00 and longer fit at full size).
The runtime template (build/matchbar/template_v2.lua) sizes these three texts itself (the binder sets TextSize).
"""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, widen

lines = load("plan_raw.lua")
out = []
for line in lines:
    i, p, k, n = head(line)
    if n == "Mode":
        line = widen(line, 114, "L")
    elif n == "Clock":
        line = widen(line, 110, "C")
    out.append(line)
save("plan_fixed.lua", out)
print("\n".join(out))
