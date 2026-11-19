#!/usr/bin/env python3
"""Apply exact-string edits (a JSON list of {old, new}) to a file; each `old` must match exactly once.
usage: patch.py <before.lua> <edits.json> <after.lua>; prints size + checksum of the result."""
import json, sys

def checksum(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h

src = open(sys.argv[1], encoding="utf-8").read()
edits = json.load(open(sys.argv[2], encoding="utf-8"))
for i, e in enumerate(edits):
    n = src.count(e["old"])
    if n != 1:
        sys.exit(f"edit {i}: old string found {n} times")
    src = src.replace(e["old"], e["new"], 1)
data = src.encode("utf-8")
open(sys.argv[3], "wb").write(data)
print(len(data), checksum(data))
