"""Plan fixes for the Party Invite import (Figma 2292:3354), plan_raw.lua -> plan_fixed.lua (+ sheet.png / rects.txt get
two extra pictures). Changes:
- i117: the M4lakuu card's avatar keeps the name "Avatar" (its Figma name escaped the scoped map).
- i17 OtherDevices: the planner merged the hidden console + phone icons into one picture; it becomes a Frame holding
  DeviceConsole (R79) and DevicePhone (R80), cut from visible clones exported at 4x (dl/icon_*_4x.png), centred on the PC
  icon's spot (the console art sits 1.2 px lower in its 26 x 23 box). The binder shows one of PC / Console / Phone.
- Names and usernames are live data: card PlayerName 185 px and Username 180 px wide (left edge kept); your card's
  PlayerName 200 px (the binder moves the device icon after the name) and Username 220 px. A longer name shrinks (FitLine).
- INVITE and its state labels (SENT, JOINED!, DECLINED, NO ANSWER) centred on the button (cx 60.8, 110 px).
- MemberOptions labels centred on their bars (cx 95, 180 px); EmptyList centred (700 px).
"""
import sys; sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import *
from PIL import Image
lines = load("plan_raw.lua")
import re
by = {int(re.match(r"\{i=(\d+),", l).group(1)): n for n, l in enumerate(lines)}
def ed(i, fn): lines[by[i]] = fn(lines[by[i]])
ed(117, lambda l: l.replace('n="Avatar(placeholder·emptyinthereference,notloaded)"', 'n="Avatar"'))
ed(17, lambda l: '{i=17,p=11,k="F",n="OtherDevices",v=0,cx=210.2,cy=34,w=29,h=25}')
cards = [72, 106, 115, 124, 133, 142, 151, 160, 169, 178, 187, 196]
for c in cards:
    ed(c + 4 if c == 72 else c + 3, lambda l: widen(l, 185, "L"))     # PlayerName
    ed(c + 5 if c == 72 else c + 4, lambda l: widen(l, 180, "L"))     # Username
ed(14, lambda l: widen(l, 200, "L")); ed(16, lambda l: widen(l, 220, "L"))
def centre(l, cx, w):
    l = align(l, "C"); return sub(sub(l, "cx", "%g" % cx), "w", "%g" % w)
for i in [81, 114, 123, 132, 141, 150, 159, 168, 177, 186, 195, 204, 86, 91, 95, 99]:
    ed(i, lambda l: centre(l, 60.8, 110))
for i in (30, 33, 36):
    ed(i, lambda l: centre(l, 95, 180))
ed(205, lambda l: centre(l, get(l, "cx"), 700))
# the two icon pictures, appended after every element (their parent i17 comes first)
lines.append('{i=206,p=17,k="L",n="DeviceConsole",img="R79",cx=14.5,cy=13.7,w=29,h=19}')
lines.append('{i=207,p=17,k="L",n="DevicePhone",img="R80",cx=14.5,cy=12.5,w=16,h=24}')
save("plan_fixed.lua", lines)
# sheet: add the icons at 2x below the planner's sheet (rects in 1x sheet px)
sh = Image.open("sheet.png").convert("RGBA")
H1 = sh.height // 2
add = [("R79", "dl/icon_console_4x.png", 0, H1 + 8), ("R80", "dl/icon_phone_4x.png", 40, H1 + 8)]
newh = (H1 + 8 + 30) * 2
can = Image.new("RGBA", (sh.width, newh), (0, 0, 0, 0)); can.paste(sh, (0, 0))
rects = ";".join(r for r in open("rects.txt").read().strip().split(";") if not r.startswith("R6 "))   # R6 = the merged icons, replaced
for key, f, x, y in add:
    im = Image.open(f).convert("RGBA"); im = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
    can.paste(im, (x * 2, y * 2)); rects += ";%s %d %d %d %d" % (key, x, y, im.width // 2, im.height // 2)
    print(key, f, im.size)
can.save("sheet.png"); open("rects.txt", "w").write(rects)
print("sheet", can.size, "| rects:", rects.count(";") + 1)
for i in (14, 16, 17, 76, 77, 81, 86, 205): print(lines[by[i]] if i in by else '')
