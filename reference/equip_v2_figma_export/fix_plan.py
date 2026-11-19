"""EquipScreen v2 plan fixes (run once on the planner's plan_raw.lua, before prepare.py).
Texts were sized to their sample words (planner: Figma width x 1.06 + 4), which lets some boxes stick out of the part
they label, so a longer name would overflow instead of shrinking. Each centred label gets the room it really has:
- Header.Label 660 px (inside the 696 px pill; "Map: <any map>");
- Slot*.ItemName and Tile*.ItemName 120 px (128 px slot / tile, 4 px each side);
- Loadout*.Item*.ItemName 78 px (80 px cells, so neighbours never touch: "Burst Rifle", "Tidal Slam");
- Tab.Label 118 px (128 px tab), Edited.Label 70 px (76 px tag), SkipTag.Label 150 px (160 px tag);
- BackBtn.Key 92 px (100 px key cap, "Backspace").
Nothing else changes (buttons are already ImageButtons via params.json)."""
import sys, os
sys.path.insert(0, os.path.expanduser("~/.claude/skills/figma-roblox-ui-import/scripts"))
from plan_tools import load, save, head, names, widen

lines = load("plan_raw.lua")
nm = names(lines)
parent_name = lambda p: nm.get(p, ("", 0))[0]
grand = lambda p: parent_name(nm.get(p, ("", 0))[1])
out, changed = [], []
for line in lines:
    i, p, k, n = head(line)
    par = parent_name(p)
    new = line
    if k == "T":
        if par == "Header" and n == "Label":
            new = widen(line, 660, "C")
        elif n == "ItemName" and (par.startswith("Slot") or par.startswith("Tile")):
            new = widen(line, 120, "C")
        elif n == "ItemName" and par.startswith("Item") and grand(p).startswith("Loadout"):
            new = widen(line, 78, "C")
        elif par == "Tab" and n == "Label":
            new = widen(line, 118, "C")
        elif par == "Edited" and n == "Label":
            new = widen(line, 70, "C")
        elif par == "SkipTag" and n == "Label":
            new = widen(line, 150, "C")
        elif par == "BackBtn" and n == "Key":
            new = widen(line, 92, "C")
    if new != line:
        changed.append("%d %s.%s" % (i, par, n))
    out.append(new)
save("plan_fixed.lua", out)
print(len(changed), "labels fitted:", ", ".join(changed[:6]), "...")
