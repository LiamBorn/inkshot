import sys, json, numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, sys.argv[1]); from common import *
fs, ts = frame_list()
d = json.load(open(os.path.join(ROOT, 'tools', 'cursor_path.json')))
cw = 120; cols = 11
F = len(fs); rows = (F + cols - 1)//cols
sheet = Image.new('RGB', (cols*cw, rows*(cw+14)), (20, 20, 20))
dr = ImageDraw.Draw(sheet)
for i, f in enumerate(fs):
    x, y = d['x'][i], d['y'][i]
    if x is None: continue
    im = Image.open(f).convert('RGB')
    cr = im.crop((int(x)-60, int(y)-60, int(x)+60, int(y)+60))
    c2 = ImageDraw.Draw(cr); c2.line((55, 60, 65, 60), fill=(255, 0, 0)); c2.line((60, 55, 60, 65), fill=(255, 0, 0))
    X, Y = (i % cols)*cw, (i//cols)*(cw+14)
    sheet.paste(cr, (X, Y+14))
    dr.text((X+2, Y+1), f"{ts[i]:.2f}{'' if d['detected'][i] else ' interp'}", fill=(255, 255, 0) if d['detected'][i] else (255, 80, 80))
sheet.save(os.path.join(ROOT, 'clip_check', 'cursor_check.jpg'), quality=88)
