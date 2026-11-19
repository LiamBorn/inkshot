# draw the traced shapes over the reference (debug view)
import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image, ImageDraw
g = json.load(open('work/geom.json'))
im = Image.open('ref_inventory_emotes.webp').convert('RGB').crop((0, 440, 600, 890)).resize((1200, 900))
d = ImageDraw.Draw(im)
T = lambda pts: [((x) * 2, (y - 440) * 2) for x, y in pts]
CARDS = [(41, 494), (220, 494), (399, 494), (41, 692), (220, 692), (399, 692)]
for x0, y0 in CARDS:
    d.polygon(T([(x0 + x, y0 + y) for x, y in g['floor_rel']]), outline=(255, 0, 255))
for k, ps in g['silhouettes'].items():
    for p in ps: d.polygon(T(p), outline=(0, 255, 0))
d.polygon(T(g['check']), outline=(255, 0, 0))
im.save('work/check_geom.png')
