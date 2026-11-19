#!/usr/bin/env python3
"""Checksum h = (h * 31 + byte) mod 2^32 over every byte of each file given; with --b64 IN OUT, decode first."""
import base64
import sys


def cks(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


if __name__ == "__main__":
    args = sys.argv[1:]
    if args and args[0] == "--b64":
        src, dst = args[1], args[2]
        raw = base64.b64decode(open(src, "rb").read().strip())
        open(dst, "wb").write(raw)
        print(dst, len(raw), cks(raw))
    else:
        for path in args:
            data = open(path, "rb").read()
            print(path, len(data), cks(data))
