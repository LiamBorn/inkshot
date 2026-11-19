#!/usr/bin/env python3
"""Inline tools/lib.lua into a script at its --@@LIB@@ line; print the result (paste it into execute_luau)."""
import pathlib
import sys

here = pathlib.Path(__file__).resolve().parent
lib = (here / "lib.lua").read_text()
src = (here / sys.argv[1]).read_text()
out = []
for line in src.splitlines(keepends=True):
    if line.startswith("--@@LIB@@"):
        out.append("local L = (function()\n" + lib + "\nend)()\n")
    else:
        out.append(line)
text = "".join(out)
dest = here.parent / "build" / sys.argv[1]
dest.parent.mkdir(exist_ok=True)
dest.write_text(text)
print(dest, len(text.encode()))
