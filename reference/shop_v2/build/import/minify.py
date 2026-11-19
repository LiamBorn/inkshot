"""Shrink a planner run script for use_figma: drop full-line comments, leading indentation and blank lines.
Keeps every newline between statements (no ASI risk); trailing '// ...' comments are dropped only when the
line has no quote or regex characters before them. usage: python3 minify.py in.js out.js"""
import re, sys
out = []
for line in open(sys.argv[1], encoding="utf-8"):
    s = line.strip()
    if not s or s.startswith("//"):
        continue
    m = re.search(r"\s//\s", s)
    if m and not re.search(r"['\"`/]", s[:m.start()]):
        s = s[:m.start()].rstrip()
    out.append(s)
open(sys.argv[2], "w", encoding="utf-8").write("\n".join(out) + "\n")
print(sys.argv[2], len("\n".join(out)), "chars")
