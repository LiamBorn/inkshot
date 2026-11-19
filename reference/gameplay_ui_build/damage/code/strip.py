import sys, re
src = open(sys.argv[1], encoding="utf-8").read()
lines = src.split("\n")
out = []
pat = re.compile(r"^\s*(\d+)→(.*)$", re.S)
expect = 1
for ln in lines:
    m = pat.match(ln)
    if not m:
        if ln.strip() == "":
            continue
        raise SystemExit("unmatched line %r" % ln[:80])
    n = int(m.group(1))
    if n != expect:
        raise SystemExit("line numbering broke at %d (got %d)" % (expect, n))
    out.append(m.group(2))
    expect += 1
text = "\n".join(out)
open(sys.argv[2], "w", encoding="utf-8", newline="").write(text)
b = text.encode("utf-8")
h = 0
for x in b:
    h = (h * 31 + x) % 4294967296
print(len(b), h)
