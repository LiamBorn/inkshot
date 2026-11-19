#!/usr/bin/env python3
"""Parse the AUDDT1 manifest (tools/scan_manifest.lua) from the Studio log into <dump>/tree.json + <dump>/extras.json,
fill <dump>/src/s<sum>_<bytes>.lua from local copies (tools/local_index.json) and from AUDDS1 pulls
(<dump>/pulled/s<sum>_<bytes>.lua, made by unpull.py), and print the checksums still missing (for pull_sources.lua).

usage: python3 -I parse_manifest.py <dump> [logfile]
"""
import glob, json, os, re, shutil, sys

dump = sys.argv[1]
log = sys.argv[2] if len(sys.argv) > 2 else max(
    glob.glob(os.path.expanduser("~/Library/Logs/Roblox/*Studio*_last.log")), key=os.path.getmtime)
here = os.path.dirname(os.path.abspath(__file__))
os.makedirs(os.path.join(dump, "src"), exist_ok=True)

def unesc(s):
    return re.sub(r"\\x([0-9A-F]{2})", lambda m: chr(int(m.group(1), 16)), s)

def checksum(b):
    h = 0
    for c in b:
        h = (h * 31 + c) & 0xFFFFFFFF
    return h

raw = open(log, "rb").read().decode("utf-8", "replace").splitlines()
lines = [l[l.index("[AUDDT1] ") + 9:] for l in raw if "[AUDDT1] " in l]
start = max(i for i, l in enumerate(lines) if l.startswith("T 1 0 "))
lines = lines[start:]
rows, attrs, tags, values, objvals = {}, [], [], [], []
for l in lines:
    k = l[0]
    if k == "T":
        _, i, p, cls, name = l.split(" ", 4)
        rows[int(i)] = {"id": int(i), "parent": int(p) or None, "cls": cls, "name": unesc(name)}
    elif k == "S":
        _, i, n, s, en, rc = l.split(" ", 5)
        rows[int(i)].update({"bytes": int(n), "sum": int(s), "enabled": en, "runContext": rc})
    elif k == "A":
        _, i, a, t, v = (l.split(" ", 4) + [""])[:5]
        attrs.append({"id": int(i), "attr": unesc(a), "type": t, "value": unesc(v)})
    elif k == "G":
        _, i, t = l.split(" ", 2)
        tags.append({"id": int(i), "tag": unesc(t)})
    elif k == "V":
        _, n, rest = l.split(" ", 2)
        v, _, first = rest.partition(" | ")
        values.append({"count": int(n), "value": unesc(v), "first": unesc(first)})
    elif k == "O":
        _, rest = l.split(" ", 1)
        ov, _, tid = rest.rpartition(" | ")
        objvals.append({"objectValue": unesc(ov), "target": int(tid)})

def path(r):
    segs = []
    while r is not None:
        segs.append(r["name"])
        r = rows.get(r["parent"]) if r["parent"] else None
    return ".".join(reversed(segs))

for r in rows.values():
    r["path"] = path(r)
index = json.load(open(os.path.join(here, "local_index.json")))
missing = set()
have = 0
for r in rows.values():
    if "sum" not in r:
        continue
    key = "s%d_%d" % (r["sum"], r["bytes"])
    r["file"] = key + ".lua"
    dst = os.path.join(dump, "src", r["file"])
    if os.path.exists(dst):
        have += 1
        continue
    pulled = os.path.join(dump, "pulled", r["file"])
    srcp = pulled if os.path.exists(pulled) else index.get("%d:%d" % (r["bytes"], r["sum"]))
    b = None
    if srcp:
        try:
            b = open(srcp, "rb").read()
        except OSError:
            b = None
    if b is not None:
        if len(b) == r["bytes"] and checksum(b) == r["sum"]:
            shutil.copyfile(srcp, dst)
            have += 1
            continue
    missing.add(r["sum"])
json.dump(sorted(rows.values(), key=lambda r: r["id"]), open(os.path.join(dump, "tree.json"), "w"), indent=0)
json.dump({"attrs": attrs, "tags": tags, "values": values, "objectValues": objvals},
          open(os.path.join(dump, "extras.json"), "w"), indent=0)
scripts = [r for r in rows.values() if "sum" in r]
print("log %s\nrows %d, scripts %d, bytes %d, have %d, missing %d (%d bytes), attrs %d, tags %d, values %d, objectValues %d" % (
    os.path.basename(log), len(rows), len(scripts), sum(r["bytes"] for r in scripts), have, len(missing),
    sum(r["bytes"] for r in scripts if r["sum"] in missing), len(attrs), len(tags), len(values), len(objvals)))
open(os.path.join(dump, "missing.txt"), "w").write("\n".join(str(s) for s in sorted(missing)) + "\n")
