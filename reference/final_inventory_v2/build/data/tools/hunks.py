#!/usr/bin/env python3
"""Exact-string hunks (multi_edit edits) that turn BEFORE into AFTER.

usage: hunks.py BEFORE AFTER [OUT.json]

Each changed line region becomes one { old_string, new_string } edit; context lines are added around it until the
old_string occurs exactly once in BEFORE (and every edit still applies in order). Prints a summary, writes the JSON
list (default: stdout) and checks that applying the edits to BEFORE gives AFTER byte for byte.
"""
import difflib
import json
import sys


def make_hunks(before: str, after: str):
    a = before.splitlines(keepends=True)
    b = after.splitlines(keepends=True)
    sm = difflib.SequenceMatcher(a=a, b=b, autojunk=False)
    regions = [op for op in sm.get_opcodes() if op[0] != "equal"]
    edits = []
    for tag, i1, i2, j1, j2 in regions:
        # grow context until the old text is unique in BEFORE
        lo, hi = i1, i2
        blo, bhi = j1, j2
        while True:
            old = "".join(a[lo:hi])
            if old and before.count(old) == 1 and len(old.strip()) >= 80:
                break
            # extend by one line on each side where possible (prefer before-context first)
            grew = False
            if lo > 0:
                lo -= 1
                blo -= 1
                grew = True
            if hi < len(a):
                hi += 1
                bhi += 1
                grew = True
            if not grew:
                raise SystemExit("cannot make a unique hunk")
        edits.append({"a": (lo, hi), "b": (blo, bhi)})
    # merge spans that touch or overlap (context growth can make neighbours meet): the union in BEFORE maps to the union
    # in AFTER because everything between two regions is equal context
    merged = []
    for e in edits:
        if merged and e["a"][0] <= merged[-1]["a"][1]:
            last = merged[-1]
            last["a"] = (last["a"][0], max(last["a"][1], e["a"][1]))
            last["b"] = (last["b"][0], max(last["b"][1], e["b"][1]))
        else:
            merged.append(dict(e))
    out = []
    for e in merged:
        old = "".join(a[e["a"][0] : e["a"][1]])
        if before.count(old) != 1:
            raise SystemExit("a merged hunk is not unique: widen manually")
        out.append({"old_string": old, "new_string": "".join(b[e["b"][0] : e["b"][1]])})
    return out


def apply(before: str, edits):
    text = before
    for e in edits:
        n = text.count(e["old_string"])
        if n != 1:
            raise SystemExit(f"old_string matches {n} times while applying")
        text = text.replace(e["old_string"], e["new_string"], 1)
    return text


def main():
    before = open(sys.argv[1], encoding="utf-8").read()
    after = open(sys.argv[2], encoding="utf-8").read()
    edits = make_hunks(before, after)
    assert apply(before, edits) == after, "hunks do not reproduce AFTER"
    out = json.dumps(edits, ensure_ascii=False, indent=1)
    if len(sys.argv) > 3:
        open(sys.argv[3], "w", encoding="utf-8").write(out)
    else:
        print(out)
    sys.stderr.write(f"{len(edits)} hunks, old {sum(len(e['old_string']) for e in edits)} B, new {sum(len(e['new_string']) for e in edits)} B\n")


if __name__ == "__main__":
    main()
