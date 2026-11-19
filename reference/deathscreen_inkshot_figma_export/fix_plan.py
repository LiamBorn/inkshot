"""DeathScreen (InkShot, 1025:583) plan fixes: plan_raw.lua -> plan_fixed.lua (run once, before prepare.py).

Texts are sized to their sample words; longer words would shrink under TextScaled, so:
- SplatCard.KillerName ("LIAMBORN") and SplatCard.WeaponLine ("Splatted by Ink Blaster") hold player / weapon names:
  each widened to 300 design px, centred on its current centre (rotation r=-6 kept; AnchorPoint 0.5 rotates about it).
- SpawnButton.Label ("SPAWN") must fit "SPAWNING...": 236 px, centred.
- SpawnButton.Seconds ("5") must fit "10": 2x its width (33.7 -> 68 px), centred on its current centre.
- SplattedBy.Pill.Label stays as planned.
Pictures:
- KillerHealth.Fill: the planner tagged it blend="OVERLAY" because its 1.5 px white 40 % INSIDE stroke paint is an
  OVERLAY blend. That overlay sits over the node's own (opaque) green fill, so Figma's export of the node already
  draws it correctly (lighter rim in sheet.png). Left tagged, prepare.py would bake the whole bar as OVERLAY over the
  black Track and turn it black, so the tag is dropped.
SpawnButton is already an ImageButton (name ends in "Button"); nothing else is tappable."""
import re
import sys

sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, names, get, widen  # noqa: E402

lines = load("plan_raw.lua")
who = names(lines)
out, changed = [], []
for line in lines:
    old = line
    i, p, k, n = head(line)
    parent = who.get(p, ("", 0))[0]
    if k == "T" and parent == "SplatCard" and n in ("KillerName", "WeaponLine"):
        line = widen(line, 300, keep="C")
    elif k == "T" and parent == "SpawnButton" and n == "Label":
        line = widen(line, 236, keep="C")
    elif k == "T" and parent == "SpawnButton" and n == "Seconds":
        line = widen(line, 68, keep="C")
    elif k == "L" and parent == "KillerHealth" and n == "Fill":
        line = re.sub(r',blend="OVERLAY"', "", line, count=1)
    if line != old:
        changed.append("%s.%s" % (parent, n))
    out.append(line)
save("plan_fixed.lua", out)
print("changed %d lines: %s" % (len(changed), ", ".join(changed)))
for l in out:
    if re.search(r'n="(KillerName|WeaponLine|Label|Seconds|Fill)"', l):
        print(l)
