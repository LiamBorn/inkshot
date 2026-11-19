"""plan_raw.lua -> plan_fixed.lua for FinalGameplayHUD (2026-10-21).

Changes:
- Top10.Trophy and TagCounter.Icon: the flatten pass made Frame + "Art"; folded back into ONE ImageLabel each (the
  Art's box, which carries the baked hard drop shadow), so the trophy can jump between cards as one part.
- CoinFeed: the big line (Unit) was moved up out of Group 521 and landed after the bonus lines; it is drawn first again
  (Figma order: Reward 1 under Reward 2-6, so the "75" coin stays on top of the plate's lower edge). Inside Unit the Coin
  sits right after the Plate, as in Figma (it was the plate group's last layer).
- Labels that grow at runtime keep their aligned edge and get the room they really have:
  - Timer.Clock: centred on the glyphs' centre (x 960 on screen = the panel's middle), 200 px wide.
  - TagCounter.Kills / Streak: centred on their shared glyph centre (x 1779), 96 / 140 px wide.
  - Top10 Kills: room for three digits (left edge kept); Rank: room for "10th" / "13th" (left edge kept).
  - CoinFeed Reason lines: to the plate's bar end (big line) or 210 px (bonus / history lines); Amounts: 4 digits.
  - Currency.Amount: to the panel's right end (165 px).
  - PointsL / PointsR Score: room for "100" (centred, as drawn).
  - Announcement.Line: centred on its glyph centre (x 984.5 on screen, 18 px right of the plate's middle), 560 px wide
    (the bar's width), so the lead's longer lines stay centred on the bar.
"""
import sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, get, sub, align, widen

lines = load("plan_raw.lua")
by_i = {head(l)[0]: idx for idx, l in enumerate(lines)}


def L(i):
    return lines[by_i[i]]


def put(i, line):
    lines[by_i[i]] = line


def fold(frame_i, art_i):
    """Frame + Art -> one ImageLabel at the Art's box (in the frame's parent)."""
    f, a = L(frame_i), L(art_i)
    fx, fy, fw, fh = get(f, "cx"), get(f, "cy"), get(f, "w"), get(f, "h")
    ax_, ay, aw, ah = get(a, "cx"), get(a, "cy"), get(a, "w"), get(a, "h")
    img = a.split('img="')[1].split('"')[0]
    i, p, k, n = head(f)
    new = '{i=%d,p=%d,k="L",n="%s",img="%s",cx=%g,cy=%g,w=%g,h=%g}' % (
        i, p, n, img, round(fx - fw / 2 + ax_, 2), round(fy - fh / 2 + ay, 2), aw, ah)
    put(frame_i, new)
    lines.pop(by_i[art_i])
    by_i.clear()
    by_i.update({head(l)[0]: idx for idx, l in enumerate(lines)})


def recentre(i, abs_cx, section_left, w):
    """Centre a label on an on-screen x (design px) inside a top-level section whose left edge is section_left."""
    line = align(L(i), "C")
    line = sub(line, "cx", "%g" % round(abs_cx - section_left, 2))
    put(i, sub(line, "w", "%g" % w))


fold(85, 86)   # Top10.Trophy
fold(18, 19)   # TagCounter.Icon

# CoinFeed: Unit block (108-123) back in front of the bonus lines, Coin right after the Plate
order = [l for l in lines]
unit = [l for l in order if 108 <= head(l)[0] <= 123]
rest = [l for l in order if not (108 <= head(l)[0] <= 123)]
plate = [l for l in unit if head(l)[0] in (108,) or 109 <= head(l)[0] <= 120]
coin = [l for l in unit if head(l)[0] == 123]
texts = [l for l in unit if head(l)[0] in (121, 122)]
unit = plate + coin + texts
at = next(idx for idx, l in enumerate(rest) if head(l)[0] == 88)   # Bonus1
lines[:] = rest[:at] + unit + rest[at:]
by_i.clear()
by_i.update({head(l)[0]: idx for idx, l in enumerate(lines)})

# section left edges (design px) from the plan's p=0 lines
def left_of(i):
    l = L(i)
    return get(l, "cx") - get(l, "w") / 2

TIMER, TAG, CUR, ANN = left_of(10), left_of(15), left_of(149), left_of(175)
recentre(12, 960.0, TIMER, 200)          # Clock "01:51"
recentre(20, 1779.0, TAG, 96)            # Kills "19"
recentre(21, 1779.0, TAG, 140)           # Streak "2 Streak"
recentre(188, 984.5, ANN, 560)           # Announcement.Line

# Top10 kills (3 digits) and ranks ("10th"), left edges kept
for i, w in ((38, 64), (47, 60), (56, 56), (65, 60), (74, 60), (83, 60)):
    put(i, widen(L(i), w, "L"))
for i in (39, 48, 57, 66, 75, 84):
    put(i, widen(L(i), 62, "L"))

# CoinFeed: big line reason to the bar's end (plate x 334 -> Unit local), amounts 4 digits
put(122, widen(L(122), 172, "L"))
put(121, widen(L(121), 78, "L"))
for amount, reason in ((89, 90), (93, 94), (97, 98), (101, 102), (105, 106)):
    put(reason, widen(L(reason), 210, "L"))
    put(amount, widen(L(amount), max(get(L(amount), "w"), 56), "L"))

put(154, widen(L(154), 165, "L"))        # Currency.Amount "100,460"
for i in (159, 169):                     # Points Score "75" (centred, rotated)
    put(i, widen(L(i), 92, "C"))

save("plan_fixed.lua", lines)
print("plan_fixed.lua:", len(lines), "elements")
