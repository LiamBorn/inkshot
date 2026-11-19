# audit-hud-ui round 4 Remove Ranked, optional: if audit-server's switch adds a NEW RankedConfig.Reasons value, the old
# menus need a text for it (Tests.Menus.QueueReasons fails on any reason without one). This adds one swap to
# PlaylistModel's PLAN block in w8_rankedland.lua (-> w8_rankedland_reason.lua) and recomputes its After sum from the
# before copy. Usage: python3 gen_reason.py RankedDisabled "Ranked is unavailable"
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

reason, text = sys.argv[1], sys.argv[2]
assert re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", reason), "reason is not a plain identifier: " + reason
assert '"' not in text and "\\" not in text
PM = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.PlaylistModel"
OLD = '\tRankedUnavailable = "Ranked is unavailable",\n'
NEW = OLD + '\t%s = "%s", -- (2026-11-13, the user: "Remove Ranked") RankedConfig.Enabled = false\n' % (reason, text)

# the r4e swaps + this one, on the base copy
import json
plan = json.load(open(os.path.join(HERE, "plan_r4e.json")))
entry = next(e for e in plan["plan"] if e["Path"] == PM)
src = open(os.path.join(HERE, "before", PM + ".lua"), "rb").read()
assert h(src) == entry["Base"], h(src)
t = src.decode("utf8")
assert ("\t" + reason + " =") not in t, "PlaylistModel already has a text for " + reason
for old, new in entry["Swaps"] + [[OLD, NEW]]:
    assert t.count(old) == 1, old[:60]
    t = t.replace(old, new)
after = h(t.encode("utf8"))

land = open(os.path.join(HERE, "w8_rankedland.lua"), encoding="utf8").read()
head = "table.insert(PLAN, { Inst = C.Menus.Model.PlaylistModel, Base = %d, After = %d, Swaps = {\n" % (entry["Base"], entry["After"])
assert land.count(head) == 1
land = land.replace(head, head.replace("After = %d" % entry["After"], "After = %d" % after))
# the PlaylistModel block ends at the first "} })" after its head: add the swap just before it
start = land.index(head.replace("After = %d" % entry["After"], "After = %d" % after))
end = land.index("} })", start)
swap = "\t{ [==[%s]==], [==[%s]==] },\n" % (OLD, NEW)
land = land[:end] + swap + land[end:]
out = os.path.join(HERE, "w8_rankedland_reason.lua")
open(out, "w", encoding="utf8").write(land)
open(os.path.join(HERE, "after", PM + ".reason.lua"), "w", encoding="utf8").write(t)
print("PlaylistModel %d -> %d (with %s); wrote %s" % (entry["Base"], after, reason, out))
