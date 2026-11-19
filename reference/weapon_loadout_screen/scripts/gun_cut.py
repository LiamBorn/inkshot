import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
src, out = sys.argv[1], sys.argv[2]
A = np.asarray(Image.open(src).convert('RGB')).astype(float)
X0,Y0,X1,Y1 = 600,440,1350,850
P = A[Y0:Y1, X0:X1]; H,W = P.shape[:2]
poly = [(612,520),(624,516),(690,530),(790,550),(800,523),(822,520),(824,456),(850,451),(856,520),(864,516),(1000,545),(1150,553),(1205,560),(1225,592),(1222,622),(1220,706),(1252,705),(1252,812),(1198,817),(1173,770),(1150,742),(1120,745),(1117,800),(1072,842),(1028,837),(1022,800),(1048,742),(1010,707),(940,692),(880,652),(840,617),(790,584),(700,576),(640,572),(610,568)]
stock = [(1220,622),(1252,626),(1298,658),(1318,661),(1334,664),(1336,700),(1322,703),(1321,735),(1283,736),(1278,722),(1270,710),(1242,707),(1220,706)]
pm = Image.new('L',(W,H),0); ImageDraw.Draw(pm).polygon([(x-X0,y-Y0) for x,y in poly], fill=255)
inside = np.asarray(pm) > 0
sm = Image.new('L',(W,H),0); ImageDraw.Draw(sm).polygon([(x-X0,y-Y0) for x,y in stock], fill=255)
stockm = np.asarray(sm) > 0
R,G,B = P[...,0],P[...,1],P[...,2]
mx = P.max(2); mn = P.min(2)
blue = (B - R > 75) & (B > 110)
white = (mn > 175) & (mx - mn < 38)
brick = (R - B > 25) & (G - B < 26) & (mx > 95) & (mx < 215)
mortar = (mx - mn < 45) & (mx > 120) & (G - B < 26) & (R - B > 8)
bg = blue | white | brick | mortar
m = (inside & ~bg) | (stockm & ~blue)
m = ndimage.binary_opening(m, iterations=1)
lab, n = ndimage.label(m)
sizes = ndimage.sum(m, lab, range(1, n+1))
keep = np.zeros_like(m)
big = np.argsort(sizes)[::-1]
print('components', n, sizes[big[:6]].astype(int))
keep = np.isin(lab, [i+1 for i in big if sizes[i] > 1000])
keep = ndimage.binary_closing(keep, iterations=2)
holes = ndimage.binary_fill_holes(keep) & ~keep
hl, hn = ndimage.label(holes)
hs = ndimage.sum(holes, hl, range(1, hn+1))
for i, v in enumerate(hs):
    sl = ndimage.find_objects(hl == (i+1))[0]
    if v > 100: print('hole', int(v), 'x', sl[1].start+X0, sl[1].stop+X0, 'y', sl[0].start+Y0, sl[0].stop+Y0)
    if v < 120 or v > 1000: keep |= hl == (i+1)
print('holes', sorted(hs.astype(int))[-5:])
a = ndimage.gaussian_filter(keep.astype(float), 0.8)
rgba = np.dstack([P, a*255]).astype(np.uint8)
im = Image.fromarray(rgba)
bb = im.getbbox(); print('bbox in crop', bb, 'source', (bb[0]+X0, bb[1]+Y0, bb[2]+X0, bb[3]+Y0))
im.crop(bb).save(out + '/gun_cut.png')
# preview on magenta
pv = Image.new('RGBA', im.size, (255,0,255,255)); pv.alpha_composite(im); pv.convert('RGB').save(out + '/gun_cut_preview.png')
np.save(out + '/gun_mask.npy', keep)
