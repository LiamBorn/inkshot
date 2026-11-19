# Tab-dot textures from ui-resources id 17 "Halftone" by Niki (reference/ui_textures/dl/17/a.png):
# its dot rows (18 px apart, alternating offset, 36 px pitch) re-packed to 9 px apart so the lattice matches the
# reference tabs (pitch 54.4 x row step 13.5 frame px), alpha normalised, recoloured. Uniform scale only (dots stay round).
# Run: python3 -I scripts/prep_textures.py  (from reference/settings_tabs_screen)
import sys, shutil
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
src = Image.open('../ui_textures/dl/17/a.png').convert('RGBA')
a = np.asarray(src).astype(float)[..., 3]
# rows centred at 10.6 + 18k (k = 0..), dots at x 10.7 + 36j (even k) / 28.7 + 36j (odd k)
x0 = 360 - 7          # start a period so a dot centre sits at tile x = 7.7 (keeps the tile seamless: width 288 = 8 x 36)
bands = []
for k in range(10, 18):   # 8 bands from the uniform middle of the texture
    yc = 10.6 + 18*k
    y0 = int(round(yc - 4.5))
    bands.append(a[y0:y0+9, x0:x0+288])
tile = np.concatenate(bands, 0)            # 72 x 288
tile = tile / tile.max()
img = Image.fromarray(np.uint8(np.clip(tile*255, 0, 255)), 'L').resize((288*4, 72*4), Image.LANCZOS)
al = np.asarray(img).astype(float)/255
def save(rgb, name):
    out = np.zeros(al.shape + (4,), np.uint8)
    out[..., :3] = rgb; out[..., 3] = np.uint8(np.clip(al*255, 0, 255))
    Image.fromarray(out, 'RGBA').save(f'art/{name}')
save((228, 229, 231), 'tex_tab_dots_light.png')   # active tab: grey dots on white (measured #E4E5E7)
save((0, 0, 0), 'tex_tab_dots_dark.png')          # inactive tabs: black dots, layer opacity ~35 %
shutil.copy('../tasks_screen/art/tex_grain.png', 'art/tex_grain.png')   # id 146164592 Scratch texture (prepared by the Tasks board)
# preview
pv = Image.new('RGBA', (1152, 288), (255, 255, 255, 255)); pv.alpha_composite(Image.open('art/tex_tab_dots_light.png'))
pv.convert('RGB').save('work/tex_tab_dots_preview.png')
print('tile', tile.shape, 'img', img.size)
