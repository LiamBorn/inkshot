#!/usr/bin/env python3
"""Checksum used across the project's records: h = (h*31 + byte) mod 2^32 over the UTF-8 bytes."""
import sys
def cs(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h
for path in sys.argv[1:]:
    with open(path, 'rb') as f:
        data = f.read()
    print(f"{cs(data)}\t{len(data)}\t{path}")
