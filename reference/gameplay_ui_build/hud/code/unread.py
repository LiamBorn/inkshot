"""Rebuild an exact script source from a script_read tool-results file ("   N→line" per line).
usage: python3 unread.py <tool-results.txt> <out.lua> [expected_bytes expected_checksum]
checksum = (h*31+byte) mod 2^32 over the bytes (as the build contract)."""
import re, sys

def checksum(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h

src, out = sys.argv[1], sys.argv[2]
raw = open(src, "rb").read().decode("utf-8")
lines = raw.split("\n")
pat = re.compile(r"^\s*(\d+)→(.*)$", re.S)
res = []
expect = 1
for ln in lines:
    m = pat.match(ln)
    if not m:
        if ln.strip() == "":
            continue
        raise SystemExit(f"unparsed line: {ln[:80]!r}")
    n = int(m.group(1))
    if n != expect:
        raise SystemExit(f"line number jump {expect} -> {n}")
    res.append(m.group(2))
    expect += 1
text = "\n".join(res)
data = text.encode("utf-8")
# script_read shows a final empty numbered line when the source ends with a newline
cands = [data, data + b"\n"]
if data.endswith(b"\n"):
    cands.append(data[:-1])
if len(sys.argv) >= 5:
    eb, ec = int(sys.argv[3]), int(sys.argv[4])
    for c in cands:
        if len(c) == eb and checksum(c) == ec:
            open(out, "wb").write(c)
            print("OK", len(c), checksum(c), out)
            raise SystemExit(0)
    for c in cands:
        print("candidate", len(c), checksum(c))
    raise SystemExit("NO MATCH")
else:
    open(out, "wb").write(data)
    print(len(data), checksum(data))
