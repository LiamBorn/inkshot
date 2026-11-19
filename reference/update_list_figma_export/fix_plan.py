"""plan_raw.lua -> plan_fixed.lua for the Update List import (Figma 1701:101).

Changes:
- F1 draw order: each card's Panel (moved up from "Mechanic's Shack") is drawn right after its Art, under the texts
  (the planner appends moved layers last, which would have put the white panel over the name and description).
- F2 Pager / F3 CloseBtn: Figma's group opacity 35 % becomes each part's own transparency (Box 0.65, Glyph 0.65,
  Pill 0.65, CountText 0.65) instead of a CanvasGroup, so a hovered box can light to 100 % on its own (PLAN D6 / M11).
- F4 PrevBtn upright: Figma draws it as the > box turned 180 deg; in Studio it is an unturned box with "<".
- F5 UpdateName: a 2-line paragraph box at the Figma spot (225 x 57.7, top 25 px into the panel, left-aligned);
  the binder lays it out per update (PLAN D4) and sizes the text per screen (no FitLine).
- F6 Description: a 3-line paragraph box at the Figma spot for a two-line name (273 x 55.8, 83 px into the panel).
- F7 Tag ("UPDATE N", turned -90): 82 px long so "UPDATE 99" fits, its bottom end kept where Figma has it (it grows
  upward, PLAN §3).
- F8 Title centred on the board (Roblox's FredokaOne is ~20 % wider than Fredoka here: left-aligned it would drift right).
"""
import re, sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, names, sub, align, get

lines = load("plan_raw.lua")
nm = names(lines)

def drop(line, key):
    out, n = re.subn(r",%s=(\{[^{}]*\}|\"[^\"]*\"|[-\d.]+)" % key, "", line, count=1)
    assert n == 1, (key, line)
    return out

def alpha(line, key, a):   # set the 4th number of a {r,g,b,a} field
    m = re.search(r"([{,]%s=\{)([-\d.]+),([-\d.]+),([-\d.]+),([-\d.]+)\}" % key, line)
    assert m, (key, line)
    return line[:m.start()] + "%s%s,%s,%s,%s}" % (m.group(1), m.group(2), m.group(3), m.group(4), a) + line[m.end():]

fixed = []
for line in lines:
    i, p, k, n = head(line)
    parent = nm[p][0] if p else ""
    grand = nm[nm[p][1]][0] if p and nm[p][1] else ""
    if n in ("Pager", "CloseBtn"):
        line = drop(line, "op")
    elif n == "PrevBtn":
        line = drop(line, "r")
    elif n == "Box" and parent in ("NextBtn", "PrevBtn", "CloseBtn"):
        line = alpha(line, "bg", 0.65)
    elif n == "Glyph" and parent in ("NextBtn", "PrevBtn", "CloseBtn"):
        line = alpha(line, "color", 0.65)
        if parent == "PrevBtn":
            line = sub(line, "t", '"<"')
    elif n == "Pill":
        line = line.replace(",img=", ",imgT=0.65,img=", 1)
    elif n == "CountText":
        line = alpha(line, "color", 0.65)
    elif n == "UpdateName":
        line = sub(sub(sub(sub(line, "cx", "135.5"), "cy", "360.9"), "w", "225"), "h", "57.7")
        line = line.replace(",ax=", ",multi=1,ax=", 1)
    elif n == "Description":
        line = sub(sub(sub(sub(line, "cx", "160.5"), "cy", "417.9"), "w", "273"), "h", "55.8")
    elif n == "Tag":
        w0, cy0 = get(line, "w"), get(line, "cy")
        line = sub(sub(line, "w", "82"), "cy", "%g" % round(cy0 - (82 - w0) / 2, 2))
    elif n == "Title":
        line = sub(sub(align(line, "C"), "cx", "960.5"), "w", "600")
    fixed.append(line)

# F1: within each card, order Art, Panel, UpdateName, Description, Tag
ORDER = {"Art": 0, "Panel": 1, "UpdateName": 2, "Description": 3, "Tag": 4}
out, i = [], 0
while i < len(fixed):
    _, p, k, n = head(fixed[i])
    if n.startswith("Card") and k == "B":
        card_i = head(fixed[i])[0]
        out.append(fixed[i]); i += 1
        kids = []
        while i < len(fixed) and head(fixed[i])[1] == card_i:
            kids.append(fixed[i]); i += 1
        kids.sort(key=lambda l: ORDER[head(l)[3]])
        out.extend(kids)
    else:
        out.append(fixed[i]); i += 1
assert len(out) == len(lines)
save("plan_fixed.lua", out)
print("plan_fixed.lua:", len(out), "lines")
for l in out:
    if any(s in l for s in ('n="Card1"', 'n="Art"', 'n="Panel"', 'n="UpdateName"', 'n="Description"', 'n="Tag"', 'n="PrevBtn"', 'n="Pager"', 'n="Title"', 'n="Pill"')) and ('p=16' in l or 'p=0' in l or 'p=1,' in l or 'p=2,' in l or 'n="Card1"' in l):
        print(l[:170])
