# Strip script_read's "   N→" prefixes back to the exact source bytes.
#   python3 -I strip_read.py <dump.txt> <out.lua>
import re, sys
src = open(sys.argv[1], encoding="utf-8").read()
lines = src.split("\n")
out = []
for i, line in enumerate(lines):
    m = re.match(r"^\s*(\d+)→(.*)$", line, re.S)
    if not m:
        if line == "" and i == len(lines) - 1:
            continue
        raise SystemExit("bad line %d: %r" % (i + 1, line[:80]))
    if int(m.group(1)) != len(out) + 1:
        raise SystemExit("numbering gap at %d" % (i + 1))
    out.append(m.group(2))
open(sys.argv[2], "w", encoding="utf-8", newline="").write("\n".join(out))
print(len(out), "lines")
