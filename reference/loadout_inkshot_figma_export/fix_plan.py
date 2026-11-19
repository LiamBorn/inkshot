"""Loadout plan fixes (run once on plan_raw.lua, before prepare.py). Texts are sized to their sample words; each box
gets the room it really has, so real names fit (the binder writes them at runtime):
- Title 1100 px centred (names + " · <skin>"); KillsPill Count 140 px, left edge kept; GemCounter 135 px, left kept;
- WeaponCard rows: Value 130 px right-aligned at the row's right edge (room for "1,500 RPM" + a ▲/▼ arrow cell);
- Picture ItemName 262 px centred; slot cards ItemName right-aligned at x 384 of the card, 260 px;
- ability / tile ItemName 110 / 108 px centred; the locked tile's Price 104 px centred;
- button Labels 160 px centred; BuyBtn Label left-aligned just after its Coin, 84 px;
- SearchBar Placeholder left-aligned, 600 px (it becomes the TextBox's area at runtime);
- every Face (tiles, cards, abilities, buttons, the card Picture) and FaceCommon / FaceUncommon / FaceRare / FaceLegendary hold their own colour layer under the overlays, so Figma's
  export is already right: their blend tag is dropped so prepare.py does not bake them a second time."""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import *
import re

lines = load("plan_raw.lua")
nm = names(lines)
out, changed = [], []
for line in lines:
    old = line
    i, p, k, n = head(line)
    parent = nm.get(p, ("", 0))[0]
    grand = nm.get(nm.get(p, ("", 0))[1], ("", 0))[0]
    if k == "T":
        if n == "Title" and p == 0:
            line = widen(line, 1100, "C")
        elif n == "Count" and parent == "KillsPill":
            line = widen(line, 140, "L")
        elif n == "GemCounter":
            line = widen(line, 135, "L")
        elif n == "Value" and parent.startswith("Row"):
            line = widen(line, 130, "R")
        elif n == "ItemName" and parent == "Picture":
            line = widen(line, 262, "C")
        elif n == "ItemName" and parent.endswith("Card"):
            line = align(sub(sub(line, "cx", "254"), "w", "260"), "R")
        elif n == "ItemName" and parent.startswith("Ability"):
            line = widen(line, 110, "C")
        elif n == "ItemName" and parent.startswith("Tile"):
            line = widen(line, 108, "C")
        elif n == "Price" and parent.startswith("Tile"):
            line = widen(line, 104, "C")
        elif n == "Label" and parent == "BuyBtn":
            line = align(sub(sub(line, "cx", "121"), "w", "84"), "L")
        elif n == "Label" and parent.endswith("Btn") and grand == "Buttons":
            line = widen(line, 160, "C")
        elif n == "Placeholder":
            left = get(line, "cx") - get(line, "w") / 2
            line = align(sub(sub(line, "cx", "%g" % round(left + 300, 2)), "w", "600"), "L")
    if re.fullmatch(r"Face(Common|Uncommon|Rare|Legendary)?", n):
        line = line.replace(',blend="OVERLAY"', '')
    if line != old:
        changed.append("%d %s/%s" % (i, parent, n))
    out.append(line)
save("plan_fixed.lua", out)
print(len(changed), "changed:", ", ".join(changed))
