#!/usr/bin/env python3
"""Applies an edits JSON ([{old_string, new_string}], the same array sent to Studio's multi_edit) to a local copy.

usage: apply_edits.py <before.lua> <edits.json> <after.lua>
Every old_string must match exactly once in the text as it stands when its edit runs (edits apply in order).
Prints the before / after checksums (h = (h * 31 + byte) % 2^32 over the UTF-8 bytes) and sizes.
"""
import json
import sys


def checksum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


def main() -> int:
    before_path, edits_path, after_path = sys.argv[1:4]
    text = open(before_path, "rb").read().decode("utf-8")
    edits = json.load(open(edits_path, "r", encoding="utf-8"))
    print(f"before {checksum(text.encode('utf-8'))} {len(text.encode('utf-8'))} bytes  {before_path}")
    for index, edit in enumerate(edits, 1):
        old, new = edit["old_string"], edit["new_string"]
        count = text.count(old)
        if count != 1:
            print(f"edit {index}: old_string matches {count} times (need 1): {old[:90]!r}")
            return 1
        if old == new:
            print(f"edit {index}: old_string == new_string")
            return 1
        text = text.replace(old, new)
    data = text.encode("utf-8")
    open(after_path, "wb").write(data)
    print(f"after  {checksum(data)} {len(data)} bytes  {after_path}  ({len(edits)} edits)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
