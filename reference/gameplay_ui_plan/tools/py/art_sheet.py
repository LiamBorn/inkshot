import sys, os
from PIL import Image, ImageDraw
art = sys.argv[1]; out = sys.argv[2]
names = [n for n in sorted(os.listdir(art)) if n.endswith('.png') and n not in ('bg.png','static.png','won_glow.png','won_speedlines.png','won_streaks.png')]
W = 1500; x = y = 10; rowh = 0; cells = []
for n in names:
    im = Image.open(os.path.join(art, n)).convert('RGBA')
    if x + im.width + 10 > W: x = 10; y += rowh + 28; rowh = 0
    cells.append((n, im, x, y)); x += im.width + 16; rowh = max(rowh, im.height)
H = y + rowh + 30
sheet = Image.new('RGBA', (W, H), (90, 110, 140, 255))
d = ImageDraw.Draw(sheet)
for i in range(0, W, 20):
    for j in range(0, H, 20):
        if (i//20 + j//20) % 2: d.rectangle([i, j, i+19, j+19], fill=(120, 140, 170, 255))
for n, im, x, y in cells:
    sheet.alpha_composite(im, (x, y + 16)); d.text((x, y), n[:-4], fill=(255,255,0,255))
sheet.convert('RGB').save(out, quality=88)
print(out, W, H)
