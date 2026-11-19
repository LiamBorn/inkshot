#!/usr/bin/env python3
"""Index local Lua copies by (bytes, checksum) so the Studio pull only prints scripts we do not already have.
usage: python3 -I index_local.py <out.json> <root> [<root> ...]
checksum = (h * 31 + byte) mod 2^32 over every byte (the audit's checksum)."""
import json, os, sys

def checksum(b):
    h = 0
    for c in b:
        h = (h * 31 + c) & 0xFFFFFFFF
    return h

out, roots = sys.argv[1], sys.argv[2:]
index = {}
n = 0
for root in roots:
    for dp, dn, fn in os.walk(root):
        for f in fn:
            if not f.endswith(".lua"):
                continue
            p = os.path.join(dp, f)
            try:
                if os.path.getmtime(p) < 1794441600:  # 2026-11-12 00:00Z
                    continue
                b = open(p, "rb").read()
            except OSError:
                continue
            key = "%d:%d" % (len(b), checksum(b))
            n += 1
            if key not in index:
                index[key] = p
json.dump(index, open(out, "w"))
print("files %d, distinct %d" % (n, len(index)))
