"""DeathScreenFinal (InkShot, 1025:583) plan fixes: plan_raw.lua -> plan_fixed.lua (run once, before prepare.py).

Texts are sized to their sample words; longer words would shrink under TextScaled, so:
- SpawnBtn.Label ("SPAWN") must fit "SPAWNING..." and LobbyBtn.Label ("LOBBY") "LEAVING...": 236 px each (the room
  on the 275 px face, as on the 2026-10-17 SPAWN), centred on their own centre.
- SpawnBtn.Key ("[SPACE]") and LobbyBtn.Key ("[M]") carry other keys ("[ENTER]", "[Y]", "[L]") and LOBBY's refusal
  line ("IN COMBAT", "Can't now"): 236 px each, centred. Their height (23.1 px = Fredoka 20) is unchanged, so short
  words keep their size.
- SpawnBtn.Seconds ("5") must fit "10": 2x its width (33.7 -> 68 px), centred on its current centre (its right edge
  passes the SpawnBtn box by ~20 px; nothing clips it).
- KillerName (273.6 px) and WeaponLine (285.6 px) stay as planned: they are Figma's fixed 254.3 / 265.7 px boxes in
  FredokaOne units (+6 % + 4 px), so a long name shrinks where the design says it should.
Nothing else changes: SpawnBtn / LobbyBtn are already ImageButtons (names end in "Btn"); no blend layers.
The border (Group 383) is not in this plan: add_border.py appends it after prepare.py (existing uploads)."""
import re
import sys

sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, names, widen  # noqa: E402

lines = load("plan_raw.lua")
who = names(lines)
out, changed = [], []
for line in lines:
    old = line
    i, p, k, n = head(line)
    parent = who.get(p, ("", 0))[0]
    if k == "T" and parent in ("SpawnBtn", "LobbyBtn") and n in ("Label", "Key"):
        line = widen(line, 236, keep="C")
    elif k == "T" and parent == "SpawnBtn" and n == "Seconds":
        line = widen(line, 68, keep="C")
    if line != old:
        changed.append("%s.%s" % (parent, n))
    out.append(line)
save("plan_fixed.lua", out)
print("changed %d lines: %s" % (len(changed), ", ".join(changed)))
for l in out:
    if re.search(r'n="(Label|Key|Seconds)"', l):
        print(l)
