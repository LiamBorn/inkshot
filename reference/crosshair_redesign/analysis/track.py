# Track the reference crosshair per frame: white UI blobs in the crop, split into
# crosshair parts (dashes/dot/brackets) and the recharge widget (icon + bar).
import glob, json, math, re, sys
import numpy as np
from PIL import Image
from scipy import ndimage

rows = []
for f in sorted(glob.glob('frames/crop/*.png')):
    t = float(re.search(r'_(\d+\.\d+)\.png', f).group(1))
    a = np.asarray(Image.open(f).convert('RGB')).astype(int)
    mn = a.min(axis=2); mx = a.max(axis=2)
    mask = (mn > 232) & (mx - mn < 22)
    lab, n = ndimage.label(mask)
    blobs = []
    for i, sl in enumerate(ndimage.find_objects(lab), 1):
        ys, xs = np.nonzero(lab[sl] == i)
        if len(xs) < 3: continue
        ys = ys + sl[0].start; xs = xs + sl[1].start
        cx, cy = xs.mean(), ys.mean()
        # principal axis
        if len(xs) > 4:
            c = np.cov(np.vstack([xs, ys]))
            w, v = np.linalg.eigh(c)
            ang = math.degrees(math.atan2(v[1, 1], v[0, 1]))
            elong = math.sqrt(max(w[1], 1e-6) / max(w[0], 1e-6))
        else:
            ang, elong = 0, 1
        blobs.append(dict(cx=round(cx, 1), cy=round(cy, 1), n=int(len(xs)),
                          w=int(xs.max() - xs.min() + 1), h=int(ys.max() - ys.min() + 1),
                          ang=round(ang, 1), el=round(elong, 2)))
    rows.append(dict(t=t, blobs=blobs))
json.dump(rows, open('analysis/blobs.json', 'w'))
print(len(rows))
