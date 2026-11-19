import sys, json
sys.path.insert(0, sys.argv[1]); sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
import img
I1 = np.asarray(Image.open('ref1080.png').convert('RGB')).astype(float)
I2 = np.asarray(Image.open('ref2x.png').convert('RGB')).astype(float)
H, W = I1.shape[:2]
# ---------- background: paint every HUD piece out (1080 coords) ----------
BOXES = [(18,19,248,248),(186,231,210,255),(50,252,228,282),(18,284,248,300),
 (716,30,801,47),(810,20,842,55),(860,18,888,56),(932,22,980,46),(910,48,1000,63),(1027,19,1051,55),(1071,20,1103,55),(1108,30,1164,47),(682,59,900,69),(1012,59,1231,69),
 (1736,19,1896,112),(718,386,764,412),(1181,392,1247,422),(1351,393,1385,417),(918,652,993,687),(864,693,1047,713),
 (18,1006,132,1052),(236,1017,322,1035),(72,1036,326,1052),(1444,950,1524,1030),(1453,1026,1516,1051),
 (1688,904,1892,924),(1560,932,1750,998),(1768,940,1886,999),(1550,1009,1895,1017),(1689,1023,1795,1050),(1815,1019,1896,1053),(1552,955,1576,980),(0,1067,1920,1075)]
M = np.zeros((H, W), bool)
for x0, y0, x1, y1 in BOXES: M[y0:y1, x0:x1] = True
plate = I1.copy()
for x0, y0, x1, y1 in BOXES:
    p = 30; sub = (slice(max(0, y0 - p), min(H, y1 + p)), slice(max(0, x0 - p), min(W, x1 + p)))
    f = img.inpaint(plate[sub], M[sub], it=300, k=1)
    plate[sub] = np.where(M[sub][..., None], f, plate[sub])
# light grain over the painted areas so they don't look plastic
lum = I1.mean(2); hp = lum - ndimage.gaussian_filter(lum, 1.0)
sig = np.sqrt(ndimage.gaussian_filter(hp ** 2 * (~M), 10) / np.maximum(ndimage.gaussian_filter((~M).astype(float), 10), 1e-3))
nz = np.random.default_rng(7).standard_normal(lum.shape); nz -= ndimage.gaussian_filter(nz, 1.0); nz /= nz.std()
sm = np.clip(ndimage.gaussian_filter(M.astype(float), 1) * 1.3, 0, 1)
bg = np.clip(I1 * (1 - sm[..., None]) + (plate + (nz * sig * 0.8)[..., None]) * sm[..., None], 0, 255).astype(np.uint8)
Image.fromarray(bg).save('out/game_view.png')
Image.fromarray(I1.astype(np.uint8)).save('out/reference.png')
# ---------- map art (2x): arrow + red ping painted out ----------
mx0, my0, mx1, my1 = 22, 23, 244, 244
MM = np.zeros(I2.shape[:2], bool)
yy, xx = np.mgrid[0:I2.shape[0], 0:I2.shape[1]]
MM |= (xx - 2 * 133) ** 2 + (yy - 2 * 132.5) ** 2 < (2 * 8.5) ** 2      # player arrow
MM |= (xx - 2 * 143.6) ** 2 + (yy - 2 * 32.4) ** 2 < (2 * 7.5) ** 2     # enemy ping
sub = (slice(2 * (my0 - 6), 2 * (my1 + 6)), slice(2 * (mx0 - 6), 2 * (mx1 + 6)))
F2 = I2.copy(); F2[sub] = img.inpaint(I2[sub], MM[sub], it=400, k=1)
Image.fromarray(F2[2 * my0:2 * my1, 2 * mx0:2 * mx1].clip(0, 255).astype(np.uint8)).save('out/map_art.png')
# ---------- white / grey icon cut-outs (2x alpha) ----------
MN2 = I2.min(2); L2 = I2.mean(2)
def cut(name, box, thr=150, top=245, circle=None, use='min', excl=None):
    x0, y0, x1, y1 = [int(round(v * 2)) for v in box]
    V = MN2 if use == 'min' else L2
    r = np.zeros(V.shape, bool); r[y0:y1, x0:x1] = True
    if circle is not None:
        cx, cy, rr = [v * 2 for v in circle]; r &= (xx - cx) ** 2 + (yy - cy) ** 2 < rr ** 2
    if excl is not None:
        e0, f0, e1, f1 = [int(round(v * 2)) for v in excl]; r[f0:f1, e0:e1] = False
    hole = ndimage.binary_dilation((V > thr) & r, iterations=4) & r
    sub = (slice(y0 - 12, y1 + 12), slice(x0 - 12, x1 + 12))
    Bi = I2.copy(); Bi[sub] = img.inpaint(I2[sub], hole[sub], it=400, k=1)
    bv = Bi.min(2) if use == 'min' else Bi.mean(2)
    a = np.clip((V - bv - 10) / np.maximum(top - bv - 10, 1), 0, 1) * r
    a[a < 0.06] = 0
    ys, xs = np.nonzero(a > 0.02)
    bx0, by0, bx1, by1 = xs.min() - 1, ys.min() - 1, xs.max() + 2, ys.max() + 2
    rgba = np.dstack([np.full((by1 - by0, bx1 - bx0, 3), 255.0), a[by0:by1, bx0:bx1] * 255]).astype(np.uint8)
    Image.fromarray(rgba).save(f'out/{name}.png')
    return [round(bx0 / 2, 1), round(by0 / 2, 1), round(bx1 / 2, 1), round(by1 / 2, 1)]
art = {}
art['kf_gun1'] = cut('kf_gun1', (1802, 29, 1850, 41))
art['kf_gun2'] = cut('kf_gun2', (1799, 56, 1830, 73))
art['kf_gun3'] = cut('kf_gun3', (1781, 87, 1824, 104))
art['rifle'] = cut('rifle', (1562, 934, 1747, 996), excl=(1550, 952, 1580, 984))
art['pistol'] = cut('pistol', (1723, 1024, 1767, 1049), thr=130, top=215)
art['grenade'] = cut('grenade', (1845, 1020, 1868, 1052))
art['figure'] = cut('figure', (34, 1007, 54, 1043))
art['wolf'] = cut('wolf', (1462, 964, 1506, 1016), thr=95, top=180, circle=(1484, 989.3, 24), use='lum')
json.dump(art, open('out/art.json', 'w'), indent=1)
print(json.dumps(art))
# check sheet
sheet = Image.new('RGB', (2600, 200), (60, 70, 80)); x = 10
for n in art:
    im = Image.open(f'out/{n}.png'); s = min(180 / im.height, 4); im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))), Image.LANCZOS)
    sheet.paste(im, (x, 10), im); x += im.width + 14
sheet.save('chk_art.png')
Image.fromarray(bg).resize((1280, 720), Image.LANCZOS).save('chk_bg.png')
