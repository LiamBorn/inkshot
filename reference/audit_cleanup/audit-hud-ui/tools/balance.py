#!/usr/bin/env python3
"""Offline block-balance check for Luau drafts (no Luau parser here): statement-level openers (function, a line-starting
if, for / while ... do, do, repeat) minus closers (end, until), with comments and strings stripped. A file that
compiles reads 0; a dangling or missing `end` reads -1 / +1. usage: python3 -I tools/balance.py <file.lua> ..."""
import re, sys
def strip(src):
    src = re.sub(r"--\[(=*)\[.*?\]\1\]", "", src, flags=re.S)
    src = re.sub(r"\[(=*)\[.*?\]\1\]", '""', src, flags=re.S)
    src = re.sub(r"--[^\n]*", "", src)
    src = re.sub(r'"(?:[^"\\\n]|\\.)*"', '""', src)
    return re.sub(r"'(?:[^'\\\n]|\\.)*'", "''", src)
def balance(src):
    opens = closes = 0
    for line in strip(src).split("\n"):
        toks = re.findall(r"\b(function|if|for|while|do|repeat|until|end)\b", line)
        loops = 0
        for k, t in enumerate(toks):
            if t == "function" or (t == "if" and k == 0 and re.match(r"^\s*if\b", line)) or t == "repeat":
                opens += 1
            elif t in ("for", "while"):
                opens += 1
                loops += 1
            elif t == "do":
                if loops > 0:
                    loops -= 1
                else:
                    opens += 1
            elif t in ("end", "until"):
                closes += 1
    return opens - closes
for path in sys.argv[1:]:
    b = balance(open(path, encoding="utf-8").read())
    print("%s %+d %s" % ("OK " if b == 0 else "OFF", b, path))
