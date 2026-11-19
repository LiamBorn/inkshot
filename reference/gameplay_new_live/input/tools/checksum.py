#!/usr/bin/env python3
"""(h*31+byte) mod 2^32 over a file's bytes: the same checksum the Studio side computes on a Source string."""
import sys

def checksum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h

for path in sys.argv[1:]:
    with open(path, "rb") as f:
        data = f.read()
    print(f"{checksum(data)}\t{len(data)}\t{path}")
