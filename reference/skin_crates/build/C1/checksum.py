import sys
def cs(path):
    h = 0
    for b in open(path, 'rb').read():
        h = (h * 31 + b) % 4294967296
    return h
for p in sys.argv[1:]:
    print(p, cs(p))
