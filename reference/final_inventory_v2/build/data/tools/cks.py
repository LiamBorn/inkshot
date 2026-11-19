#!/usr/bin/env python3
"""Checksum = (h * 31 + byte) mod 2^32 over the source bytes; prints bytes + checksum per file."""
import sys
def cks(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) & 0xFFFFFFFF
    return h
for p in sys.argv[1:]:
    d = open(p, 'rb').read()
    print(f"{len(d):>8} {cks(d):>10}  {p}")
