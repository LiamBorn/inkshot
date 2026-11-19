#!/usr/bin/env python3
"""Exact-string edit hunks (multi_edit's old_string / new_string) that turn BEFORE into AFTER.

Each changed region of a line diff becomes one hunk, widened by whole context lines until its old_string occurs
exactly once in the text it is applied to (hunks apply in order, like multi_edit). The result is checked by
applying it to BEFORE: it must give AFTER byte for byte. Usage: make_hunks.py before after out.json
"""
import difflib
import json
import sys

def main(before_path, after_path, out_path):
    before = open(before_path, encoding="utf-8").read()
    after = open(after_path, encoding="utf-8").read()
    a = before.splitlines(keepends=True)
    b = after.splitlines(keepends=True)
    ops = [op for op in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes() if op[0] != "equal"]
    # merge regions closer than 3 lines
    merged = []
    for op in ops:
        if merged and op[1] - merged[-1][2] <= 3:
            prev = merged[-1]
            merged[-1] = ("replace", prev[1], op[2], prev[3], op[4])
        else:
            merged.append(op)
    hunks = []
    text = before
    offset = 0  # line offset between `text` (partly edited) and `a`
    current = a[:]
    shift = 0
    for tag, i1, i2, j1, j2 in merged:
        ci1, ci2 = i1 + shift, i2 + shift
        lo, hi = ci1, ci2
        new_mid = b[j1:j2]
        while True:
            old = "".join(current[lo:hi])
            joined = "".join(current)
            if old != "" and joined.count(old) == 1:
                break
            if lo > 0:
                lo -= 1
            if hi < len(current):
                hi += 1
            if lo == 0 and hi == len(current):
                old = "".join(current[lo:hi])
                break
        new = "".join(current[lo:ci1]) + "".join(new_mid) + "".join(current[ci2:hi])
        hunks.append({"old_string": old, "new_string": new})
        current = current[:lo] + current[lo:ci1] + new_mid + current[ci2:hi] + current[hi:]
        shift += (j2 - j1) - (i2 - i1)
    # verify
    check = before
    for h in hunks:
        assert check.count(h["old_string"]) == 1, "hunk not unique"
        check = check.replace(h["old_string"], h["new_string"], 1)
    assert check == after, "hunks do not reproduce AFTER"
    json.dump(hunks, open(out_path, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    print(f"{len(hunks)} hunks -> {out_path}")

if __name__ == "__main__":
    main(*sys.argv[1:4])
