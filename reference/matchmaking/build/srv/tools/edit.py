"""Exact-string edits on a local source: python3 edit.py <in> <out> <edits.json>
edits.json = [{"old": "...", "new": "...", "count": 1}] — every "old" must occur exactly `count` times (default 1)."""
import json, sys
src = open(sys.argv[1], encoding="utf-8").read()
for i, e in enumerate(json.load(open(sys.argv[3], encoding="utf-8"))):
    n = src.count(e["old"])
    want = e.get("count", 1)
    if n != want:
        sys.exit("edit %d: found %d times, expected %d: %r" % (i, n, want, e["old"][:120]))
    src = src.replace(e["old"], e["new"])
open(sys.argv[2], "w", encoding="utf-8").write(src)
data = src.encode()
h = 0
for b in data:
    h = (h * 31 + b) % 4294967296
print(len(data), h, sys.argv[2])
