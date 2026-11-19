"""Brainrot plan fixes (plan_raw.lua -> plan_fixed.lua, before prepare.py; post_prepare.py fixes the pixels after).
- ProgressBar.Segment1-8: Figma rotated each rectangle -90; the pictures are turned upright in post_prepare.py, so
  here each box becomes 155x65 with no Rotation (scripts can resize / tint them without rotated maths);
  blend tags dropped (fill-level blends inside one layer: the export already shows them).
- ProgressBar.Avatar: Figma has a 50 % black disc under the headshot; kept as the ImageLabel's background.
- TopButtons labels 280 px and SideMenu labels 110 px, centred on the Figma text's centre (Figma left-aligned the
  sample words, and the planner widened those boxes to the right);
  Announcement.Message 1100 px (longer announcements fit).
- SideMenu.ShopBtn.Mark (the "!") moves into Alert, so Alert.Visible shows / hides the whole badge.
- Offers.Offer1/2 become ImageButtons (tappable products). ItemName 190 px centred, Price 100 px (left edge kept).
- RobuxIcon: Figma's hard drop shadow (0, 3, black) becomes a "RobuxIconShadow" copy under it (the same picture
  tinted black), instead of a UIShadow, which would draw a box. Rays: blend tag dropped.
- Wallet: Amount 420 px (left edge kept) for bigger numbers; FriendBoost.Label 505 px so it stops before PlusBtn.
- FriendBoost.PlusBtn: Face becomes Figma's own 2x render of the button (face + lip, extra/plusbtn_2x.png, swapped in by
  post_prepare.py) and the separate Shadow frame goes: its UIStroke would also draw the lip's missing top edge.
- Every text uses Figma's "vertical trim: cap height" (the box spans cap top to baseline, 0.7 x the font size), which
  the planner (before its 2026-10-19 fix) read as a full line box from the top: each label moves up by
  (Figma box height - 1.21 x size) / 2 so its line is centred on the Figma box (6-13 px)."""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, get, sub, align, kind, widen
import re

lines = load("plan_raw.lua")
out, changes = [], []

def drop(line, key):
    return re.sub(r"," + key + r"=(\"[^\"]*\"|\{[^{}]*(\{[^{}]*\}[^{}]*)*\}|[-\d.]+)", "", line, count=1)

# text i -> (Figma font size, Figma box height) for the cap-height trimmed boxes
TRIM = {}
for ids, sh in (((14, 17, 20), (51, 36)), ((23,), (37, 26)), ((28, 32, 38), (24, 17)), ((34,), (50, 35)),
                ((43, 49), (32, 22)), ((44, 50), (43, 30)), ((55, 58, 60), (50, 35)), ((64,), (52, 36)),
                ((68, 71, 74, 77), (29, 20))):
    for t in ids:
        TRIM[t] = sh

for line in lines:
    old = line
    i, p, k, n = head(line)
    if k == "T":
        size, box = TRIM[i]
        line = sub(line, "cy", "%g" % round(get(line, "cy") + box / 2 - size * 1.21 / 2, 2))
    if n.startswith("Segment"):
        line = drop(drop(line, "blend"), "r")
        line = sub(sub(line, "w", "155"), "h", "65")
    elif n == "Avatar":
        line = line.replace(",corner=", ",bg={0,0,0,0.5},corner=", 1)
    elif n == "Label" and p in (12, 15, 18):
        line = align(sub(sub(line, "cx", "160"), "w", "280"), "C")  # Figma text centre = button centre
    elif n == "Message":
        line = sub(line, "w", "1100")
    elif n == "Label" and p in (25, 29, 35):
        line = align(sub(sub(line, "cx", {28: "59.5"}.get(i, "60")), "w", "110"), "C")  # Figma text centres
    elif n == "Mark":
        line = sub(sub(sub(line, "p", "33"), "cx", "20"), "cy", "%g" % round(get(line, "cy") + 13, 2))  # Alert top = -13
    elif n in ("Offer1", "Offer2"):
        line = kind(line, "B")
    elif n == "Rays":
        line = drop(line, "blend")
    elif n == "ItemName":
        line = sub(sub(line, "cx", "98"), "w", "190")
    elif n == "Price":
        line = widen(line, 100, "L")
    elif n == "RobuxIcon":
        line = drop(line, "shadows")
        img = re.search(r'img="(R\d+)"', line).group(1)
        shadow = '{i=%d,p=%d,k="L",n="RobuxIconShadow",cx=%g,cy=%g,w=38,h=43,fill="c9dc3b69:FIT",img="%s",tint={0,0,0}}' % (
            78 if p == 40 else 79, p, get(line, "cx"), get(line, "cy") + 3, img)
        out.append(shadow)
        changes.append("+ " + shadow)
    elif n == "Amount":
        line = widen(line, 420, "L")
    elif n == "Label" and p == 59:
        line = widen(line, 505, "L")
    elif n == "Face":
        line = drop(line, "blend")
        line = sub(sub(sub(sub(line, "cx", "25"), "cy", "27.5"), "w", "56"), "h", "61")
    elif n == "Shadow" and p == 61:
        changes.append("- " + line)
        continue
    if line != old:
        changes.append("%s -> %s" % (old, line))
    out.append(line)

save("plan_fixed.lua", out)
print(len(changes), "changes")
for c in changes:
    print(" ", c[:230])
