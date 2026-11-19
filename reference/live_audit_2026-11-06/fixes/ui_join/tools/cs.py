import sys
def cs(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h
if __name__ == "__main__":
    for p in sys.argv[1:]:
        with open(p, "rb") as f:
            b = f.read()
        print(cs(b), len(b), p)
