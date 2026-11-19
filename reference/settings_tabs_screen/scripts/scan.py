# usage: scan.py ref h|v pos start end [thr]
import sys
import numpy as np
from PIL import Image
p, o, pos, s, e = sys.argv[1], sys.argv[2], *map(int, sys.argv[3:6])
thr = int(sys.argv[6]) if len(sys.argv) > 6 else 30
a = np.asarray(Image.open(p).convert('RGB')).astype(int)
line = a[pos, s:e] if o == 'h' else a[s:e, pos]
segs = []; st = 0
for i in range(1, len(line)+1):
    if i == len(line) or np.abs(line[i]-line[i-1]).sum() > thr:
        seg = line[st:i]; m = seg.mean(0).astype(int)
        segs.append(f'{s+st}-{s+i-1}:{tuple(m)}')
        st = i
print(' | '.join(segs))
