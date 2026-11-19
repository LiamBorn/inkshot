"""Shrink a planner_run.js for pasting into use_figma: drop full-line // comments, blank lines and indentation
(safe: no template literals span lines in planner.js). usage: python3 compact_js.py in.js out.js"""
import sys
src = open(sys.argv[1], encoding="utf-8").read().split("\n")
out = [l.strip() for l in src if l.strip() and not l.strip().startswith("//")]
open(sys.argv[2], "w", encoding="utf-8").write("\n".join(out))
print(sys.argv[2], sum(len(l) + 1 for l in out), "chars,", len(out), "lines")
