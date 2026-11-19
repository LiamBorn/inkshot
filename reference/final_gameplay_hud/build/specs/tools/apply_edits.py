"""Apply exact-string edits (the multi_edit payloads) to a before/ copy and write the after/ copy.

  python3 apply_edits.py <edits.json> <before file> <after file>

edits.json: [{"old_string": ..., "new_string": ...}, ...] applied in order; each old_string must occur exactly once
in the text at that point (multi_edit's rule), else it stops with the edit's index. Prints bytes + checksum
((h * 31 + byte) % 2^32) of both files.
"""
import json
import sys


def checksum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


edits_path, before_path, after_path = sys.argv[1:4]
edits = json.load(open(edits_path, encoding="utf-8"))
text = open(before_path, encoding="utf-8", newline="").read()
for index, edit in enumerate(edits):
    old, new = edit["old_string"], edit["new_string"]
    count = text.count(old)
    if count != 1:
        sys.exit(f"edit {index}: old_string found {count} times")
    text = text.replace(old, new, 1)
open(after_path, "w", encoding="utf-8", newline="").write(text)
for path in (before_path, after_path):
    data = open(path, "rb").read()
    print(len(data), checksum(data), path)
