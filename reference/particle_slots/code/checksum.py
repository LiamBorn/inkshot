# (h*31 + byte) mod 2^32 over the file's bytes: the Studio-side checksum used for every push.
import sys
for p in sys.argv[1:]:
    h = 0
    for b in open(p, "rb").read():
        h = (h * 31 + b) % 4294967296
    print(h, len(open(p, "rb").read()), p)
