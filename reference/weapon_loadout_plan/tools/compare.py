# Side-by-side + difference of a preview still against the Figma export (source/figma_frame.png), by region.
#   python3 -I tools/compare.py page/stills/figma_check.png out.png
import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
a = Image.open(sys.argv[1]).convert('RGB').resize((1920, 1080)); b = Image.open('source/figma_frame.png').convert('RGB')
A, B = np.asarray(a).astype(float), np.asarray(b).astype(float)
for nm, (x0, y0, x1, y1) in {'tabs+thumbs': (40, 140, 470, 330), 'list': (40, 330, 470, 950), 'info': (1470, 200, 1890, 950), 'title': (650, 80, 1270, 180), 'bar': (760, 940, 1170, 1075), 'all': (0, 0, 1920, 1080)}.items():
    print(nm.ljust(12), 'mean abs diff %.1f' % np.abs(A[y0:y1, x0:x1] - B[y0:y1, x0:x1]).mean())
o = Image.new('RGB', (1920, 1080 * 2 + 8), (255, 0, 255)); o.paste(a, (0, 0)); o.paste(b, (0, 1088)); o.resize((960, 1084)).save(sys.argv[2])
