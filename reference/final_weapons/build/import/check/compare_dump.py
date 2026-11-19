"""check/dump_1080.txt (every built GuiObject's box at 1920x1080, from Studio) vs plan_fixed.lua: worst px error,
missing / extra parts, wrong pictures, wrong rotations (the skill's inner.lua check, done locally: Studio can't
fetch plan.lua from localhost today)."""
import json, sys
sys.path.insert(0, ".")
from planlib import Plan
P = Plan("plan_fixed.lua", root=(0, 0))
uploads = json.load(open("uploads.json")); owner = json.load(open("pieces.json"))["owner"]
def path(e):
    names = []
    q = e
    while True:
        names.append(q["n"])
        if q["p"] == 0: break
        q = P.by[q["p"]]
    names.reverse()
    return "Background" if names == ["Background"] else "Board." + ".".join(names)
dump, blank = {}, None
for l in open("check/dump_1080.txt"):
    f = l.strip().split("|")
    if f[0] == "BLANK": blank = int(f[1]); continue
    dump[f[0]] = f
worst, bad, missing, imgbad, rotbad, noimg = 0, [], [], [], [], []
for e in P.els:
    p = path(e)
    if p not in dump:
        missing.append(p); continue
    f = dump[p]
    x, y, w, h = map(float, f[1:5])
    d = max(abs(x - e["X"]), abs(y - e["Y"]), abs(w - e["w"]), abs(h - e["h"]))
    worst = max(worst, d)
    if d > 0.5: bad.append("%s %.2f" % (p, d))
    if "img" in e:
        want = uploads[owner[e["img"]]].replace("rbxassetid://", "")
        if f[6] != want: imgbad.append(p)
    elif f[5] == "ImageLabel":
        noimg.append(p)
    if abs(float(f[7]) - e.get("r", 0)) > 0.01: rotbad.append(p)
extra = sorted(set(dump) - {path(e) for e in P.els} - {"Board"})
print("planned parts %d, boxes checked %d, worst %.2f px, over 0.5 px: %s | not found: %s | wrong picture: %s | ImageLabels without picture: %s | wrong rotation: %s | extra: %s | image-less buttons/labels in Studio: %s (the 4 card ImageButtons)" % (
    len(P.els), len(P.els) - len(missing), worst, bad or "none", missing or "none", imgbad or "none", noimg or "none", rotbad or "none", extra or "none", blank))
