"""plan_raw.lua -> plan_fixed.lua for the Matchmaking Banner import (2026-10-20).

Changes (texts are sized to their sample words; the game writes other words into them):
- Mode: sample text "1 V1" -> "1V1" (Figma's render reads 1V1; the game writes 1V1 / 2V2 / SOLO / TDM ...);
  box widened 66.5 -> 250 px, left edge kept (room up to the timer's column) so SOLO / CTF never shrink.
- Status: widened 238.3 -> 258 px, left edge kept (ends 4.7 px before the timer): MATCHMAKING... / ADDING BOTS... /
  TELEPORTING... fit at full size.
- Timer: widened 86.7 -> 128 px, left edge kept (Figma left-aligns it at 396.57; ends 11 px before the ✖): 10:00+.
"""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, sub, widen

lines = load("plan_raw.lua")
out = []
for line in lines:
    i, p, k, n = head(line)
    if n == "Mode":
        line = widen(sub(line, "t", '"1V1"'), 250, "L")
    elif n == "Status":
        line = widen(line, 258, "L")
    elif n == "Timer":
        line = widen(line, 128, "L")
    out.append(line)
save("plan_fixed.lua", out)
print("\n".join(out))
