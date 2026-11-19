import sys, functools
for p in sys.argv[1:]:
    print(functools.reduce(lambda h,b:(h*31+b)%4294967296, open(p,'rb').read(), 0), p)
