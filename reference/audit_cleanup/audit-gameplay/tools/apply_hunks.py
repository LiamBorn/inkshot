#!/usr/bin/env python3
"""Local twin of tools/agedit.lua: applies the [==[old]==], [==[new]==] pairs of a hunk file to a before-file.

usage: apply_hunks.py <before.lua> <hunks.lua> <after.lua> [--raw]
Leading 4-space groups on every hunk line become tabs (as agedit.lua does unless opts.Raw); each old must match once.
Prints the before / after checksums ((h*31+byte) mod 2^32) and a unified diff for review.
"""
import difflib, re, sys

def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h

def tabs(block: str) -> str:
    out = []
    for line in block.split("\n"):
        stripped = line.lstrip(" ")
        spaces = len(line) - len(stripped)
        out.append("\t" * (spaces // 4) + " " * (spaces % 4) + stripped)
    return "\n".join(out)

before_path, hunk_path, after_path = sys.argv[1:4]
raw = "--raw" in sys.argv
src = open(before_path, "rb").read().decode("utf-8")
text = open(hunk_path, "rb").read().decode("utf-8")
strings = re.findall(r"\[==\[(.*?)\]==\]", text, re.S)
strings = [s[1:] if s.startswith("\n") else s for s in strings]  # Lua drops a newline right after [==[
assert len(strings) % 2 == 0, "odd number of long strings"
out = src
for i in range(0, len(strings), 2):
    old, new = strings[i], strings[i + 1]
    if raw:
        old, new = old.replace("<T>", "\t"), new.replace("<T>", "\t")
    else:
        old, new = tabs(old), tabs(new)
    n = out.count(old)
    if n != 1:
        sys.exit(f"hunk {i // 2 + 1}: old matches {n} times")
    out = out.replace(old, new, 1)
open(after_path, "wb").write(out.encode("utf-8"))
b, a = src.encode("utf-8"), out.encode("utf-8")
print(f"before {len(b)} {checksum(b)}  after {len(a)} {checksum(a)}  hunks {len(strings) // 2}")
for line in difflib.unified_diff(src.split("\n"), out.split("\n"), "before", "after", lineterm="", n=1):
    print(line)
