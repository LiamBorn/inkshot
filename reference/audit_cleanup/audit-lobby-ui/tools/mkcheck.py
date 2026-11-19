#!/usr/bin/env python3
"""push/rollback_check.lua from rollback.lua: a read-only live count of the scripts at their after / before checksums."""
import os, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = open(os.path.join(ROOT, "rollback.lua")).read()
rows = re.findall(r'table\.insert\(R, \{ Path = "([^"]+)", After = (\d+), AfterLen = (\d+), Before = (\d+), BeforeLen = (\d+)', src)
old = open(os.path.join(ROOT, "push", "rollback_check.lua")).read().split("\n")
head = [l for l in old[:2]]
tail_at = old.index("}")
out = head + ["local R = {"] + [f'\t{{ "{p}", {a}, {al}, {b} }},' for p, a, al, b, bl in rows] + old[tail_at:]
open(os.path.join(ROOT, "push", "rollback_check.lua"), "w").write("\n".join(out))
print(len(rows), "rows")
