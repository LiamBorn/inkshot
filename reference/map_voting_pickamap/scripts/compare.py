import sys, numpy as np
from PIL import Image
rn = sys.argv[1]; tag = sys.argv[2]
R = Image.open(rn).convert('RGB'); ref = Image.open('art/reference.png').convert('RGB')
def refc(off):
    c = Image.new('RGB', (1920, 1080), (0, 0, 0)); c.paste(ref, (0, off)); return c
REG = {'topleft': ((0, 0, 470, 210), 0, 3), 'matchbar': ((600, 25, 1320, 200), 0, 2), 'title': ((640, 240, 1290, 380), 35, 2),
       'cards': ((300, 380, 1600, 700), 35, 1), 'level': ((1590, 5, 1920, 60), 0, 4), 'bottom': ((0, 1030, 1920, 1080), 70, 1)}
out = []
for k, (b, off, s) in REG.items():
    a = np.asarray(R.crop(b)).astype(float); c = refc(off); bb = np.asarray(c.crop(b)).astype(float)
    d = np.abs(a - bb).mean(); out.append(f'{k}: mean diff {d:.1f}')
    w, h = b[2] - b[0], b[3] - b[1]
    sb = Image.new('RGB', (w * s, h * s * 2 + 6), (255, 0, 255))
    sb.paste(c.crop(b).resize((w * s, h * s), Image.LANCZOS), (0, 0)); sb.paste(R.crop(b).resize((w * s, h * s), Image.LANCZOS), (0, h * s + 6))
    sb.save(f'work/cmp_{tag}_{k}.png')
print('\n'.join(out))
