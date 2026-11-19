"""Builds code/new/rollback_manifest.json for rollback.lua: every script this build changed goes back to its pulled
original (code/before), guarded by the LIVE checksum (= code/new). Re-run after any later push of these files.
usage: python3 tools/rollback_manifest.py"""
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from checksum import checksum
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
entries = []
for manifest in ("build/push_client_manifest.json", "build/push_specs1.json", "build/push_specs2.json"):
    for e in json.load(open(os.path.join(root, manifest))):
        base = os.path.basename(e.get("file") or e["url"])
        before = os.path.join(root, "code", "before", base)
        if not os.path.isfile(before):
            continue  # created by this build (WeaponsModel, WeaponsScreen): left in place, unused after the rollback
        live = open(os.path.join(root, "code", "new", base), "rb").read()
        entries.append({"parent": e["parent"], "name": e["name"], "class": e.get("class", "ModuleScript"),
                        "url": "http://127.0.0.1:8871/before/" + base, "expect": checksum(live),
                        "sum": checksum(open(before, "rb").read())})
json.dump(entries, open(os.path.join(root, "code", "new", "rollback_manifest.json"), "w"), indent=1)
for e in entries:
    print(e["name"], e["expect"], "->", e["sum"])
