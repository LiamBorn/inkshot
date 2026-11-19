#!/usr/bin/env python3
"""Builds after/ and build/push/ from before/ with the edit_*.py modules. usage: build.py [name-filter]"""
import importlib, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import editlib, hunklib

MODULES = [m[:-3] for m in sorted(os.listdir(HERE)) if m.startswith("edit_") and m.endswith(".py")]
scripts = {}
for module_name in MODULES:
    module = importlib.import_module(module_name)
    path = module.NAME
    with open(os.path.join(hunklib.BEFORE, path + ".lua"), "rb") as f:
        before = f.read().decode("utf-8")
    source = editlib.Source(before, path)
    module.edit(source)
    after = source.text()
    scripts[path] = editlib.hunks(before, after, path)
table = hunklib.build(scripts)
with open(os.path.join(HERE, "checksums.tsv"), "w") as f:
    f.write("script\tbefore_bytes\tbefore_sum\tafter_bytes\tafter_sum\thunks\tpush_bytes\n")
    for row in table:
        f.write("\t".join(str(x) for x in row) + "\n")
        print(f"{row[0].split('.')[-1]:28s} {row[1]:6d} / {row[2]:<10d} -> {row[3]:6d} / {row[4]:<10d}  {row[5]} hunks, push {row[6]} B")
