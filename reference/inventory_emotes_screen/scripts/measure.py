# measure UI parts in the 2000x1301 reference frame (source px)
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage
A = np.asarray(Image.open('ref_inventory_emotes.webp').convert('RGB')).astype(int)
R, G, B = A[..., 0], A[..., 1], A[..., 2]
mx, mn = A.max(2), A.min(2)
def bbox(mask, x0, y0, x1, y1, label):
    m = mask[y0:y1, x0:x1]
    ys, xs = np.nonzero(m)
    if len(xs) == 0: print(label, 'none'); return
    print(f'{label}: x {x0+xs.min()}..{x0+xs.max()}  y {y0+ys.min()}..{y0+ys.max()}  n={len(xs)}')
white = (mn > 225)
bbox(white, 780, 210, 1230, 300, 'INVENTORY white')
bbox(white, 1880, 210, 1940, 290, 'close X white')
red = (R > 180) & (G < 90) & (B > 50) & (B < 140)
bbox(red, 1840, 190, 1970, 300, 'close red')
# per-tab text (white) and selected-tab navy text
for lab, x0, x1 in [('PACKS', 470, 680), ('KILL', 680, 900), ('WIN', 900, 1110), ('NAME', 1330, 1540)]:
    bbox(white, x0, 335, x1, 380, 'tab text ' + lab)
navy = (B > 60) & (R < 40) & (G < 50)
bbox(navy, 1120, 335, 1320, 380, 'EMOTES navy')
bbox(white, 1100, 320, 1335, 395, 'EMOTES white plate')
bbox(white, 1440, 900, 1870, 960, 'item name')
bbox(white, 1440, 965, 1600, 1005, 'desc')
bbox(white, 1650, 1085, 1850, 1135, 'UNEQUIP text')
teal = (G > 180) & (R < 120) & (B > 120)
bbox(teal, 1580, 1055, 1930, 1170, 'UNEQUIP teal')
green = (G > 190) & (R < 120) & (B < 130)
bbox(green, 150, 485, 210, 545, 'check badge')
bbox(white, 10, 455, 235, 700, 'card1 white all')
