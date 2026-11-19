#!/usr/bin/env python3
"""Print the (h*31+byte) mod 2^32 checksum and byte length of each file."""
import sys
for path in sys.argv[1:]:
    data = open(path, "rb").read()
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    print(f"{h}\t{len(data)}\t{path}")
