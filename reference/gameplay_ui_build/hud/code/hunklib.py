"""Exact-string hunks for the FinalV5 piece A pushes (2026-11-18).

Each script's hunks are (old, new) pairs. `old` is copied from the pulled before-file by line range (exact bytes);
`new` is written with 4-space indentation and turned into tabs (leading groups of 4 spaces only). Every `old` must match
exactly once in the text it is applied to (the same order multi_edit applies them). The result is the after-file, its
bytes and (h*31+byte) mod 2^32 checksum, and the multi_edit JSON (edits array) with the same strings.
"""
import json, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.dirname(HERE)


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


class Script:
    def __init__(self, key: str):
        self.key = key
        self.path = os.path.join(BASE, "before", key + ".lua")
        self.text = open(self.path, "rb").read().decode("utf-8")
        self.lines = self.text.split("\n")
        self.hunks = []

    def L(self, a: int, b: int) -> str:
        """Lines a..b (1-based, inclusive) of the before-file, each with its newline."""
        return "\n".join(self.lines[a - 1 : b]) + "\n"

    def add(self, old: str, new: str):
        self.hunks.append((old, new))

    def build(self):
        text = self.text
        for i, (old, new) in enumerate(self.hunks):
            n = text.count(old)
            if n != 1:
                raise SystemExit(f"{self.key} hunk {i + 1}: old matches {n} times:\n{old[:200]!r}")
            text = text.replace(old, new, 1)
        return text


def T(s: str) -> str:
    """4-space indentation -> tabs (leading groups only); drops the first newline of a triple-quoted block."""
    if s.startswith("\n"):
        s = s[1:]
    out = []
    for line in s.split("\n"):
        m = re.match(r"^((?:    )*)(.*)$", line, re.S)
        out.append("\t" * (len(m.group(1)) // 4) + m.group(2))
    return "\n".join(out)


def finish(script: Script):
    show(script)
    after = script.build()
    data = after.encode("utf-8")
    os.makedirs(os.path.join(BASE, "after"), exist_ok=True)
    open(os.path.join(BASE, "after", script.key + ".lua"), "wb").write(data)
    before = script.text.encode("utf-8")
    edits = [{"old_string": o, "new_string": n} for (o, n) in script.hunks]
    os.makedirs(os.path.join(BASE, "code", "edits"), exist_ok=True)
    json.dump(edits, open(os.path.join(BASE, "code", "edits", script.key + ".json"), "w"), ensure_ascii=False)
    print(f"{script.key}: {len(before)} / {checksum(before)} -> {len(data)} / {checksum(data)} ({len(edits)} hunks)")
    return len(data), checksum(data)


def show(script: Script):
    """Each hunk's old text: its first and last line (a check that every range is the one meant)."""
    for i, (old, new) in enumerate(script.hunks):
        lines = old.rstrip("\n").split("\n")
        print(f"  {script.key} #{i + 1}: {len(lines)} lines | {lines[0][:90]!r} .. {lines[-1][:90]!r}")
