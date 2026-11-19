# Compare a Figma board render (1920x1080) with its reference frame remapped to the board's anchors:
# top HUD  y_board = (y-137)*0.96            (y_src < 420)
# centre   y_board = 540 + (y-662.5)*0.96    (420 <= y_src < 900)
# bottom   y_board = 1080 - (1188-y)*0.96    (y_src >= 900)
import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image
import numpy as np
ref, render, out = sys.argv[1], sys.argv[2], sys.argv[3]
src = Image.open(ref).convert('RGB')
R = np.zeros((1080, 1920, 3), np.uint8)
gv = np.asarray(src.crop((0, 137, 2000, 1189)).resize((1920, 1010), Image.LANCZOS))
for yb in range(1080):
    # pick the zone by board y
    if yb < (420 - 137) * 0.96: ys = yb
    elif yb < 540 + (900 - 662.5) * 0.96: ys = yb - 35.52
    else: ys = yb - 71
    ys = int(round(ys))
    if 0 <= ys < 1010: R[yb] = gv[ys]
Fg = np.asarray(Image.open(render).convert('RGB').resize((1920, 1080)))
d = np.abs(Fg.astype(int) - R.astype(int)).mean(2)
print('mean diff', round(d.mean(), 2))
for name, (x0, y0, x1, y1) in {'top-left': (0, 0, 480, 300), 'score bar': (600, 0, 1320, 180), 'top-right': (1440, 0, 1920, 300),
                               'centre': (600, 380, 1320, 700), 'bottom-left': (0, 900, 480, 1080), 'bottom-right': (1300, 860, 1920, 1080), 'bottom-mid': (600, 820, 1320, 960)}.items():
    print(f'  {name:12s}', round(d[y0:y1, x0:x1].mean(), 2))
c = Image.new('RGB', (1920, 2160)); c.paste(Image.fromarray(R), (0, 0)); c.paste(Image.fromarray(Fg), (0, 1080)); c.save(out)
