"""Stretch the lime splat along X by inserting flat columns at two cuts, then trace layers (board px)."""
import sys, json, re
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
sys.path.append('/Users/liamsantos/.claude/skills/figma-image-import/scripts')
import numpy as np
from PIL import Image
import tracelib as T
S = sys.argv[1]; DELTA = float(sys.argv[2])            # extra board px
K = 8                                                   # screenshot scale (px per board px)
OX, OY = 817.0, 731.0                                   # board position of the screenshot's top-left
CUT1, CUT2 = 950.0, 978.0                               # flat columns (board x) left / right of the top arm + bottom drip
a = np.array(Image.open(S + '/dl/splat_x8.png').convert('RGBA')).astype(float)
m = a[..., 3] > 128
cs = T.comps(m, 50); body, drops = cs[0], cs[1:]
half = int(round(DELTA * K / 2))
c1, c2 = int(round((CUT1 - OX) * K)), int(round((CUT2 - OX) * K))
def stretch(mm):
    H, W = mm.shape
    return np.concatenate([mm[:, :c1], np.repeat(mm[:, c1:c1 + 1], half, 1), mm[:, c1:c2],
                           np.repeat(mm[:, c2:c2 + 1], half, 1), mm[:, c2:]], 1)
NOX = OX - half / K                                      # board x of the new mask's column 0
B = stretch(body)
D = np.zeros_like(B)
for d in drops:
    ys, xs = np.nonzero(d); cx = OX + xs.mean() / K
    sh = 0 if cx < CUT1 else (half if cx < CUT2 else 2 * half)
    D[:, :d.shape[1]] |= np.pad(d, ((0, 0), (sh, 0)))[:, :d.shape[1]] if False else False
    D[ys, xs + sh] = True
def layer(mask, **kw):
    d = T.path_for(mask, **kw)
    nums = [float(v) for v in re.findall(r'-?\d+(?:\.\d+)?', d)]
    xs, ys = np.array(nums[0::2]) / K + NOX, np.array(nums[1::2]) / K + OY
    x0, y0 = xs.min(), ys.min()
    it = iter(nums)
    def rep(mt):
        x = float(mt.group(1)) / K + NOX - x0; y = float(mt.group(2)) / K + OY - y0
        return f'{x:.2f} {y:.2f}'
    dd = re.sub(r'(-?\d+(?:\.\d+)?)\s+(-?\d+(?:\.\d+)?)', rep, d)
    return {'x': round(x0, 2), 'y': round(y0, 2), 'w': round(xs.max() - x0, 2), 'h': round(ys.max() - y0, 2), 'd': dd}
out = {'Edge': layer(B)}
# navy plate: inset the body, then drop thin arms so the arms stay solid edge colour (like the reference's red wings)
ER = int(sys.argv[3]) if len(sys.argv) > 3 else 5
OP = int(sys.argv[4]) if len(sys.argv) > 4 else 7
P = T.erode(B, ER * K)
P = T.dilate(T.erode(P, OP * K), OP * K) & P
P = T.comps(P, 50)[0]
out['Plate'] = layer(P)
out['Droplets'] = [layer(c) for c in T.comps(D, 20)]
json.dump(out, open(S + '/layers.json', 'w'))
for k, v in out.items():
    if isinstance(v, list): print(k, [(o['x'], o['y'], o['w'], o['h']) for o in v])
    else: print(k, v['x'], v['y'], v['w'], v['h'], len(v['d']))
# preview
H = B.shape[0]
img = np.zeros(B.shape + (3,), np.uint8) + np.array([140, 150, 175], np.uint8)
img[B | D] = (222, 37, 103); img[P] = (32, 38, 69)
Image.fromarray(img).resize((B.shape[1] // 4, H // 4)).save(S + '/preview_shape.png')
