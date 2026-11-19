"""Text-fit check for dump_layout.lua JSONs: Roblox draws TextSize as the line height (Builder Sans em = 0.83 of it),
so a label overflows when its PIL width at 0.83 x TextSize is wider than its box.
  python3 textfit.py captures/layout_<tag>_*.json"""
import json, sys
from PIL import ImageFont
F = {w: '../../kit/fonts/BuilderSans-%s.otf' % w for w in ['Regular', 'Medium', 'Bold', 'ExtraBold']}
cache = {}
for path in sys.argv[1:]:
    doc = json.load(open(path))
    bad = []
    for e in doc['Items']:
        t = e.get('t')
        if not t or e.get('tt', 0) > 0.9 or e['w'] <= 0:
            continue
        size = max(1, round(e['ts'] * 0.83))
        key = (e.get('fw', 'Medium'), size)
        if key not in cache:
            cache[key] = ImageFont.truetype(F.get(key[0], F['Medium']), size)
        w = cache[key].getlength(t)
        if w > e['w'] + 1:
            bad.append('%s "%s" %d>%d' % (e['path'].split('.')[-2] + '.' + e['path'].split('.')[-1], t, w, e['w']))
    print('%dx%d %s: %d overflow%s' % (doc['W'], doc['H'], doc['Mode'], len(bad), (' ' + '; '.join(bad[:6])) if bad else ''))
