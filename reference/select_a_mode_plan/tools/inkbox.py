# Ink boxes of the white text (title, labels) in the Figma export vs a preview still: python3 tools/inkbox.py a.png b.png
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image; import numpy as np
def boxes(p):
    A = np.asarray(Image.open(p).convert('RGB').resize((1920, 1080))).astype(int); MN = A.min(2)
    out = {}
    for name, (x0, y0, x1, y1) in {'title': (700, 120, 1220, 200), 'l1': (380, 440, 720, 600), 'l2': (800, 440, 1140, 600), 'l3': (1220, 440, 1560, 600), 'x': (1500, 175, 1560, 245)}.items():
        m = MN[y0:y1, x0:x1] > 238; ys, xs = np.nonzero(m)
        out[name] = (x0 + xs.min(), y0 + ys.min(), x0 + xs.max() + 1, y0 + ys.max() + 1) if len(xs) else None
    return out
a, b = boxes(sys.argv[1]), boxes(sys.argv[2])
for k in a: print(k, 'figma', a[k], 'preview', b[k], 'd', tuple(int(q - p) for p, q in zip(a[k], b[k])) if a[k] and b[k] else '')
