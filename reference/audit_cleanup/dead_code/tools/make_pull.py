#!/usr/bin/env python3
"""Fill pull_sources.lua's WANT with the checksums in <dump>/missing.txt -> <dump>/pull_now.lua"""
import os, sys
dump = sys.argv[1]
here = os.path.dirname(os.path.abspath(__file__))
sums = [l.strip() for l in open(os.path.join(dump, "missing.txt")) if l.strip()]
src = open(os.path.join(here, "pull_sources.lua")).read()
assert src.count("local WANT = {} -- __WANT__") == 1
src = src.replace("local WANT = {} -- __WANT__", "local WANT = { " + ", ".join(sums) + " }")
open(os.path.join(dump, "pull_now.lua"), "w").write(src)
print("pull_now.lua: %d checksums, %d bytes of code" % (len(sums), len(src)))
