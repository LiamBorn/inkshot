"""plan_raw.lua -> plan_fixed.lua for the LobbyHUDNew import (Figma 1049:606).
Changes:
- Hotbar's flattened "Art" picture (Bar + Halftone + Grain + Bar Edge) is renamed "Plate" (the name the lobby binder reads).
- Badge "Count" labels: centred on the red dot (cx 17.5, 30 px wide, ax C): they show 1-9, "9+" or "!" at runtime.
- SPAWN "Title": centred on the jelly body (cx 144.5, 230 px, ax C): it reads SPAWN / SPAWNING... at runtime.
- Coins / Gems "Counter": 220 px wide, left edge kept (numbers grow to the right; the binder lays the + after them).
- "Version": 520 px wide, centred (country names and ping vary).
"""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, sub, align, widen

lines = load("plan_raw.lua")
out = []
for l in lines:
    i, p, k, n = head(l)
    if n == "Art" and i == 3:
        l = sub(l, "n", '"Plate"')
    elif n == "Count":
        l = sub(sub(l, "cx", "17.5"), "w", "30")
        l = align(l, "C")
    elif n == "Title" and i == 87:
        l = sub(sub(l, "cx", "144.5"), "w", "230")
        l = align(l, "C")
    elif n == "Counter":
        l = widen(l, 220, keep="L")
    elif n == "Version":
        l = widen(l, 520, keep="C")
    out.append(l)
save("plan_fixed.lua", out)
print("plan_fixed.lua:", len(out), "lines")
for l in out:
    i, p, k, n = head(l)
    if n in ("Plate", "Count", "Counter", "Version") or (n == "Title" and i == 87):
        print(" ", l[:150])
