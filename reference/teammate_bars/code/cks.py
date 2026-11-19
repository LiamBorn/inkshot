import sys, json, pathlib
def ck(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h
if __name__ == "__main__":
    for f in sys.argv[1:]:
        print(f, ck(pathlib.Path(f).read_bytes()))
