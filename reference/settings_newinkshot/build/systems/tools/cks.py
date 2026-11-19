#!/usr/bin/env python3
"""Checksum helper: (h*31 + byte) mod 2^32 over the raw bytes, as the Studio side computes it.
usage: cks.py FILE...            -> prints bytes checksum path
       cks.py --index ROOT OUT   -> writes "bytes<TAB>checksum<TAB>path" for every .lua under ROOT
"""
import os, sys

def cks(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h

def main():
    if len(sys.argv) >= 2 and sys.argv[1] == "--index":
        root, out = sys.argv[2], sys.argv[3]
        with open(out, "w") as f:
            for dp, dn, fn in os.walk(root):
                for n in fn:
                    if n.endswith(".lua") or n.endswith(".luau"):
                        p = os.path.join(dp, n)
                        try:
                            d = open(p, "rb").read()
                        except Exception:
                            continue
                        f.write(f"{len(d)}\t{cks(d)}\t{p}\n")
        return
    for p in sys.argv[1:]:
        d = open(p, "rb").read()
        print(len(d), cks(d), p)

if __name__ == "__main__":
    main()
