# Splits each capture into a HUD-free 3-D plate (HUD boxes filled from their surroundings) and one shared HUD
# layer (tight element shapes from live_1), so the 3-D view can move while the HUD stays put.
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

W, H = 1918, 1080
# tight HUD element shapes (x0, y0, x1, y1, radius)
SHAPES = [
    (415, 4, 1606, 134, 20),      # mode label, score splats, clock, mode name (sky behind)
    (428, 138, 1498, 282, 20),    # kill roster (sky)
    (1503, 90, 1891, 208, 26),    # kill feed pills
    (1708, 500, 1832, 550, 10), (1834, 498, 1890, 554, 12),  # Settings + K
    (1673, 664, 1886, 752, 24),   # weapon plate (Ink AK)
    (1704, 780, 1776, 836, 8), (1842, 790, 1878, 828, 6),    # gun 2
    (1718, 880, 1766, 944, 8), (1842, 896, 1878, 932, 6),    # gun 3
    (50, 670, 250, 994, 22),      # minimap
    (24, 1010, 586, 1058, 24),    # health bar
    (690, 896, 1234, 1078, 16),   # ability cards + F
    (1376, 982, 1890, 1052, 30),  # key bar
]

def shape_mask(grow, feather):
    m = Image.new('L', (W, H), 0)
    d = ImageDraw.Draw(m)
    for x0, y0, x1, y1, r in SHAPES:
        d.rounded_rectangle((x0 - grow, y0 - grow, x1 + grow, y1 + grow), radius=r + grow, fill=255)
    return m.filter(ImageFilter.GaussianBlur(feather)) if feather else m

def plate(src, out):
    im = np.asarray(Image.open(src).convert('RGB')).astype(np.float32)
    hole = np.asarray(shape_mask(10, 0)) > 0
    # nearest known pixel for every hole pixel, then soften inside the holes
    _, (iy, ix) = ndimage.distance_transform_edt(hole, return_indices=True)
    near = im[iy, ix]
    soft = np.stack([ndimage.gaussian_filter(near[..., c], 22) for c in range(3)], -1)
    outim = np.where(hole[..., None], soft, im)
    Image.fromarray(np.clip(outim, 0, 255).astype(np.uint8)).save(out, quality=94)

plate('preview/bg/kid.jpg', 'preview/bg/kid3d.jpg')
plate('preview/bg/squid.jpg', 'preview/bg/squid3d.jpg')
m = shape_mask(2, 1.5)
rgba = Image.new('RGBA', (W, H), (255, 255, 255, 0)); rgba.putalpha(m); rgba.save('preview/bg/hudmask.png')
print('ok')

# Over the sky (top bar, roster, kill feed) the boxes are replaced by the HUD's own pixels: where the capture
# differs from its smooth sky fill.
im = np.asarray(Image.open('preview/bg/squid.jpg').convert('RGB')).astype(np.float32)
pl = np.asarray(Image.open('preview/bg/squid3d.jpg').convert('RGB')).astype(np.float32)
diff = np.abs(im - pl).sum(2) > 30
sky = np.zeros((H, W), bool)
for x0, y0, x1, y1, r in SHAPES[:3]:
    sky[y0:y1, x0:x1] = True
hud_sky = ndimage.binary_dilation(diff & sky, iterations=5)
hud_sky = ndimage.binary_fill_holes(hud_sky)
base = np.asarray(shape_mask(2, 1.5)).astype(np.float32) / 255
boxes_sky = np.asarray(shape_mask(2, 0)).astype(bool) & sky
alpha = np.where(boxes_sky, 0, base)
soft = ndimage.gaussian_filter(hud_sky.astype(np.float32), 1.5)
alpha = np.maximum(alpha, np.where(sky, soft, 0))
a8 = Image.fromarray((np.clip(alpha, 0, 1) * 255).astype(np.uint8))
rgba = Image.new('RGBA', (W, H), (255, 255, 255, 0)); rgba.putalpha(a8); rgba.save('preview/bg/hudmask.png')
print('sky mask ok', hud_sky.sum())
