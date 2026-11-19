import sys
def cks(b):
    h=0
    for c in b: h=(h*31+c)%4294967296
    return h
for p in sys.argv[1:]:
    print(cks(open(p,'rb').read()), p)
