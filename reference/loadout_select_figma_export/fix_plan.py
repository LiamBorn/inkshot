"""LoadoutSelect (1014:147) plan fixes, run once on plan_raw.lua before prepare.py:
- F1 straighten the cells: Figma draws every slot / tile rotated -90 with its insides turned back; Roblox can't clip
  inside a rotated frame, so Slot1-3 and Tile1-10 become upright buttons. Base keeps r=-90 (its gradient and edge look
  the same); Render, Badge and Names lose their r=90 and move to their upright spots (number top right, name at the
  bottom). The Stroke (6 px white outside, square) needs nothing.
- F2 Header.Label: 650 px wide inside the 690 px pill (was 742, wider than the pill), so a long map name
  ("Map: Tidewater Plaza") shrinks inside the pill instead of spilling past it.
Nothing else changes: the binder session restructures this import into Drafts.EquipScreen_V3 (CONTRACT.md)."""
import re, sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, names, get, sub, widen

lines = load("plan_raw.lua")
nm = names(lines)
cells = {i: get(l, "w") for l in lines for (i, p, k, n) in [head(l)] if re.match(r"^(Slot|Tile)\d+$", n) and k == "B"}


def unrot(cx, cy, size):
    """A point in a -90-rotated square cell's own frame -> the upright cell's frame."""
    return cy, size - cx


fmt = lambda v: "%g" % round(v, 2)
out = []
for line in lines:
    i, p, k, n = head(line)
    if i in cells:
        line = re.sub(r",r=-90", "", line)
    elif p in cells:
        size = cells[p]
        if n == "Base":
            line = line.replace('n="Base",', 'n="Base",r=-90,')
        elif n in ("Render", "Badge", "Names"):
            ncx, ncy = unrot(get(line, "cx"), get(line, "cy"), size)
            line = sub(sub(re.sub(r",r=90", "", line), "cx", fmt(ncx)), "cy", fmt(ncy))
    elif n == "Label" and nm[p][0] == "Header":
        line = sub(widen(line, 650, "C"), "cx", "350")
    out.append(line)
save("plan_fixed.lua", out)
print("cells straightened:", len(cells), "| lines:", len(out))
