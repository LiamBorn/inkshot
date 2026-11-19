"""The Studio push checksum: (h * 31 + byte) mod 2^32 over the file's bytes."""
import sys
for path in sys.argv[1:]:
    h = 0
    for b in open(path, 'rb').read():
        h = (h * 31 + b) % 4294967296
    print(h, path)
