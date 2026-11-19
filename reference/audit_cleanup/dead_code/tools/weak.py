#!/usr/bin/env python3
"""Game modules that are live only through weak edges (name / prefix / scan / escape), with the evidence."""
import sys, collections
sys.argv = ["report.py", sys.argv[1]]
src = open(__file__.replace("weak.py", "report.py")).read()
ns = {"__name__": "weak"}
exec(compile(src[:src.index("# --- owners")], "report_head", "exec"), ns)
edges, kinds, roots, SCRIPTS, place = ns["edges"], ns["kinds"], ns["roots"], ns["SCRIPTS"], ns["place"]
STRONG = {"req", "ref"}
def reach(strong_only):
    seen, stack = set(), list(roots)
    while stack:
        i = stack.pop()
        if i in seen: continue
        seen.add(i)
        for d in edges[i]:
            if strong_only and not (kinds[(i, d)] & STRONG): continue
            if place(d) in ("spec", "devtools"): continue
            stack.append(d)
    return seen
all_live, strong = reach(False), reach(True)
mods = {r["path"]: r for r in SCRIPTS if r["cls"] == "ModuleScript" and place(r["path"]) == "game"}
weak = sorted(p for p in all_live - strong if p in mods)
print("game modules live only through weak edges: %d" % len(weak))
for p in weak:
    ev = []
    for s in sorted(all_live):
        k = kinds.get((s, p))
        if k:
            ev.append("%s[%s]" % (s.split(".")[-1], ",".join(sorted(k))))
    print("%6d %s\n        %s" % (mods[p]["bytes"], p.replace("StarterPlayer.StarterPlayerScripts.Client.", "C."), "; ".join(ev[:4])))
