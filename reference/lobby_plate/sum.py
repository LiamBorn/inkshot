# The Studio checksum: (h*31 + byte) mod 2^32 over the file's bytes.
import sys
for p in sys.argv[1:]:
    h = 0
    for b in open(p, 'rb').read():
        h = (h * 31 + b) % 4294967296
    print(h, p)
