#!/usr/bin/env python3
"""Add the 6 moved copies' full property / child description (tools/verify_pairs.lua's result, saved as
build/verify_result.json) to before.json, for the lead's condition 2. The copies were moved without any other change
(their CFrame, Size, tags and attributes equal the before values, checked by rollback.lua's gate), so their properties
read now are their properties before the move; only Parent differs.
Usage: merge_full_dump.py CAPTURED_UTC   e.g. "2026-11-13 21:40Z"
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
captured = sys.argv[1]
res = json.loads((ROOT / "build" / "verify_result.json").read_text())
assert res.get("Ok"), res.get("Error")
pairs = {p["Id"]: p for p in res["Pairs"]}
assert sorted(pairs) == ["D1", "D2", "D3", "D4", "D5", "D6"], sorted(pairs)

before = json.loads((ROOT / "before.json").read_text())
ids = []
for part in before["parts"]:
    if part["kind"] == "moveout":
        pid = part["id"]
        ids.append(pid)
        pr = pairs[pid]
        part["fullDescription"] = {
            "see": "movedCopies.common (shared by all 6) + movedCopies.perCopy." + pid,
            "twinCheck": {
                "twinsFound": pr["Twins"],
                "propertiesCompared": pr["PropsCompared"],
                "propertySource": pr["PropSource"],
                "children": pr["Children"],
                "differences": pr.get("Differences"),
            },
        }
assert sorted(ids) == ["D1", "D2", "D3", "D4", "D5", "D6"]
before["movedCopies"] = {
    "captured": captured + " (tools/verify_pairs.lua, read only, from ServerStorage.AuditRollback.TestingMap)",
    "note": "Every readable property (exact %.17g numbers; Instance(self) = the part itself), attributes "
            "(type:value), sorted tags and children (recursively). Only Parent changed in the move; the original "
            "parent and child index are each part's 'path' and 'childIndex' above.",
    "parkFolderArchivable": res.get("ParkArchivable"),
    "common": res["Common"],
    "perCopy": res["PerCopy"],
}
(ROOT / "before.json").write_text(json.dumps(before, indent=1) + "\n")
print("before.json: movedCopies with", len(res["Common"]), "common properties;",
      {k: len(v["Own"]) for k, v in res["PerCopy"].items()}, "own;",
      {k: (pairs[k]["Twins"], len(pairs[k].get("Differences") or [])) for k in sorted(pairs)}, "(twins, differences)")
