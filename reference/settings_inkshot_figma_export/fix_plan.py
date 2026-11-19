"""Settings Build plan fixes (run once on plan_raw.lua, before prepare.py). The binder writes every label at runtime,
so each text box gets the room it really has instead of its sample word:
- row Label (slider / toggle / choice / bind): left edge kept; 440 / 520 / 420 / 560 px (up to the controls);
- HeaderRow.Label and InfoHeader.Label: centred, 700 / 380 px;
- slider Min: right-aligned, its right edge 10 px left of the track, 70 px; Max: left-aligned 10 px right of the track, 70 px;
- Knob.Value: the whole knob (centred);
- CreditRow.PlayerName 420 px (left kept) and Role 340 px right-aligned at the row's right edge (19 px in);
- Info Description: 372 x 300 px from the box's top-left (multi-line);
- tab Labels 150 px centred on their sample (CROSSHAIR is the longest);
- Version stays 640 px centred."""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import *

lines = load("plan_raw.lua")
nm = names(lines)
out, changed = [], 0
for line in lines:
    old = line
    i, p, k, n = head(line)
    parent = nm.get(p, ("", 0))[0]
    if k == "T":
        if n == "Label" and parent == "SliderRow":
            line = widen(line, 440, "L")
        elif n == "Label" and parent == "ToggleRow":
            line = widen(line, 520, "L")
        elif n == "Label" and parent == "ChoiceRow":
            line = widen(line, 420, "L")
        elif n == "Label" and parent == "BindRow":
            line = widen(line, 560, "L")
        elif n == "Label" and parent in ("HeaderRow",):
            line = widen(line, 700, "C")
        elif n == "Label" and parent == "InfoHeader":
            line = widen(line, 380, "C")
        elif n == "Label" and parent.endswith("TabBtn"):
            line = widen(line, 150, "C")
        elif n == "Min" and parent == "SliderRow":
            # track left edge in the row = Slider.cx - 105.6 = 512.6
            line = align(sub(sub(line, "cx", "467.6"), "w", "70"), "R")
        elif n == "Max" and parent == "SliderRow":
            line = align(sub(sub(line, "cx", "768.8"), "w", "70"), "L")
        elif n == "Value" and parent == "Knob":
            line = sub(sub(line, "cx", "21.1"), "w", "42.2")
        elif n == "PlayerName":
            line = widen(line, 420, "L")
        elif n == "Role":
            line = align(sub(sub(line, "cx", "%g" % (764.2 - 19 - 170)), "w", "340"), "R")
        elif n == "Description" and parent == "InfoPanel":
            left, top = get(line, "cx") - get(line, "w") / 2, get(line, "cy") - get(line, "h") / 2
            line = sub(sub(sub(sub(line, "cx", "%g" % round(left + 186, 2)), "w", "372"), "cy", "%g" % round(top + 150, 2)), "h", "300")
    changed += line != old
    out.append(line)
save("plan_fixed.lua", out)
print("changed", changed, "lines")
