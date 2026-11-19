# compare texture candidates on one blue card (2x) against the reference crop
import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image, ImageOps, ImageFilter
W = sys.argv[1]
ref = Image.open(W + '/work/ref2x.png').convert('RGB')
cw, ch = 139, 133
crop = ref.crop((1282, 332, 1282 + cw, 332 + ch))
yy, xx = np.mgrid[0:ch, 0:cw]; t = np.clip((xx / cw + yy / ch) / 2, 0, 1)
def grad(stops):
    out = np.zeros((ch, cw, 3))
    for c in range(3):
        out[..., c] = np.interp(t, [s[0] for s in stops], [s[1][c] for s in stops])
    return out
hx = lambda h: [int(h[i:i + 2], 16) for i in (1, 3, 5)]
base = grad([(0, hx('#D6FBFF')), (0.45, hx('#62E3F7')), (1, hx('#1DAAE9'))])
def overlay(b, s, op):
    b1, s1 = b / 255, s / 255
    o = np.where(b1 < 0.5, 2 * b1 * s1, 1 - 2 * (1 - b1) * (1 - s1))
    return (b1 * (1 - op) + o * op) * 255
def screen(b, s, op):
    b1, s1 = b / 255, s / 255; o = 1 - (1 - b1) * (1 - s1); return (b1 * (1 - op) + o * op) * 255
def tex(path, scale, rot, invert=False, blur=0):
    im = Image.open(path).convert('L')
    if invert: im = ImageOps.invert(im)
    im = ImageOps.autocontrast(im, cutoff=1)
    if blur: im = im.filter(ImageFilter.GaussianBlur(blur))
    w = int(max(cw, ch) * scale); im = im.resize((w, int(w * im.height / im.width)), Image.LANCZOS).rotate(rot, expand=True, fillcolor=0)
    x0 = (im.width - cw) // 2; y0 = (im.height - ch) // 2
    return np.asarray(im.crop((x0, y0, x0 + cw, y0 + ch))).astype(float)[..., None].repeat(3, 2)
A = overlay(base, tex(W + '/dl/481097356/a.webp', 1.7, 20), 0.8)
B = overlay(base, tex(W + '/dl/481097356/a.webp', 3.2, 20, blur=2), 0.45)
C = screen(base, tex(W + '/dl/521843805/a.webp', 1.6, 35, invert=True, blur=1.5), 0.55)
D = screen(base, tex(W + '/dl/521843805/a.webp', 2.4, 60, invert=True, blur=2.5), 0.6)
E = screen(base, tex(W + '/dl/526564233/a.webp', 1.4, 30, invert=False, blur=1), 0.6)
tiles = [np.asarray(crop).astype(float), A, B, C, D, E]
sheet = Image.new('RGB', ((cw + 8) * len(tiles), ch), (40, 40, 40))
for i, a in enumerate(tiles): sheet.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), (i * (cw + 8), 0))
sheet.resize((sheet.width * 2, sheet.height * 2), Image.LANCZOS).save(W + '/work/tex_test.png')
print('ok')
