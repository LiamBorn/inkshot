"""Plan fixes for the Pick A Map import (2246:3225), plan_raw.lua -> plan_fixed.lua.
Changes:
- MapName (Card1 i17, Card2 i39, Card3 i60): left-aligned at the text's own left edge and widened to the plan's D6 row
  (352 px on a rest card, 352 x 1.0873 = 382.7 on the Selected card), so a longer map name shrinks to fit instead of
  overflowing the card (the label is a FitLine under TextScaled).
- Mode tag labels (i20, i42, i63): centred on their pill (70 px wide) so CTF / TDM / FFA all sit in the middle.
"""
import sys; sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import *
lines = load("plan_raw.lua")
by = {head(l)[0]: n for n, l in enumerate(lines)}
def name_row(i, W):
    l = lines[by[i]]
    cx, w = get(l, "cx"), get(l, "w")
    tw = (w - 4) / 1.06                       # the planner's box = text width x 1.06 + 4, centred on the text
    left = cx - tw / 2
    l = align(l, "L")
    l = sub(sub(l, "cx", "%g" % round(left + W / 2, 2)), "w", "%g" % W)
    lines[by[i]] = l
name_row(17, 352); name_row(39, 352); name_row(60, 382.7)
for i, pill in ((20, 19), (42, 41), (63, 62)):
    l = lines[by[i]]
    l = align(l, "C")
    l = sub(sub(l, "cx", "%g" % get(lines[by[pill]], "cx")), "w", "70")
    lines[by[i]] = l
save("plan_fixed.lua", lines)
for i in (17, 39, 60, 20, 42, 63): print(lines[by[i]])
