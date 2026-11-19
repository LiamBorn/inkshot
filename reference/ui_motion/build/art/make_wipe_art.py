"""SplatWipe art from the InkSplatterScreen's Splat1 (group324_export/pieces/Splat1.png, white + alpha, 1024 px).

wipe_hole.png  white, opaque everywhere except Splat1's shape (re-centred on its body), so a tinted picture is ink
               with a splat-shaped hole. Cleared pixels keep their white colour at alpha 0 (no dark seams).
wipe_rim.png   white ring hugging the outside of that hole's outline (a flash on the hole's rim).
Prints the hole's narrowest valley (from the picture centre, as a share of the picture side) for SplatWipe.
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', '..', '..', 'group324_export', 'pieces', 'Splat1.png')
im = Image.open(SRC).convert('RGBA')
N = im.size[0]
a = np.array(im)[:, :, 3].astype(np.float64) / 255.0

# re-centre on the body's centroid (pixels well inside the splat)
ys, xs = np.nonzero(a > 0.5)
cx, cy = xs.mean(), ys.mean()
dx, dy = int(round(N / 2 - cx)), int(round(N / 2 - cy))
shifted = np.zeros_like(a)
src = a[max(0, -dy):N - max(0, dy), max(0, -dx):N - max(0, dx)]
shifted[max(0, dy):max(0, dy) + src.shape[0], max(0, dx):max(0, dx) + src.shape[1]] = src
a = shifted

# narrowest valley from the centre (alpha 0.5 contour)
c = N / 2
mins = []
for k in range(1440):
    th = 2 * math.pi * k / 1440
    r = 0.0
    while True:
        x, y = int(c + r * math.cos(th)), int(c + r * math.sin(th))
        if x < 0 or y < 0 or x >= N or y >= N or a[y, x] < 0.5:
            break
        r += 0.5
    mins.append(r)
valley = min(mins) / N
print('shift', dx, dy, 'valley', round(valley, 4), 'median', round(float(np.median(mins)) / N, 4))

hole = np.zeros((N, N, 4), np.uint8)
hole[:, :, :3] = 255
hole[:, :, 3] = np.clip((1 - a) * 255 + 0.5, 0, 255).astype(np.uint8)
Image.fromarray(hole, 'RGBA').save(os.path.join(HERE, 'wipe_hole.png'))

# rim: the splat grown by ~2.4 % of the picture, minus the splat, softened
alpha = Image.fromarray(np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8), 'L')
grown = alpha.filter(ImageFilter.MaxFilter(49)).filter(ImageFilter.GaussianBlur(6))
ring = np.clip(np.array(grown).astype(np.float64) / 255.0 - a, 0, 1)
ring = np.array(Image.fromarray((ring * 255).astype(np.uint8), 'L').filter(ImageFilter.GaussianBlur(2))).astype(np.float64) / 255
rim = np.zeros((N, N, 4), np.uint8)
rim[:, :, :3] = 255
rim[:, :, 3] = np.clip(ring * 255 + 0.5, 0, 255).astype(np.uint8)
Image.fromarray(rim, 'RGBA').save(os.path.join(HERE, 'wipe_rim.png'))

# a preview: lime ink with the hole, rim on top, over grey
prev = Image.new('RGBA', (N, N), (120, 125, 135, 255))
ink = Image.new('RGBA', (N, N), (166, 240, 26, 255))
prev.alpha_composite(Image.composite(ink, Image.new('RGBA', (N, N), (0, 0, 0, 0)), Image.fromarray(hole[:, :, 3], 'L')))
prev.alpha_composite(Image.fromarray(rim, 'RGBA'))
prev.convert('RGB').resize((512, 512)).save(os.path.join(HERE, 'wipe_preview.jpg'), quality=85)
print('ok', os.path.getsize(os.path.join(HERE, 'wipe_hole.png')) // 1024, 'KB', os.path.getsize(os.path.join(HERE, 'wipe_rim.png')) // 1024, 'KB')
