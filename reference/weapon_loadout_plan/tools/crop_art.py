# Crops every element of the WEAPONS frame out of the 4 frame-aligned Figma sheets (preview/art/sheets/*.png, each a
# 1920 x 1080 board with that set's layers at their board positions). Writes preview/art/<name>.png + art/boxes.json
# (each picture's board box, so the engine places it pixel for pixel).   python3 -I tools/crop_art.py
import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image
S = {k: Image.open(f'preview/art/sheets/{k}.png').convert('RGBA') for k in ['A_bg', 'B', 'C', 'D']}
# name: (sheet, x0, y0, x1, y1) in board px (element box + room for its stroke / glow / shadow)
E = {
  'sel_frame':  ('B', 40, 201, 172, 327),
  'row_burst':  ('B', 72, 555, 388, 631),
  'row_rocket': ('B', 72, 755, 388, 831),
  'title_card': ('B', 1463, 198, 1897, 380),
  'equip':      ('B', 1559, 831, 1840, 918),
  'bar':        ('B', 768, 972, 1158, 1070),
  'close':      ('B', 1790, 77, 1885, 165),
  'underline':  ('B', 664, 149, 1261, 173),
  'pin':        ('B', 1594, 39, 1611, 62),
  'row_pump':   ('C', 72, 655, 388, 731),
  'row_sniper': ('C', 72, 854, 388, 931),
  'row_sel':    ('C', 105, 422, 472, 560),
  'lock':       ('D', 342, 555, 410, 627),
  'check':      ('D', 397, 419, 481, 499),
  'icon':       ('D', 811, 943, 904, 1018),
}
boxes = {}
for name, (sh, x0, y0, x1, y1) in E.items():
    im = S[sh].crop((x0, y0, x1, y1))
    bb = im.getbbox()
    if bb is None: print('EMPTY', name); continue
    im = im.crop(bb); X0, Y0 = x0 + bb[0], y0 + bb[1]
    im.save(f'preview/art/{name}.png'); boxes[name] = [X0, Y0, im.width, im.height]
S['A_bg'].convert('RGB').save('preview/art/bg_board.jpg', quality=90)
json.dump(boxes, open('preview/art/boxes.json', 'w'), indent=0)
for k, v in boxes.items(): print(k, v)
