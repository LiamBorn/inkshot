"""Plan fixes for the NewInkShot Settings import (TEMP kit 2427:3), plan_raw.lua -> plan_fixed.lua. Changes:
- Tab plates (i5, 9, 13, 17, 21): the kit exported them white at 42 %; prepare's output is made opaque after prepare.py
  (post_prepare.py) and the line gets imgT=0.58, so the default look (dark #0A0514 at 42 %) is unchanged and the binder can
  paint the selected look (white, ImageTransparency 0).
- Tab labels (i6 ...) and the foot labels (LOBBY, RESET TAB): centred on their own Figma centre, 190 / 160 px wide.
- Row titles / captions keep their left edge and get the room they really have before the row's control (slider 340,
  toggle 360, dropdown 310, key 245, swatch 330); the binder fits each title to its box.
- The slider value centres in its box (100 px); the dropdown value keeps its left edge, 104 px (up to the arrow).
- Key1 / Key2 centre on the frames' two key slots (row x 315.2 and 386.0, the KEYBINDS board's columns), 66 px each.
- The info title and the description get the underline's width (367 px).
"""
import sys, re; sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import *
lines = load("plan_raw.lua")
by = {int(re.match(r"\{i=(\d+),", l).group(1)): n for n, l in enumerate(lines)}
def ed(i, fn): lines[by[i]] = fn(lines[by[i]])
def text_centre(l):  # the planner's one-line box is the text's width * 1.06 + 4, from the text's left edge (ax L)
    cx, w = get(l, "cx"), get(l, "w"); left = cx - w / 2; return left + (w - 4) / 1.06 / 2
def centre(l, cx, w):
    l = align(l, "C"); return sub(sub(l, "cx", "%g" % round(cx, 2)), "w", "%g" % w)
for i in (5, 9, 13, 17, 21):
    ed(i, lambda l: l.replace('n="Plate",', 'n="Plate",imgT=0.58,', 1))
for i in (6, 10, 14, 18, 22):
    ed(i, lambda l: centre(l, text_centre(l), 190))
for i in (97, 101):
    ed(i, lambda l: centre(l, text_centre(l), 160))
for i, w in ((33, 340), (34, 340), (51, 360), (52, 360), (60, 310), (61, 310), (70, 245), (78, 330), (90, 367), (92, 367)):
    ed(i, lambda l, w=w: widen(l, w, "L"))
ed(47, lambda l: centre(l, 55, 100))
ed(65, lambda l: widen(l, 104, "L"))
ed(71, lambda l: centre(l, 315.2, 66))
ed(72, lambda l: centre(l, 386.0, 66))
save("plan_fixed.lua", lines)
for i in (5, 6, 22, 33, 47, 65, 71, 72, 90, 92, 97, 101): print(lines[by[i]])
