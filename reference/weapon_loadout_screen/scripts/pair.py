# side-by-side crops: Figma render (left) vs reference mapped into board space (right). python3 -I scripts/pair.py work/shotN.png out_prefix
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image
shot = Image.open(sys.argv[1]).convert('RGB'); pre = sys.argv[2]
ref = Image.new('RGB', (1920, 1080), (0, 0, 0)); ref.paste(Image.open('art/reference.png').convert('RGB'), (0, 35))
# bottom-anchored parts: the reference's bottom edge sits 35 px higher than the board's, so also make a bottom-aligned copy
refb = Image.new('RGB', (1920, 1080), (0, 0, 0)); refb.paste(Image.open('art/reference.png').convert('RGB'), (0, 70))
regions = {'left_top': (50, 190, 450, 480, ref), 'left_rows': (50, 460, 470, 1010, ref), 'right_top': (1500, 220, 1920, 520, ref),
           'right_stats': (1500, 480, 1920, 900, ref), 'bottom': (740, 900, 1200, 1080, refb)}
for k, (x0, y0, x1, y1, R) in regions.items():
    a = shot.crop((x0, y0, x1, y1)); b = R.crop((x0, y0, x1, y1))
    w, h = a.size; s = 2 if w < 500 else 1
    out = Image.new('RGB', (w * 2 * s + 6, h * s), (255, 0, 255))
    out.paste(a.resize((w * s, h * s)), (0, 0)); out.paste(b.resize((w * s, h * s)), (w * s + 6, 0))
    out.save(f'{pre}_{k}.png')
