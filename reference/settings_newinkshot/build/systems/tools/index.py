#!/usr/bin/env python3
"""Index local .lua copies whose file name contains one of the keywords: bytes, checksum, mtime, path."""
import os, sys, time
KEYS = sys.argv[2].split(",")
root = sys.argv[1]
out = sys.argv[3]

def cks(d):
    h = 0
    for b in d:
        h = (h * 31 + b) & 0xFFFFFFFF
    return h

rows = []
for dp, dn, fn in os.walk(root):
    for n in fn:
        if not n.endswith(".lua"):
            continue
        if not any(k in n for k in KEYS):
            continue
        p = os.path.join(dp, n)
        try:
            st = os.stat(p)
            d = open(p, "rb").read()
        except Exception:
            continue
        rows.append((len(d), cks(d), st.st_mtime, p))
rows.sort(key=lambda r: -r[2])
with open(out, "w") as f:
    for r in rows:
        f.write(f"{r[0]}\t{r[1]}\t{time.strftime('%m-%d %H:%M', time.localtime(r[2]))}\t{r[3]}\n")
print(len(rows))
