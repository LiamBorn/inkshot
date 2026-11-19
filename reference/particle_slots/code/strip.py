# Turns a script_read dump ("   N→line") back into the exact source and prints its checksum.
import sys, re
src = open(sys.argv[1], encoding="utf-8").read()
lines = src.split("\n")
out = []
for ln in lines:
    m = re.match(r"^\s*(\d+)→(.*)$", ln)
    out.append(m.group(2) if m else ln)
data = "\n".join(out).encode("utf-8")
for cand in (data, data + b"\n"):
    h = 0
    for b in cand:
        h = (h * 31 + b) % 4294967296
    print(h, len(cand))
open(sys.argv[2], "wb").write(data)
