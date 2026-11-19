#!/usr/bin/env python3
"""Applies a script's exact-string edits (tools/<Name>_edits.json: [{"old_string": ..., "new_string": ...}, ...], the
very JSON given to Studio's multi_edit) to before/<Name>.lua and writes after/<Name>.lua. Every old_string must match
exactly once when its turn comes, so the after-file equals what Studio holds after the same edits (checked by checksum).

    python3 -I tools/apply_edits.py QuitModel MenuTypes Menus SettingsFinal
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def csum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


def load_edits(name: str):
    with open(os.path.join(HERE, f"{name}_edits.json"), encoding="utf-8") as fh:
        return [(e["old_string"], e["new_string"]) for e in json.load(fh)]


def balance(source: str) -> str:
    """A crude structure check (not a parser): brackets outside strings / comments."""
    depth = {"(": 0, "[": 0, "{": 0}
    close = {")": "(", "]": "[", "}": "{"}
    i, n = 0, len(source)
    while i < n:
        c = source[i]
        if source.startswith("--[[", i):
            j = source.find("]]", i + 4)
            i = n if j < 0 else j + 2
            continue
        if source.startswith("--", i):
            j = source.find("\n", i)
            i = n if j < 0 else j
            continue
        if source.startswith("[[", i):
            j = source.find("]]", i + 2)
            i = n if j < 0 else j + 2
            continue
        if c in "\"'`":
            j = i + 1
            while j < n and source[j] != c:
                if source[j] == "\\":
                    j += 1
                if source[j] == "\n" and c != "`":
                    break
                j += 1
            i = j + 1
            continue
        if c in depth:
            depth[c] += 1
        elif c in close:
            depth[close[c]] -= 1
        i += 1
    return ", ".join(f"{k}{v:+d}" for k, v in depth.items())


def main(names):
    for name in names:
        with open(os.path.join(ROOT, "before", f"{name}.lua"), "rb") as fh:
            before = fh.read()
        text = before.decode("utf-8")
        edits = load_edits(name)
        for index, (old, new) in enumerate(edits, 1):
            count = text.count(old)
            if count != 1:
                raise SystemExit(f"{name}: edit {index} matches {count} times: {old[:80]!r}")
            if old == new:
                raise SystemExit(f"{name}: edit {index} changes nothing")
            text = text.replace(old, new)
        after = text.encode("utf-8")
        with open(os.path.join(ROOT, "after", f"{name}.lua"), "wb") as fh:
            fh.write(after)
        spaced = [line for _, new in edits for line in new.split("\n") if line.startswith(" ")]
        if spaced:
            raise SystemExit(f"{name}: a new line starts with a space (tabs expected): {spaced[0][:60]!r}")
        print(f"{name}: {len(edits)} edits  before {csum(before)} / {len(before)} B  ->  after {csum(after)} / {len(after)} B  brackets {balance(text)}")


def second_pass(pairs):
    """--on-after Name:edits.json ...: a later round of edits on top of after/<Name>.lua (rewritten in place)."""
    for pair in pairs:
        name, edits_file = pair.split(":", 1)
        path = os.path.join(ROOT, "after", f"{name}.lua")
        with open(path, "rb") as fh:
            before = fh.read()
        text = before.decode("utf-8")
        with open(os.path.join(HERE, edits_file), encoding="utf-8") as fh:
            edits = [(e["old_string"], e["new_string"]) for e in json.load(fh)]
        for index, (old, new) in enumerate(edits, 1):
            count = text.count(old)
            if count != 1:
                raise SystemExit(f"{name}: edit {index} matches {count} times: {old[:80]!r}")
            text = text.replace(old, new)
        spaced = [line for _, new in edits for line in new.split("\n") if line.startswith(" ")]
        if spaced:
            raise SystemExit(f"{name}: a new line starts with a space (tabs expected): {spaced[0][:60]!r}")
        after = text.encode("utf-8")
        with open(path, "wb") as fh:
            fh.write(after)
        print(f"{name}: {len(edits)} edits  {csum(before)} / {len(before)} B  ->  {csum(after)} / {len(after)} B  brackets {balance(text)}")


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--on-after":
        second_pass(sys.argv[2:])
    else:
        main(sys.argv[1:])
