"""Builds code/new/push_manifest.json for tools/push.lua.
usage: python3 tools/manifest.py <entries.json>
entries.json: [{"parent": "...", "name": "...", "file": "code/new/X.lua", "class": "ModuleScript", "expect": "new" | "before"}]
"before": the expected current checksum is the one of code/before/<basename of file> (the pulled original)."""
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from checksum import checksum
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
entries = json.load(open(sys.argv[1]))
out = []
for e in entries:
    path = os.path.join(root, e["file"])
    data = open(path, "rb").read()
    expect = e.get("expect", "before")
    if expect == "before":
        before = os.path.join(root, "code", "before", os.path.basename(e["file"]))
        expect = checksum(open(before, "rb").read())
    out.append({"parent": e["parent"], "name": e["name"], "class": e.get("class", "ModuleScript"),
                "url": "http://127.0.0.1:8871/" + os.path.basename(e["file"]), "expect": expect, "sum": checksum(data)})
json.dump(out, open(os.path.join(root, "code", "new", "push_manifest.json"), "w"), indent=1)
print(json.dumps(out, indent=1))
