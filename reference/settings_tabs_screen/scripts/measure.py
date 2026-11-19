# Glyph boxes (frame px) for every text on the five settings tabs -> work/text_boxes.json
# run from reference/settings_tabs_screen: python3 -I scripts/measure.py
import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
TABS = ['1_general', '2_visuals', '3_keybinds', '4_crosshair', '5_audio']
A = {t: np.asarray(Image.open(f'ref_{t}.webp').convert('RGB')).astype(float) for t in TABS}
def bbox(mask, x0, y0, minpix=3):
    lab, k = ndi.label(mask)
    if k == 0: return None
    sz = ndi.sum(mask, lab, range(1, k+1))
    keep = np.isin(lab, [i+1 for i, s in enumerate(sz) if s >= minpix])
    ys, xs = np.nonzero(keep)
    if len(xs) == 0: return None
    return [int(xs.min()+x0), int(ys.min()+y0), int(xs.max()+x0+1), int(ys.max()+y0+1)]
def region(t, x0, y0, x1, y1):
    s = A[t][y0:y1, x0:x1]; v = s.mean(2); sat = s.max(2)-s.min(2); return s, v, sat
def white(t, box, thr=200):
    s, v, sat = region(t, *box); return bbox((v > thr) & (sat < 40), box[0], box[1])
def grey(t, box, lo=105, hi=185):
    s, v, sat = region(t, *box); return bbox((v > lo) & (v < hi) & (sat < 30), box[0], box[1], 6)
def dark(t, box, thr=90):
    s, v, sat = region(t, *box); return bbox(v < thr, box[0], box[1])
# rows: (rimTop, type, ctrlLeft)
ROWS = {
 '1_general': [(357,'slider',900),(481,'slider',900),(606,'slider',900),(731,'toggle',915),(818,'toggle',915),(906,'toggle',915),(994,'dropdown',862)],
 '2_visuals': [(384,'toggle',915),(472,'toggle',915),(560,'toggle',915),(647,'dropdown',862),(735,'toggle',915),(823,'toggle',915),(910,'dropdown',862)],
 '3_keybinds': [(384,'key',820),(472,'key',820),(560,'key',820),(647,'key',820),(735,'key',820),(823,'key',820),(910,'key',820),(998,'key',820)],
 '4_crosshair': [(384,'swatch',925),(472,'toggle',915)],
 '5_audio': [(384,'slider',900),(509,'slider',900),(634,'slider',900),(758,'toggle',915)],
}
out = {}
for t in TABS:
    o = {'rows': []}
    for (R, typ, cl) in ROWS[t]:
        r = {'R': R, 'type': typ}
        top = max(R+2, 363)
        if typ == 'key':
            r['title'] = white(t, (530, top, 800, R+64))
            r['key1'] = white(t, (815, top, 880, R+64))
            r['key2'] = white(t, (880, top, 965, R+64))
            r['trash'] = white(t, (965, top, 1015, R+64))
        else:
            r['title'] = white(t, (530, top, cl, R+42))
            r['caption'] = grey(t, (530, R+40 if typ != 'slider' else R+39, cl, R+60))
            if typ == 'slider':
                r['value'] = dark(t, (912, max(R+14, 363), 1015, R+52), 80)
            if typ == 'dropdown':
                r['dd_text'] = dark(t, (872, R+16, 980, R+55), 80)
                r['dd_tri'] = dark(t, (982, R+16, 1015, R+55), 80)
        o['rows'].append(r)
    # info panel title: white text in right panel
    o['info_title'] = white(t, (1085, 370 if t != '4_crosshair' else 590, 1480, 430 if t != '4_crosshair' else 640), 215)
    # description: light grey text below underline
    dy0 = 440 if t != '4_crosshair' else 652
    o['info_desc'] = grey(t, (1085, dy0, 1485, dy0+120), 140, 215)
    out[t] = o
# tab labels
tabx = [(470,680),(684,895),(898,1110),(1113,1325),(1328,1545)]
for i, t in enumerate(TABS):
    labs = []
    for j, (a, b) in enumerate(tabx):
        if j == i:  # active: navy text
            s, v, sat = region(t, a+20, 296, b-20, 340)
            labs.append(bbox((v < 110) & (s[..., 2] > s[..., 0]), a+20, 296))
        else:
            labs.append(white(t, (a+15, 296, b-15, 340), 215))
    out[t]['tabs'] = labs
json.dump(out, open('work/text_boxes.json', 'w'), indent=1)
for t in TABS:
    print(t, json.dumps(out[t]['tabs']))
    for r in out[t]['rows']: print('  ', json.dumps(r))
    print('  info', out[t]['info_title'], out[t]['info_desc'])
