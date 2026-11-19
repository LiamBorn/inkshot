"""Compare the Studio layout dump of Drafts.InventoryScreen_FinalImport at 1920 x 1080 (inner_dump.txt: path | abs x, y,
w, h | rotation) with plan.lua: every planned part's box (accumulated from its parents' top-left corners, unrotated as
Roblox's AbsolutePosition is) and the Shadow / Text pair inside text frames. The importer's inner.lua does the same in
Studio; this is it run locally (Studio's HttpService can't reach the plan on localhost today)."""
import math
import re
dump = {}
for line in open("check/inner_dump.txt"):
    p = line.strip().split("|")
    if len(p) == 6:
        dump[p[0]] = tuple(float(v) for v in p[1:])
els, names, lines_by_i = {}, {}, {}
for line in open("plan.lua"):
    m = re.search(r'\{i=(\d+),p=(\d+),k="(\w)",n="(\w+)"', line)
    if not m:
        continue
    e = {"i": int(m.group(1)), "p": int(m.group(2)), "k": m.group(3), "n": m.group(4)}
    lines_by_i[e["i"]] = line
    for k in ("cx", "cy", "w", "h"):
        e[k] = float(re.search(r"[{,]" + k + r"=([-\d.]+)", line).group(1))
    ts = re.search(r",tshadow=\{([-\d.]+),([-\d.]+)", line)
    e["tshadow"] = (float(ts.group(1)), float(ts.group(2))) if ts else None
    els[e["i"]] = e
made = {0: {"path": "Board", "x": 0.0, "y": 0.0, "w": 1920.0, "h": 1080.0, "cx": 960.0, "cy": 540.0, "rot": 0.0, "names": {}}}
worst, bad, missing, checked = 0.0, [], [], 0
for i in sorted(els):
    e = els[i]
    parent = made[e["p"]]
    n = parent["names"].get(e["n"], 0) + 1
    parent["names"][e["n"]] = n
    name = e["n"] if n == 1 else e["n"] + str(n)
    path = parent["path"] + "." + name
    if path not in dump and e["p"] == 0:
        path = name                      # Background was moved to the Screen
    r = float(re.search(r",r=([-\d.]+)", lines_by_i[i]).group(1)) if ",r=" in lines_by_i[i] else 0.0
    # the element's centre: its offset from the parent's centre, turned by the parent's world rotation (Roblox reports
    # AbsolutePosition for the rendered, rotated centre), then the unrotated box around it
    ox, oy = e["cx"] - parent["w"] / 2, e["cy"] - parent["h"] / 2
    a = math.radians(parent["rot"])
    wx = parent["cx"] + ox * math.cos(a) - oy * math.sin(a)
    wy = parent["cy"] + ox * math.sin(a) + oy * math.cos(a)
    x, y = wx - e["w"] / 2, wy - e["h"] / 2
    def check(pth, ex, ey, ew, eh):
        global worst, checked
        if pth not in dump:
            missing.append(pth)
            return
        ax, ay, aw, ah, _ = dump[pth]
        d = max(abs(ax - ex), abs(ay - ey), abs(aw - ew), abs(ah - eh))
        checked += 1
        worst = max(worst, d)
        if d > 0.5:
            bad.append("%s %.2f px" % (pth, d))
    check(path, x, y, e["w"], e["h"])
    if e["k"] == "T" and e["tshadow"]:
        check(path + ".Text", x, y, e["w"], e["h"])
        check(path + ".Shadow", x + e["tshadow"][0], y + e["tshadow"][1], e["w"], e["h"])
    made[i] = {"path": path, "x": x, "y": y, "w": e["w"], "h": e["h"], "cx": wx, "cy": wy, "rot": parent["rot"] + r, "names": {}}
print("plan %d parts, %d boxes checked, worst %.2f px, over 0.5 px: %s | not found: %s" % (
    len(els), checked, worst, "; ".join(bad[:8]) or "none", ", ".join(missing) or "none"))
