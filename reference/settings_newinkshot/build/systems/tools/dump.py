#!/usr/bin/env python3
"""Print the path of the 11-13 dead-code dump copy of a module: dump.py <path-suffix>"""
import sys, os
root = "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup/dead_code/"
want = sys.argv[1]
for line in open(root + "status_0236Z.tsv"):
    p = line.rstrip("\n").split("\t")
    if len(p) < 4 or p[0] == "path":
        continue
    if p[0] == want or p[0].endswith("." + want):
        f = f"{root}dump/src/s{p[3]}_{p[2]}.lua"
        print(f if os.path.exists(f) else "MISSING " + f, p[0], p[2], p[3])
