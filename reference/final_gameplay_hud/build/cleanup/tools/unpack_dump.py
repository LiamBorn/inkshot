"""Turns tools/studio_dump.lua's posts (dump/<tag>/tree.json.part* + sources_*.bin) into the rbxl_dump.js layout:
dump/<tag>/tree.json (rows with path / file / bytes) and dump/<tag>/src/<path segments>.lua.

  python3 -I unpack_dump.py <dumpDir>
"""
import glob
import json
import os
import re
import sys

d = sys.argv[1]
parts = sorted(glob.glob(os.path.join(d, "tree.json.part*")), key=lambda p: int(p.rsplit("part", 1)[1]))
rows = json.loads(b"".join(open(p, "rb").read() for p in parts))
by_id = {r["id"]: r for r in rows}


def segs(r):
    out = []
    while r is not None:
        out.append(r["name"])
        r = by_id.get(r.get("parent"))
    return out[::-1]


sources = {}
for p in sorted(glob.glob(os.path.join(d, "sources_*.bin")), key=lambda p: int(re.findall(r"(\d+)", os.path.basename(p))[0])):
    data = open(p, "rb").read()
    i = 0
    while i < len(data):
        nl = data.index(b"\n", i)
        sid, n = data[i:nl].split()
        sid, n = int(sid), int(n)
        sources[sid] = data[nl + 1:nl + 1 + n]
        i = nl + 1 + n + 1
used = set()
for r in rows:
    s = segs(r)
    r["path"] = ".".join(s)
    if r["id"] in sources:
        rel = "/".join(x.replace("/", "_").replace("\\", "_").replace(":", "_") for x in s)
        f, k = rel + ".lua", 2
        while f in used:
            f = "%s#%d.lua" % (rel, k)
            k += 1
        used.add(f)
        full = os.path.join(d, "src", f)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        open(full, "wb").write(sources[r["id"]])
        r["file"] = f
        r["bytes"] = len(sources[r["id"]])
        if r["bytes"] != r.get("src"):
            print("LENGTH MISMATCH", r["path"], r["bytes"], r.get("src"))
json.dump(rows, open(os.path.join(d, "tree.json"), "w"))
print("rows", len(rows), "scripts", len(sources))
