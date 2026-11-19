"""Inventory plan fixes (run once on the planner's plan_raw.lua, before prepare.py).
- SideBtn1-3 are buttons (the planner only makes names ending in "Btn" buttons; these end in a digit);
- texts sized to their sample words would shrink when a longer word is typed in, so each box gets the room it has:
  Heading.Title 420 px (left edge kept); CrateCard.Title centred on the card, 330 px (up to its CloseBtn);
  CrateCard.Count 100 px (left edge kept, room for "x999"); slot Count right-aligned on the slot's right edge, 48 px;
  odds rows: WeaponName 200 px and Description 300 px (left edges kept), Chance right-aligned at the row's end, 100 px."""
import re
lines = [l.rstrip(",\n") for l in open("plan_raw.lua") if l.strip()]

def sub(line, key, value):
    out, n = re.subn(r"([{,]" + key + r"=)(\"[^\"]*\"|[-\d.]+)", lambda m: m.group(1) + value, line, count=1)
    assert n == 1, (key, line)
    return out

def get(line, key):
    return float(re.search(r"[{,]" + key + r"=([-\d.]+)", line).group(1))

def align(line, ax):
    line = re.sub(r',ax="[LR]"', "", line)
    return line if ax == "C" else line.replace(',t="', ',ax="%s",t="' % ax, 1)

names = {}
for line in lines:
    m = re.search(r'\{i=(\d+),p=(\d+),k="(\w)",n="(\w+)"', line)
    names[int(m.group(1))] = (m.group(4), int(m.group(2)))

def left_keep(line, w):  # widen a left-aligned box to w px, its left edge fixed
    left = get(line, "cx") - get(line, "w") / 2
    return sub(sub(line, "cx", "%g" % round(left + w / 2, 2)), "w", "%g" % w)

out, changed = [], 0
for line in lines:
    old = line
    m = re.search(r'\{i=(\d+),p=(\d+),k="(\w)",n="(\w+)"', line)
    i, p, k, n = int(m.group(1)), int(m.group(2)), m.group(3), m.group(4)
    parent = names.get(p, ("", 0))[0]
    if re.fullmatch(r"SideBtn\d", n):
        line = line.replace(',k="F",', ',k="B",', 1)
    elif k == "T":
        if parent == "Heading" and n == "Title":
            line = left_keep(line, 420)
        elif parent == "CrateCard" and n == "Title":
            line = align(sub(sub(line, "cx", "300"), "w", "330"), "C")
        elif parent == "CrateCard" and n == "Count":
            line = left_keep(line, 100)
        elif parent.startswith("Slot") and n == "Count":
            line = align(sub(sub(line, "cx", "89"), "w", "48"), "R")
        elif parent == "Info" and n == "WeaponName":
            line = left_keep(line, 200)
        elif parent == "Info" and n == "Description":
            line = left_keep(line, 300)
        elif parent == "Info" and n == "Chance":
            line = align(sub(sub(line, "cx", "373"), "w", "100"), "R")
    changed += line != old
    out.append(line)
open("plan_fixed.lua", "w").write(",\n".join(out) + "\n")
print("changed", changed, "lines")
for l in out:
    if re.search(r'n="(SideBtn\d|Title|Count|WeaponName|Description|Chance)"', l) and ("Slot1," in l or True):
        pass
print("\n".join(l[:150] for l in out if re.search(r'n="SideBtn1"|i=4,|i=8,|i=10,|i=72,|i=152,|i=153,|i=154,', l)))
