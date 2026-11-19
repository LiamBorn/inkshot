# Contact sheet of the downloaded ui-resources textures (on mid grey). python3 -I scripts/sheet.py
import sys, os; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image, ImageDraw
D = '../ui_textures/dl'; ids = sorted(os.listdir(D))
cell = 200; cols = 8; rows = (len(ids)+cols-1)//cols
sheet = Image.new('RGB', (cols*cell, rows*(cell+16)), (110,110,120)); dr = ImageDraw.Draw(sheet)
for i, k in enumerate(ids):
    f = os.listdir(os.path.join(D,k))[0]; im = Image.open(os.path.join(D,k,f)).convert('RGBA')
    im.thumbnail((cell-8, cell-8)); x = (i%cols)*cell; y = (i//cols)*(cell+16)
    bg = Image.new('RGBA', im.size, (110,110,120,255)); bg.alpha_composite(im)
    sheet.paste(bg.convert('RGB'), (x+4, y+4)); dr.text((x+4, y+cell), k, fill=(255,255,0))
sheet.save('work/tex_sheet.png'); print(len(ids))
