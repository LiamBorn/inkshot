# contact sheet of downloaded textures (read-only)
import sys, os
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image, ImageDraw
root = sys.argv[1]; out = sys.argv[2]
keys = sorted(os.listdir(root))
T = 220; cols = 6; rows = (len(keys) + cols - 1) // cols
sheet = Image.new('RGB', (cols * T, rows * (T + 18)), (255, 0, 255))
d = ImageDraw.Draw(sheet)
for i, k in enumerate(keys):
    f = [x for x in os.listdir(os.path.join(root, k))][0]
    im = Image.open(os.path.join(root, k, f)).convert('RGBA')
    info = f"{k} {im.size[0]}x{im.size[1]}"
    im.thumbnail((T, T))
    bg = Image.new('RGBA', im.size, (128, 40, 160, 255)); bg.alpha_composite(im)
    x, y = (i % cols) * T, (i // cols) * (T + 18)
    sheet.paste(bg.convert('RGB'), (x, y + 18)); d.text((x + 2, y + 2), info, fill=(255, 255, 255))
sheet.save(out)
