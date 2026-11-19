#!/usr/bin/env python3
"""push/<name>.lua files (from hunks.py) -> one batch: `local out = {} table.insert(out, _G.ALU.push(...)) ... return`."""
import re, sys, os
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
names, outname = sys.argv[1:-1], sys.argv[-1]
parts = ["local out = {}"]
for name in names:
    src = open(os.path.join(root, "push", name + ".lua")).read().split("\n")
    path = [l for l in src if l.startswith("local PATH = ")][0][len("local PATH = "):]
    chk = [l for l in src if l.startswith("if sum(src) ~= ")]
    b = re.search(r"sum\(src\) ~= (\d+) or #src ~= (\d+)", chk[0])
    a = re.search(r"sum\(src\) ~= (\d+) or #src ~= (\d+)", chk[1])
    hunks = [l[len("table.insert(H, "):-1] for l in src if l.startswith("table.insert(H, ")]
    parts.append(f"table.insert(out, _G.ALU.push({path}, {b.group(1)}, {b.group(2)}, {{\n" + ",\n".join("\t" + h for h in hunks) + f"\n}}, {a.group(1)}, {a.group(2)}))")
parts.append('return table.concat(out, "\\n")')
text = "\n".join(parts) + "\n"
open(os.path.join(root, "push", outname + ".lua"), "w").write(text)
print(outname, len(text), "bytes,", len(names), "scripts")
