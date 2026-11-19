"""(h*31 + byte) mod 2^32, the place's script checksum."""
import sys
def checksum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h
if __name__ == "__main__":
    for p in sys.argv[1:]:
        print(checksum(open(p, "rb").read()), p)
