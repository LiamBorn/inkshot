#!/usr/bin/env python3
import sys
for p in sys.argv[1:]:
    b = open(p, 'rb').read()
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    print(len(b), h, p)
