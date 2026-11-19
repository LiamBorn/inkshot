"""Studio-style checksum of local files: h = (h*31 + byte) mod 2^32 (same as the push/pull scripts in Studio)."""
import sys
def checksum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h
if __name__ == "__main__":
    for p in sys.argv[1:]:
        d = open(p, "rb").read()
        print(checksum(d), len(d), p)
