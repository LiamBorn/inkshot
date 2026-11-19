#!/usr/bin/env python3
"""(h * 31 + byte) mod 2^32 over a file's bytes: the build contract's checksum."""
import sys

def csum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h

if __name__ == "__main__":
    for path in sys.argv[1:]:
        with open(path, "rb") as fh:
            data = fh.read()
        print(f"{csum(data):>10}  {len(data):>7} B  {path}")
