"""plan_raw.lua -> plan_fixed.lua for the FinalSettings · Build import (Figma 1549:38).

Changes (all in design px of the 1920 x 1080 board):
- Background / Fades: exactly 1920 x 1080 (their rects in rects.txt drop the planner's 1 px margin too).
- Splats (PanelSplats.TopLeft / TopRight / BottomRight, BorderSplat, Rail.SelectedSplat): the Map Voting voter splat
  itself (raw image c0c1118a, white) at its exact size (190 / 130 / 190 / 120 / 147), tinted #49F365 with ImageColor3,
  turned by Rotation (Figma rotation * -1). In Figma each is an alpha mask over a green rect, so the sheet picture
  would be green and untinted; post_prepare.py makes the picture pure white (alpha kept).
- Rail: the box is the tab column (x 16.82, w 401.41, from the first tab's top 144.75 to the last tab's bottom),
  not the content box the planner made (that one reached 59 px past the board's left edge because of
  SelectedSplat). Children are shifted so nothing moves. SelectedSplat's centre lands at (8.0, 66.0) in the Rail =
  8 px in from the selected tab's left edge and 66 px down from its top (CONTRACT section 0).
- HeaderRow: no ClipsDescendants (the frame clipped in Figma only so the planner kept its 1342 x 44 box).
- Prototypes: Visible = false (the rows are templates; the screen clones them).
- ToggleRow.OffLabel: 83.04 px lower. The Figma copy sat 83 px above its row when the plan was read (it was placed
  against the row group's bounds after they had grown to include it); it was then moved in Figma to Show FPS's own
  offset (1259.83, 29.14 from the row), which this matches.
- Texts: one-line labels are sized to their sample words; they are widened to the room they really have (titles
  and descriptions keep their left edge, centred captions their centre). The RESET label is centred on its button
  (Figma has it left-aligned in a word-sized box). The key-binds hint is right-aligned at its right edge.
- Glows (ToggleRow.Glow, OptionSelected.Glow, Save.Glow, Tab*.Glow): tint #49F365 (post_prepare.py whitens them),
  so ImageColor3 can turn a glow red.
- Tab*.Inactive and Reset.Art (one grey + a black drop shadow): tint #1A1A1A / #262626 (post_prepare.py makes the
  grey white and keeps the shadow black), so hover can lighten them with ImageColor3."""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, get, sub, align, widen

lines = load("plan_raw.lua")
idx = {head(l)[0]: n for n, l in enumerate(lines)}


def L(i):
    return lines[idx[i]]


def setl(i, line):
    lines[idx[i]] = line


def name_of(i):
    return head(L(i))[3]


def add(i, field):
    """Append a field (e.g. 'tint={73,243,101}') before the closing brace."""
    line = L(i)
    assert line.endswith("}"), line
    setl(i, line[:-1] + "," + field + "}")


GREEN = "tint={73,243,101}"

# --- Background / Fades: exact board size
for i in (1, 2):
    setl(i, sub(sub(L(i), "w", "1920"), "h", "1080"))

# --- splats: the raw voter splat at its exact size, tinted green
SPLATS = {4: 190, 5: 130, 6: 190, 8: 120, 81: 147}
for i, size in SPLATS.items():
    line = sub(sub(L(i), "w", str(size)), "h", str(size))
    line = line.replace(',img="', ',fill="c0c1118a:FILL",img="', 1)
    setl(i, line)
    add(i, GREEN)

# --- Rail: box = the tab column, children shifted so they keep their place
rail = 80
cx, cy, w, h = get(L(rail), "cx"), get(L(rail), "cy"), get(L(rail), "w"), get(L(rail), "h")
old_left, old_top = cx - w / 2, cy - h / 2
tabs = [i for i in idx if head(L(i))[1] == rail and name_of(i).startswith("Tab")]
tab_bottom = max(old_top + get(L(i), "cy") + get(L(i), "h") / 2 for i in tabs)
new_left, new_top, new_w = 16.82, 144.75, 401.41
new_h = round(tab_bottom - new_top, 2)
setl(rail, sub(sub(sub(sub(L(rail), "cx", "%g" % round(new_left + new_w / 2, 2)), "cy", "%g" % round(new_top + new_h / 2, 2)),
                   "w", "%g" % new_w), "h", "%g" % new_h))
dx, dy = old_left - new_left, old_top - new_top
for i in idx:
    if head(L(i))[1] == rail:
        setl(i, sub(sub(L(i), "cx", "%g" % round(get(L(i), "cx") + dx, 2)), "cy", "%g" % round(get(L(i), "cy") + dy, 2)))

# --- HeaderRow: no clipping; Prototypes hidden
setl(51, L(51).replace(",clip=1", ""))
setl(14, L(14).replace(',n="Prototypes",', ',n="Prototypes",v=0,', 1))
assert name_of(31) == "OffLabel"
setl(31, sub(L(31), "cy", "%g" % round(get(L(31), "cy") + 83.04, 1)))

# --- texts
setl(10, widen(L(10), 800, "L"))            # Header.Title
setl(11, widen(L(11), 900, "L"))            # Header.Subtitle
for i in (17, 25, 34, 45, 57):              # row Titles
    setl(i, widen(L(i), 700, "L"))
for i in (18, 26, 35, 46, 58):              # row Desc
    setl(i, widen(L(i), 700, "L"))
setl(22, widen(L(22), 60, "L"))             # SliderRow.Value (left edge fixed, as in the preview)
setl(38, widen(L(38), 104, "C"))            # Option.Label
setl(42, widen(L(42), 133, "C"))            # OptionSelected.Label
setl(50, widen(L(50), 116, "C"))            # Keycap.Label
setl(52, widen(L(52), 400, "L"))            # HeaderRow.Label
# HeaderRow.Hint: right-aligned, its right edge where the Figma text ends (row x 1319.9 = the rule's end)
hint = L(54)
right = get(hint, "cx") - get(hint, "w") / 2 + (get(hint, "w") - 4) / 1.06
hint = sub(sub(hint, "w", "500"), "cx", "%g" % round(right - 250, 2))
setl(54, align(hint, "R"))
setl(68, widen(L(68), 500, "L"))            # Footer.Version
reset_lab = sub(sub(L(72), "cx", "88.5"), "w", "160")
setl(72, align(reset_lab, "C"))             # Reset.Label centred on its button
setl(76, widen(L(76), 160, "C"))            # Save.Label
setl(79, widen(L(79), 240, "C"))            # Back.Label
setl(86, widen(L(86), 300, "L"))            # TabGeneral.Label (selected look: left-aligned)
for i in (92, 98, 104):                     # the other tabs' labels (unselected look: centred)
    setl(i, widen(L(i), 360, "C"))

# --- recolourable glows and grey arts
for i in (27, 40, 74, 83, 89, 95, 101):
    assert name_of(i) == "Glow", (i, name_of(i))
    add(i, GREEN)
for i in (84, 90, 96, 102):
    assert name_of(i) == "Inactive", (i, name_of(i))
    add(i, "tint={26,26,26}")
assert name_of(70) == "Art"
add(70, "tint={38,38,38}")

save("plan_fixed.lua", lines)
print("wrote plan_fixed.lua:", len(lines), "elements; Rail box", new_left, new_top, new_w, new_h, "shift", round(dx, 2), round(dy, 2))
