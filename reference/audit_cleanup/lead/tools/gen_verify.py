#!/usr/bin/env python3
"""Build lead/tools/verify_generated.lua: one Edit call that compares every session's after/ copy with the live place.
For each after/<path>.lua: live == after -> LIVE; live == before -> NOT PUSHED; else -> OTHER (changed since)."""
import os, glob, sys
root = "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup"
def cs(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h
rows = []
for sess in ["audit-server", "audit-gameplay", "audit-hud-ui", "audit-lobby-ui", "lead"]:
    for f in sorted(glob.glob(os.path.join(root, sess, "after", "*.lua"))):
        name = os.path.basename(f)[:-4]
        after = cs(open(f, "rb").read())
        before = None
        for cand in [os.path.join(root, sess, "before", name + ".lua"), os.path.join(root, sess, "pull", name + ".lua"), os.path.join(root, sess, "tests", name + ".lua")]:
            if os.path.exists(cand):
                before = cs(open(cand, "rb").read())
                break
        rows.append((sess, name, after, before))
lines = ["local ROWS = {"]
for s, n, a, b in rows:
    lines.append('\t{ "%s", "%s", %d, %s },' % (s, n, a, "nil" if b is None else str(b)))
lines.append("}")
open(os.path.join(root, "lead", "tools", "verify_rows.lua"), "w").write("\n".join(lines) + "\n")
print(len(rows), "rows;", {s: sum(1 for r in rows if r[0] == s) for s in set(r[0] for r in rows)})
