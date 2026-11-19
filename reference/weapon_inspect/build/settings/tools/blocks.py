#!/usr/bin/env python3
"""A crude Luau block check (no parser on this Mac): strips comments and strings, then counts block openers and `end`.
if-EXPRESSIONS (`x = if a then b else c`) open no block: an `if` right after = ( , { return and or .. is one."""
import re
import sys


def strip(source: str) -> str:
    out = []
    i, n = 0, len(source)
    while i < n:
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
            out.append('""')
            continue
        c = source[i]
        if c in "\"'`":
            j = i + 1
            while j < n and source[j] != c:
                if source[j] == "\\":
                    j += 1
                j += 1
            i = j + 1
            out.append('""')
            continue
        out.append(c)
        i += 1
    return "".join(out)


def check(path: str) -> None:
    text = strip(open(path, encoding="utf-8").read())
    tokens = re.findall(r"[A-Za-z_][A-Za-z_0-9]*|\.\.|[=(,{]|\S", text)
    opens = ends = 0
    prev = ""
    for tok in tokens:
        if tok == "function" or tok == "do":
            opens += 1
        elif tok == "if":
            if prev not in ("=", "(", ",", "{", "return", "and", "or", "..", "then", "else", "elseif"):
                opens += 1
        elif tok == "repeat":
            opens += 1
        elif tok in ("end", "until"):
            ends += 1
        prev = tok
    print(f"{path}: openers {opens}, end {ends}, {'balanced' if opens == ends else 'NOT BALANCED'}")


for p in sys.argv[1:]:
    check(p)
