"""GameplayNew plan fixes (run once on plan_raw.lua, before prepare.py). From reference/gameplay_new/PLAN.md:
- C2 cards line up at y 13: Ally5 (Figma y 10) and Enemy3/4/5 (Figma 16/19/22) move to the row the others use;
- C3 team scores grow to 3 digits (TDM to 100): AllyScore right-aligned on its right edge, EnemyScore on its left,
  66 px each (TextScaled shrinks "100" to fit the 176 px pill);
- C7 WeaponName gets the 3 px #0a0712 outline the other labels have, right-aligned at slot 4's right edge, 420 px;
- C9 room for FredokaOne / longer values: Critical 170 px (right edge kept), Cur 46 px (right edge kept, "200"),
  Time 90 px centred ("10:00"), Kills 64 px centred ("100"), Rank 46 px centred ("#10"), Size 64 px (right edge
  kept, "10v10"), Mode 70 px (left edge kept), PlayerName 170 px (left edge kept)."""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, names, get, sub, align, widen

lines = load("plan_raw.lua")
nm = names(lines)
out, log = [], []
for line in lines:
    old = line
    i, p, k, n = head(line)
    parent = nm.get(p, ("", 0))[0]
    if n in ("Ally5",) or n in ("Enemy3", "Enemy4", "Enemy5"):
        line = sub(line, "cy", "76.5" if n == "Ally5" else "73.5")
    elif n == "AllyScore":
        line = align(widen(line, 66, "R"), "R")
    elif n == "EnemyScore":
        line = widen(line, 66, "L")
    elif n == "WeaponName":
        line = align(widen(line, 420, "R"), "R")
        line = line.replace(',t="Assault Rifle"}', ',t="Assault Rifle",tstroke={10,7,18,0,3}}')
    elif n == "Critical":
        line = widen(line, 170, "R")
    elif n == "Cur":
        line = widen(line, 46, "R")
    elif n == "Time" and parent == "Clock":
        line = widen(line, 90, "C")
    elif n == "Kills":
        line = widen(line, 64, "C")
    elif n == "Rank":
        line = widen(line, 46, "C")
    elif n == "Size":
        line = widen(line, 64, "R")
    elif n == "Mode":
        line = widen(line, 70, "L")
    elif n == "PlayerName":
        line = widen(line, 170, "L")
    if line != old:
        log.append(n)
    out.append(line)
save("plan_fixed.lua", out)
print(len(log), "lines changed:", sorted(set(log)))
