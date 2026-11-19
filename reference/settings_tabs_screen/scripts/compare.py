# compare.py <tab> <render.png> <out_prefix> : side-by-side + zooms (reference band at y 35)
import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image
t, rp, out = sys.argv[1], sys.argv[2], sys.argv[3]
ref = Image.new('RGB', (1920, 1080)); ref.paste(Image.open(f'art/reference_{t}.png').convert('RGB'), (0, 35))
ren = Image.open(rp).convert('RGB').resize((1920, 1080))
sb = Image.new('RGB', (1920, 2160)); sb.paste(ref, (0, 0)); sb.paste(ren, (0, 1080)); sb.resize((960, 1080)).save(out + '_sbs.png')
crops = {'tabs': (430, 80, 1620, 240), 'list_top': (470, 210, 1040, 560), 'list_bot': (470, 560, 1040, 930), 'info': (1010, 210, 1450, 600)}
for k, b in crops.items():
    w, h = b[2]-b[0], b[3]-b[1]
    s = Image.new('RGB', (w, h*2+6), (255, 0, 255)); s.paste(ref.crop(b), (0, 0)); s.paste(ren.crop(b), (0, h+6))
    sc = min(1.0, 1400/w); s.resize((int(w*sc), int((h*2+6)*sc))).save(f'{out}_{k}.png')
print('ok')
