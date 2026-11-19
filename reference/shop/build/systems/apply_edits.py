"""Apply exact-string edits (the same ones pushed to Studio with multi_edit) to a local copy.

  python3 apply_edits.py <source.lua> <edits.json> <out.lua>
edits.json: [ {"old": "...", "new": "..."}, ... ] applied in order; each old string must occur exactly once
in the text at that point (multi_edit's rule). Prints bytes + checksum of the result.
"""
import json, sys

def checksum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h

src, edits_path, out = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(src, encoding='utf-8', newline='').read()
edits = json.load(open(edits_path, encoding='utf-8'))
for i, e in enumerate(edits):
    old, new = e['old'], e['new']
    n = text.count(old)
    if n != 1:
        sys.exit(f"edit {i}: old string found {n} times: {old[:80]!r}")
    text = text.replace(old, new, 1)
open(out, 'w', encoding='utf-8', newline='').write(text)
b = text.encode('utf-8')
print(len(b), checksum(b), out)
