"""plan_raw.lua -> plan_fixed.lua for the Admin Dashboard v2 import.
Changes (the binder writes other titles / values into these labels, so each gets the room it really has):
- every row's Title and Sub: widened from the left edge (x 18) to just before that row's control
  (toggle 316, dropdown 265, buttons 199, stepper 251, confirm 291, text 176, slider: the whole row, 392);
- slider Value: 60 px from its left edge (room for "3.00x");
- dropdown Label: 104 px from x 6 (stops before the arrow);
- Toast Message: 356 px from its left edge; DropList Header 222 px, ItemName 140 px (left edges kept).
"""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, names, get, widen, sub

lines = load("plan_raw.lua")
nm = names(lines)
kids = {}
for l in lines:
    i, p, k, n = head(l)
    kids.setdefault(p, []).append(n)
CTRL = {"Switch": 316, "Dropdown": 265, "Buttons": 199, "Stepper": 251, "Confirm": 291, "Input": 176, "Slider": 410}
out = []
changed = 0
for l in lines:
    i, p, k, n = head(l)
    parent = nm.get(p, ("", 0))[0]
    if k == "T" and n in ("Title", "Sub"):
        ctrl = next((CTRL[c] for c in kids.get(p, []) if c in CTRL), 410)
        l = widen(l, ctrl - 18 - 8, "L"); changed += 1
    elif k == "T" and n == "Value" and parent == "Slider":
        l = widen(l, 60, "L"); changed += 1
    elif k == "T" and n == "Label" and parent == "Dropdown":
        l = sub(sub(l, "cx", "58"), "w", "104"); changed += 1
    elif k == "T" and n == "Message":
        l = widen(l, 356, "L"); changed += 1
    elif k == "T" and n == "Header":
        l = widen(l, 222, "L"); changed += 1
    elif k == "T" and n == "ItemName":
        l = widen(l, 140, "L"); changed += 1
    out.append(l)
save("plan_fixed.lua", out)
print("plan_fixed.lua:", len(out), "elements,", changed, "labels widened")
