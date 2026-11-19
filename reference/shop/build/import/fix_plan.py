"""plan_raw.lua -> plan_fixed.lua for the FinalShop raw import (ShopScreen_Import). Changes (text boxes only):
- labels are sized to their sample words: widen each to the room it has (titles / sub lines / includes / timer / refresh
  keep their left edge; prices, headers, BACK, the sticker and counts stay centred);
- BEST VALUE (the 3,000 pack's tag, lead 2026-11-04): FredokaOne runs it to the 121 px tag's edges, so its box is 106
  wide (TextScaled fits it with the ~7.5 px inset POPULAR has);
- card names and sub lines: Figma draws them centred in the card (auto-width boxes placed in the middle), so they become
  centred labels on their own Figma centre (x 130.7 / 130.2 / 129.4 in the card), 230 wide, so a longer item name stays centred."""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, get, sub, align, widen

lines = load("plan_raw.lua")
by = {head(l)[0]: k for k, l in enumerate(lines)}
def W(i, w, keep):
    lines[by[i]] = widen(lines[by[i]], w, keep)
changes = []
for i, w, keep in [(11, 118, "C"), (21, 200, "C"), (30, 420, "L"), (31, 380, "L"), (36, 380, "L"), (40, 160, "L"),
                   (44, 220, "C"), (49, 220, "C"), (56, 72, "C"), (60, 260, "C"), (61, 220, "L"), (120, 260, "C"),
                   (176, 106, "C")]:
    W(i, w, keep); changes.append(i)
names = {head(l)[0]: head(l) for l in lines}
for k, l in enumerate(lines):
    i, p, kind, n = head(l)
    if kind != "T":
        continue
    parent = names.get(p)
    if parent and parent[3] in ("Card1", "Card2", "Card3") and n in ("Name", "Sub"):
        l = align(l, "C")
        l = sub(l, "cx", "%g" % round(get(l, "cx") - get(l, "w") / 2 + (get(l, "w") - 4) / 2.12, 1))
        l = sub(l, "w", "230")
        lines[k] = l; changes.append(i)
    elif n == "Label" and parent and parent[3] in ("BuyBtn", "SelectedBuy") and get(l, "w") < 160:
        lines[k] = widen(l, 170, "C"); changes.append(i)
save("plan_fixed.lua", lines)
print("plan_fixed.lua:", len(lines), "lines,", len(changes), "labels changed:", changes)
