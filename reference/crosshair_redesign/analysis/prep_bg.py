# Prepares the in-game backgrounds for the preview videos:
#  - paints out the old reticle baked into the squid_vfx live captures (diffusion fill of its white/navy pixels)
#  - builds a feathered HUD mask (the HUD stays put while the 3-D view moves)
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

SRC = '../squid_vfx/screens/'
OUT = 'preview/bg/'

def clean(name, out):
    im = np.asarray(Image.open(SRC + name).convert('RGB')).astype(float)
    H, W, _ = im.shape
    yy, xx = np.mgrid[0:H, 0:W]
    cx, cy = 958, 540
    near = (xx - cx) ** 2 + (yy - cy) ** 2 < 48 ** 2
    mn, mx = im.min(2), im.max(2)
    ret = near & ((mn > 200) | (mx < 95))
    ret = ndimage.binary_dilation(ret, iterations=3)
    out_im = im.copy()
    # diffusion fill on a small window: repeatedly average the 4 neighbours inside the mask
    y0, y1, x0, x1 = cy - 70, cy + 70, cx - 70, cx + 70
    win = out_im[y0:y1, x0:x1].copy(); mk = ret[y0:y1, x0:x1]
    for _ in range(600):
        avg = (np.roll(win, 1, 0) + np.roll(win, -1, 0) + np.roll(win, 1, 1) + np.roll(win, -1, 1)) / 4
        win[mk] = avg[mk]
    out_im[y0:y1, x0:x1] = win
    # tiny grain so the fill doesn't look airbrushed
    rng = np.random.default_rng(3)
    out_im[ret] += rng.normal(0, 2.5, out_im[ret].shape)
    Image.fromarray(np.clip(out_im, 0, 255).astype(np.uint8)).save(OUT + out, quality=95)
    return ret.sum()

print('kid', clean('live_2_bot_dive_right.jpg', 'kid.jpg'))
print('squid', clean('live_1.jpg', 'squid.jpg'))

# HUD mask (1918 x 1080 captures): the HUD parts' boxes, feathered
W, H = 1918, 1080
m = Image.new('L', (W, H), 0)
from PIL import ImageDraw
d = ImageDraw.Draw(m)
boxes = [
    (410, 0, 1610, 132),     # top bar (mode label, scores, clock)
    (425, 140, 1500, 282),   # kill roster
    (1500, 88, 1895, 210),   # kill feed
    (1700, 495, 1892, 560),  # Settings K
    (1665, 660, 1890, 945),  # weapon list
    (50, 670, 250, 995),     # minimap
    (22, 1008, 590, 1060),   # health bar
    (690, 895, 1232, 1075),  # abilities
    (1372, 980, 1892, 1052), # key bar
]
for b in boxes:
    d.rounded_rectangle(b, radius=18, fill=255)
m = m.filter(ImageFilter.GaussianBlur(6))
m.save(OUT + 'hudmask.png')
print('mask ok')
