#!/usr/bin/env python3
"""Local twin of editlib.lua's H.splice: applies a hunks file to a pulled source and writes the after copy.

usage: apply_hunks.py <hunks.lua> [<hunks.lua> ...]
A hunks file starts with a line `-- path: <dotted path>` and holds pairs `{ [==[old]==], [==[new]==] },` (any level of
=), "⇥" for each tab. Lua drops one newline right after an opening long bracket; so does this parser.
Reads pull/<path>.lua (or after/<path>.lua when it exists and --chain is given), writes after/<path>.lua and prints
"<path> <bytes> <before> -> <after>". Every old must match exactly once on the running result.
"""
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TAB = "⇥"


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


def long_strings(text: str):
    out = []
    pos = 0
    opener = re.compile(r"\[(=*)\[")
    while True:
        m = opener.search(text, pos)
        if not m:
            break
        eq = m.group(1)
        close = "]" + eq + "]"
        start = m.end()
        end = text.find(close, start)
        if end < 0:
            raise SystemExit("unclosed long string")
        body = text[start:end]
        if body.startswith("\r\n"):
            body = body[2:]
        elif body.startswith("\n"):
            body = body[1:]
        out.append(body)
        pos = end + len(close)
    return out


def main():
    chain = "--chain" in sys.argv
    files = [a for a in sys.argv[1:] if a != "--chain"]
    for path in files:
        text = open(path, encoding="utf-8").read()
        m = re.search(r"--\s*path:\s*(\S+)", text)
        if not m:
            raise SystemExit(f"{path}: no '-- path:' line")
        target = m.group(1)
        body = text[m.end():]
        strings = long_strings(body)
        if len(strings) % 2:
            raise SystemExit(f"{path}: odd number of strings")
        src_path = os.path.join(ROOT, "pull", target + ".lua")
        if not os.path.exists(src_path):
            src_path = os.path.join(ROOT, "tests", target + ".lua")
        after_path = os.path.join(ROOT, "after", target + ".lua")
        if chain and os.path.exists(after_path):
            src_path = after_path
        src = open(src_path, "rb").read().decode("utf-8")
        if TAB in src:
            raise SystemExit(f"{target}: source holds the tab marker")
        before = checksum(src.encode("utf-8"))
        for i in range(0, len(strings), 2):
            old = strings[i].replace(TAB, "\t")
            new = strings[i + 1].replace(TAB, "\t")
            at = src.find(old)
            if at < 0:
                raise SystemExit(f"{target} hunk {i // 2 + 1}: not found")
            if src.find(old, at + len(old)) >= 0:
                raise SystemExit(f"{target} hunk {i // 2 + 1}: matches twice")
            src = src[:at] + new + src[at + len(old):]
        data = src.encode("utf-8")
        os.makedirs(os.path.dirname(after_path), exist_ok=True)
        with open(after_path, "wb") as out:
            out.write(data)
        print(f"{target} {len(data)} {before} -> {checksum(data)} ({len(strings) // 2} hunks)")


main()
