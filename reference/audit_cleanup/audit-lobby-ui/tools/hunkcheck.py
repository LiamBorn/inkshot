#!/usr/bin/env python3
"""Dry run of a hunk file: applies its HUNKS in memory to a base copy and prints a unified diff. Writes nothing.

usage: hunkcheck.py <hunkfile.py> <base file>
Each old string must occur exactly once in the text it is applied to (hunks apply in order). Leading groups of 4 spaces
in hunk text become tabs (like hunks.py), so write tabs as \\t in the Python strings to be safe."""
import difflib, runpy, sys
sys.path.insert(0, __import__("os").path.dirname(__import__("os").path.abspath(__file__)))
from hunks import tabify, checksum  # noqa: E402
spec = runpy.run_path(sys.argv[1])
base = open(sys.argv[2], "rb").read().decode("utf-8")
text = base
for i, (old, new) in enumerate(spec["HUNKS"], 1):
    old, new = tabify(old), tabify(new)
    n = text.count(old)
    if n != 1:
        sys.exit(f"hunk {i}: found {n}x (must be exactly 1): {old[:160]!r}")
    text = text.replace(old, new, 1)
print(f"PATH {spec['PATH']}\nbase {len(base)} B sum {checksum(base.encode())} -> {len(text.encode())} B sum {checksum(text.encode())}")
sys.stdout.writelines(difflib.unified_diff(base.splitlines(True), text.splitlines(True), "base", "after", n=2))
