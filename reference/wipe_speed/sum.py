import sys
for p in sys.argv[1:]:
    h = 0
    for b in open(p, 'rb').read():
        h = (h * 31 + b) % 4294967296
    print(p, len(open(p,'rb').read()), h)
