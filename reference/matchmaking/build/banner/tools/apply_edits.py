"""Apply exact-string edits (like Studio multi_edit) to a local copy: every old string must occur exactly once.
usage: python3 apply_edits.py <src> <dst> <edits.json>   edits.json = [{"old": "...", "new": "..."}, ...]"""
import json, sys
src, dst, edits = sys.argv[1], sys.argv[2], json.load(open(sys.argv[3], encoding="utf-8"))
text = open(src, encoding="utf-8").read()
for i, e in enumerate(edits):
    n = text.count(e["old"])
    if n != 1:
        sys.exit("edit %d: old string found %d times" % (i, n))
    text = text.replace(e["old"], e["new"], 1)
open(dst, "w", encoding="utf-8", newline="").write(text)
data = text.encode("utf-8")
h = 0
for b in data:
    h = (h * 31 + b) % 2**32
print(dst, len(data), h)
