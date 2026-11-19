#!/usr/bin/env python3
"""(h*31+byte) mod 2^32 checksum of each file given (the WIP push recipe's checksum)."""
import sys
for path in sys.argv[1:]:
    h = 0
    with open(path, "rb") as f:
        for b in f.read():
            h = (h * 31 + b) % 4294967296
    print(h, path)
