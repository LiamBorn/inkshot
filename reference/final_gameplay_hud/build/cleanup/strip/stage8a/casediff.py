# Case-level diff of two spec reports (TestRunner Verbose): which cases are only in one, and which changed status.
# Usage (from build/cleanup): python3 -I strip/stage8a/casediff.py <a.txt> <b.txt>
import sys


def cases(path):
    out = {}
    lines = open(path, encoding="utf-8").read().split("\n")
    head = lines[0]
    for line in lines[1:]:
        if not line.strip():
            continue
        status, _, name = line.partition(" ")
        out[name.strip()] = status
    return head, out


ha, a = cases(sys.argv[1])
hb, b = cases(sys.argv[2])
print("A:", ha)
print("B:", hb)
for name in sorted(set(a) | set(b)):
    sa, sb = a.get(name), b.get(name)
    if sa == sb:
        continue
    if sa is None:
        print("only B [%s] %s" % (sb, name))
    elif sb is None:
        print("only A [%s] %s" % (sa, name))
    else:
        print("A %s -> B %s  %s" % (sa, sb, name))
bad = [n for n, s in b.items() if s not in ("ok", "skip")]
for n in bad:
    print("B not ok [%s] %s" % (b[n], n))
