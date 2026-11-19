import sys
def cs(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h
for p in sys.argv[1:]:
    b = open(p, 'rb').read()
    print(p, len(b), cs(b))
