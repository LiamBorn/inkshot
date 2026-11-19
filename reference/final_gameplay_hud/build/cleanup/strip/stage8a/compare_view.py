# Compare a live sums list (dump/<name>, from check_all.lua) with dump/view1222/src (what this session expects live).
# Usage (from build/cleanup): python3 -I strip/stage8a/compare_view.py dump/check_reopen.txt
import os
import sys

ROOTS = ("StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController", "ServerStorage.Tests", "ServerStorage.DevTools")


def csum(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h


view = {}
base = os.path.join("dump", "view1222", "src")
for dp, dn, fn in os.walk(base):
    for f in fn:
        if not f.endswith(".lua"):
            continue
        rel = os.path.relpath(os.path.join(dp, f), base)[:-4]
        view[".".join(rel.split(os.sep))] = open(os.path.join(dp, f), "rb").read()

live = {}
for line in open(sys.argv[1], encoding="utf-8"):
    path, n, h = line.rstrip("\n").split("\t")
    live[path] = (int(n), int(h))

same, diffs = 0, []
for path, (n, h) in sorted(live.items()):
    b = view.get(path)
    if b is None:
        diffs.append(("new in live", path, n, h))
    elif len(b) == n and csum(b) == h:
        same += 1
    else:
        diffs.append(("differs", path, "live %d/%d" % (n, h), "view %d/%d" % (len(b), csum(b))))
gone = [p for p in view if p.startswith(ROOTS) and p not in live]
print("live", len(live), "same", same, "differs/new", len(diffs), "gone from live", len(gone))
for d in diffs:
    print(*d)
for p in gone:
    print("gone from live:", p)
