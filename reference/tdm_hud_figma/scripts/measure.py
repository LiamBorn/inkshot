import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image
import numpy as np
from scipy import ndimage
I = np.asarray(Image.open('ref2x.png').convert('RGB')).astype(float)
R, G, B = I[..., 0], I[..., 1], I[..., 2]; L = I.mean(2); MN = I.min(2); MX = I.max(2)
preds = {
 'white': lambda: MN > 170,
 'bright': lambda: MN > 140,
 'grey': lambda: (MN > 120) & (MX - MN < 40),
 'cyan': lambda: (B > 150) & (G > 130) & (R < G - 25),
 'red': lambda: (R > 150) & (R > G + 50) & (R > B + 40),
 'orange': lambda: (R > 180) & (G > 90) & (B < 110) & (R > B + 90),
 'yellow': lambda: (R > 170) & (G > 140) & (B < 160) & (R > B + 40),
 'teal': lambda: (G > 120) & (B > 110) & (R < G - 10),
}
cache = {k: f() for k, f in preds.items()}
items = [
 # name, pred, ref box x0 y0 x1 y1
 ('KITCHEN','bright',(18,282,90,302)),('SW 203','bright',(180,282,250,302)),('S','bright',(74,268,92,283)),('SW','bright',(156,268,178,283)),
 ('N badge','orange',(185,230,212,256)),('heading tri','orange',(120,250,145,265)),('ticks','bright',(45,255,235,268)),
 ('VANGUARD top','bright',(700,28,805,48)),('shield','cyan',(808,18,842,56)),('six','bright',(855,20,895,56)),('timer','bright',(925,20,990,46)),
 ('FIRST TO 40','bright',(905,48,1005,64)),('one','bright',(1022,20,1055,56)),('hex','red',(1068,18,1105,56)),('hex o','orange',(1068,18,1105,56)),('EMBER','bright',(1105,28,1170,48)),
 ('fill L','cyan',(680,58,760,70)),('fill R','red',(1200,58,1235,70)),('fill R o','orange',(1200,58,1235,70)),
 ('kf Lumen1','red',(1745,24,1800,46)),('kf gun1','white',(1798,24,1855,46)),('kf Vex','cyan',(1850,24,1890,46)),
 ('kf NOVA','cyan',(1750,52,1795,75)),('kf gun2','white',(1795,50,1835,78)),('kf Lumen2','red',(1833,52,1885,75)),
 ('kf You','white',(1745,84,1778,106)),('kf gun3','white',(1778,82,1828,106)),('kf Wraithe','red',(1828,84,1885,106)),('kf bar','orange',(1880,76,1896,114)),
 ('Cinder','teal',(715,385,765,402)),('Cinder arr','teal',(730,402,752,412)),('Vex tag','teal',(1180,396,1208,412)),('Vex arr','teal',(1186,412,1202,422)),
 ('NOVA tag','teal',(1208,392,1248,408)),('NOVA arr','teal',(1220,408,1236,419)),('Juno','bright',(1350,392,1385,408)),('Juno arr','bright',(1360,408,1375,417)),
 ('+100','yellow',(912,650,1000,688)),('ELIMINATED','white',(860,692,980,714)),('Wraithe c','red',(982,692,1050,714)),
 ('figure','white',(30,1004,58,1044)),('underline','grey',(15,1044,72,1051)),('plus','white',(74,1016,97,1036)),('83','white',(98,1008,130,1033)),
 ('VANGUARD bl','grey',(235,1016,325,1035)),('hpbar','white',(72,1038,330,1052)),
 ('bullet','orange',(1688,908,1712,922)),('KR-7','white',(1714,905,1860,924)),('firemode','white',(1862,905,1895,924)),
 ('rifle','white',(1565,930,1752,1000)),('17','white',(1765,938,1840,1000)),('124','grey',(1840,970,1890,1000)),('divider','grey',(1540,1008,1900,1017)),
 ('key2','grey',(1688,1022,1720,1050)),('pistol','white',(1720,1022,1770,1052)),('23','grey',(1770,1026,1795,1046)),('keyG','grey',(1814,1022,1846,1050)),
 ('grenade','white',(1844,1018,1868,1054)),('slashes','white',(1868,1022,1896,1048)),
 ('ring','white',(1444,948,1524,1030)),('wolf','grey',(1462,964,1506,1016)),('keyB','grey',(1452,1024,1482,1052)),('98%','white',(1482,1026,1518,1048)),
]
out = {}
for name, p, (x0, y0, x1, y1) in items:
    m = cache[p][y0*2:y1*2, x0*2:x1*2]
    ys, xs = np.nonzero(m)
    if len(xs) < 3: out[name] = None; continue
    px = I[y0*2:y1*2, x0*2:x1*2][m]
    # colour = mean of the brightest half of matched pixels
    k = px.mean(1); top = px[k >= np.median(k)].mean(0)
    out[name] = dict(b=[round(x0 + xs.min()/2, 1), round(y0 + ys.min()/2, 1), round(x0 + (xs.max()+1)/2, 1), round(y0 + (ys.max()+1)/2, 1)], c='#%02X%02X%02X' % tuple(int(v) for v in top), n=int(len(xs)))
for k, v in out.items(): print(k, v)
json.dump(out, open('measure.json', 'w'), indent=0)
