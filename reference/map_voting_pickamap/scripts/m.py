import numpy as np
from PIL import Image
A = np.asarray(Image.open('/Users/liamsantos/Roblox Splatoon/reference/map_voting_pickamap/ref_pick_a_map.webp').convert('RGB')).astype(int)
L = A.mean(2); MN = A.min(2); MX = A.max(2)
def bbox(region, cond):
    x0,y0,x1,y1 = region
    sub = cond(A[y0:y1, x0:x1])
    ys, xs = np.nonzero(sub)
    if len(xs)==0: return None
    return (x0+xs.min(), y0+ys.min(), x0+xs.max()+1, y0+ys.max()+1, int(sub.sum()))
white = lambda p: p.min(2) > 225
dark = lambda p: p.max(2) < 40
