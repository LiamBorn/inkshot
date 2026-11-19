# (h*31 + byte) mod 2^32 over every byte, as the Studio side computes it.
import sys
for p in sys.argv[1:]:
    h = 0
    data = open(p, "rb").read()
    for b in data:
        h = (h * 31 + b) % 4294967296
    print(h, len(data), p)
