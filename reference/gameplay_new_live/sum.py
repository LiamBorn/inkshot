import sys
for p in sys.argv[1:]:
    d=open(p,'rb').read(); h=0
    for b in d: h=(h*31+b)%2**32
    print(p, len(d), h)
