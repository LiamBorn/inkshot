# usage: python3 show.py <path-suffix> <first line> <last line>: prints base/ lines with <T> for tabs (for exact hunks)
import glob, sys
hits = [f for f in glob.glob('base/*.lua') if f[5:-4].endswith(sys.argv[1])]
assert len(hits) == 1, hits
lines = open(hits[0], encoding='utf-8').read().split('\n')
a, b = int(sys.argv[2]), int(sys.argv[3])
for i in range(a, b + 1):
    print('%5d|%s' % (i, lines[i - 1].replace('\t', '<T>')))
