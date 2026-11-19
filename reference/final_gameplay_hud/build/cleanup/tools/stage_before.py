"""Copies live sources from a dump into a strip stage's before/ folder (dotted names), printing bytes + checksums:

  python3 -I stage_before.py <stage> <dump tag> <dotted path> ...

dotted "A.B.C.Name.spec" -> dump/<tag>/src/A/B/C/Name.spec.lua; "A.B.C" -> dump/<tag>/src/A/B/C.lua
"""
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def csum(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h


stage, tag = sys.argv[1], sys.argv[2]
out = os.path.join(ROOT, "strip", stage, "before")
os.makedirs(out, exist_ok=True)
for dotted in sys.argv[3:]:
    segs = dotted.split(".")
    if segs[-1] == "spec":
        rel = os.path.join(*segs[:-2], segs[-2] + ".spec.lua")
    else:
        rel = os.path.join(*segs) + ".lua"
    src = os.path.join(ROOT, "dump", tag, "src", rel)
    data = open(src, "rb").read()
    shutil.copyfile(src, os.path.join(out, dotted + ".lua"))
    print("%-110s %7d %10d" % (dotted, len(data), csum(data)))
