import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
gv = np.asarray(Image.open('art/game_view.png').convert('RGB')).astype(float)   # board coords
ref = Image.open('ref_1_general.webp').convert('RGB')
R = np.asarray(ref).astype(float)
def bg_at(x, y):  # frame -> board
    X = x*0.96; Y = (y-161)*0.96+35
    return gv[int(round(Y)), int(round(X))]
# inactive tabs in GENERAL: VISUALS 690-890, KEYBINDS 905-1105, CROSSHAIR 1118-1320, AUDIO 1333-1535 ; y 298-340
pts = []
for (a, b) in [(700, 880), (915, 1100), (1125, 1315), (1340, 1530)]:
    for y in range(298, 341, 1):
        for x in range(a, b, 2):
            pts.append((x, y))
obs = np.array([R[y, x] for x, y in pts]); bg = np.array([bg_at(x, y) for x, y in pts])
v = obs.mean(1)
# exclude text (white) pixels
keep = v < 150
o = obs[keep]; g = bg[keep]
res = [np.polyfit(g[:, c], o[:, c], 1) for c in range(3)]
k = np.mean([r[0] for r in res]); a = 1-k
print('fit k', [round(r[0], 3) for r in res], 'b', [round(r[1], 1) for r in res], 'alpha', round(a, 3), 'C', [round(r[1]/a) for r in res])
pred = np.stack([res[c][0]*g[:, c]+res[c][1] for c in range(3)], 1)
d = (o - pred).mean(1)
print('resid quantiles', np.percentile(d, [2, 10, 50, 90, 98]).round(1))
# dots = pixels well below prediction
dots = d < -10
print('dot frac', dots.mean().round(3), 'dot mean ratio', (o[dots].mean(0)/np.maximum(pred[dots].mean(0), 1)).round(3))
