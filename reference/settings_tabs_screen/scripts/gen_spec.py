# Geometry spec for the five SETTINGS boards (board px, relative to each board's top-left) -> work/spec_<tab>.json
# Mapping: X = 0.96*x, Y = 0.96*(y-161) + 35  (frame 2000x1301, game view y 161..1212 as a centred 1920x1009 band).
# Run: python3 -I scripts/gen_spec.py
import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
S = 0.96
def P(x, y): return [round(x*S, 2), round((y-161)*S+35, 2)]
def B(b): return P(b[0], b[1]) + P(b[2], b[3])
TB = json.load(open('work/text_boxes.json'))
TABS = ['1_general', '2_visuals', '3_keybinds', '4_crosshair', '5_audio']
A = {t: np.asarray(Image.open(f'ref_{t}.webp').convert('RGB')).astype(float) for t in TABS}
# ---- colours
C = dict(face='#353545', rim='#4A495E', track='#22202C', cyan='#02C3FE', cyanEnd='#A6F2FF', white='#FEFEFD',
         glyph='#020414', pill='#00051A', greenA='#04F3AE', greenB='#0AEC5D', pink='#F5017C', caption='#9C9BA6',
         desc='#B9B6BD', navyText='#040A51', ddText='#040519', valueText='#060707', panel='#00051B')
# ---- shapes relative to the rim top R (frame px)
def row_shapes(R, h):
    rim = [[519, R], [1046.5, R], [1034.5, R+h], [524.5, R+h]]
    face = [[515.3, R-3.5], [1050.7, R-3.5], [1038.2, R+h+3.5], [521, R+h+3.5]]
    return face, rim
def slider(R, fillEnd):
    topY = lambda x: R+72-7*(x-583)/392.5
    return dict(
        minus=[[538.5, R+68], [574, R+65.5], [571.5, R+96.5], [542, R+96]],
        minusGlyph=[550.5, R+79.2, 562.5, R+85.6],
        track=[[583, R+72], [975.5, R+65], [973.75, R+95.5], [586.25, R+95.5]],
        fill=[[583, R+72], [fillEnd, topY(fillEnd)], [fillEnd-1.75, R+95.5], [586.25, R+95.5]],
        plus=[[984.25, R+68], [1019.5, R+65.25], [1017, R+96.5], [987.5, R+96]],
        plusC=[1002.6, R+82.6], value=[[909.25, R+12.25], [1019.5, R+9], [1016.25, R+52.5], [905, R+53.5]])
def toggle(R, on):
    d = dict(pill=[[920.75, R+18], [1035, R+9.25], [1032.5, R+58.5], [928, R+58.5]])
    if on: d['knob'] = [[984.25, R+18.5], [1029.25, R+15], [1023.75, R+53.5], [980, R+53.5]]
    else:  d['knob'] = [[927, R+22.5], [973, R+18.5], [976.75, R+53.75], [932.5, R+53.75]]
    return d
def dropdown(R): return dict(box=[[872.5, R+15], [1020, R+11.75], [1017.5, R+56.75], [867.5, R+56.75]],
                             tri=[[989, R+25.5], [1009, R+25.5], [999, R+42]])
def swatch(R): return [[943.75, R+14.25], [1008.25, R+14.25], [999.5, R+56], [934.25, R+56]]
def tp(pts): return [P(x, y) for x, y in pts]
# ---- description line boxes (grey text rows in the info panel)
def desc_lines(t, box):
    x0, y0, x1, y1 = box
    s = A[t][y0:y1, x0:x1]; v = s.mean(2); sat = s.max(2)-s.min(2)
    m = (v > 140) & (v < 225) & (sat < 30)
    rows = m.sum(1) > 0
    lab, k = ndi.label(rows)
    lines = []
    for i in range(1, k+1):
        ys = np.nonzero(lab == i)[0]
        if len(ys) < 5: continue
        sub = m[ys.min():ys.max()+1]; xs = np.nonzero(sub.sum(0))[0]
        lines.append([int(x0+xs.min()), int(y0+ys.min()), int(x0+xs.max()+1), int(y0+ys.max()+1)])
    return lines
# ---- content
ROWS = {
 '1_general': [
   (357, 106, 'slider', 'FIELD OF VIEW', 'ADJUST THE FIELD OF VIEW', dict(value='85.0', fill=703)),
   (481, 106, 'slider', 'CONTROLLER SENSITIVITY', 'ADJUSTS SENSITIVITY ON CONTROLLER', dict(value='1.2', fill=812)),
   (606, 105, 'slider', 'CONTROLLER DEADZONE', 'ADJUSTS THE DEADZONE FOR CONTROLLER', dict(value='0.1', fill=628)),
   (731, 68, 'toggle', 'AUTO FIRE', 'AUTOMATICALLY FIRE WHEN AIMING AT ENEMIES', dict(on=True)),
   (818, 69, 'toggle', 'SCROLL WHEEL EQUIP', 'SCROLL UP OR DOWN TO EQUIP ITEMS', dict(on=True)),
   (906, 69, 'toggle', 'TOGGLE MATCH INFO', 'PRESS ONCE TO OPEN OR CLOSE MATCH INFO', dict(on=False, hover=True)),
   (994, 68, 'dropdown', 'SAFE AREA', 'CHOOSE WHEN UI STAYS INSIDE THE SCREEN SAFE AREA', dict(value='CONTROLLER', clip=True))],
 '2_visuals': [
   (384, 68, 'toggle', 'SHADOWS', 'ENABLE OR DISABLE SHADOWS IN THE GAME.', dict(on=True)),
   (472, 68, 'toggle', 'REDUCED VIGNETTES', 'REDUCE THE STRENGTH OF VIGNETTE EFFECTS', dict(on=False)),
   (560, 68, 'toggle', 'SHOW DEATH EFFECTS', 'SHOW DEATH EFFECTS WHEN PLAYERS DIE', dict(on=True)),
   (647, 69, 'dropdown', 'PREFERRED TEAM COLOR', 'CHOOSE THE COLOR USED FOR YOUR TEAM', dict(value='DYNAMIC')),
   (735, 68, 'toggle', 'SHOW NAMETAGS', 'ENABLE OR DISABLE OTHER PLAYER NAMETAGS IN THE GAME.', dict(on=True)),
   (823, 68, 'toggle', 'SHOW VERIFIED BADGE', 'ENABLE OR DISABLE YOUR VERIFIED BADGE.', dict(on=True)),
   (910, 69, 'dropdown', 'DAMAGE MARKER TYPE', 'CHOOSE YOUR DAMAGE NUMBER STYLE.', dict(value='STATIC'))],
 '3_keybinds': [
   (384, 69, 'key', 'AIM DOWN SIGHTS', None, dict(keys=[])), (472, 68, 'key', 'JUMP', None, dict(keys=[])),
   (560, 68, 'key', 'USE ITEM', None, dict(keys=[])), (647, 68, 'key', 'INSPECT ITEM', None, dict(keys=['V'])),
   (735, 68, 'key', 'RELOAD', None, dict(keys=['R'])), (823, 68, 'key', 'SLIDE', None, dict(keys=['C', 'CTR'])),
   (910, 69, 'key', 'SLOT 1', None, dict(keys=['1'])), (998, 68, 'key', 'SLOT 2', None, dict(keys=['2']))],
 '4_crosshair': [
   (384, 68, 'swatch', 'COLOR', None, dict()),
   (472, 68, 'toggle', 'OVERRIDE SPECIAL', 'ENABLE OR DISABLE THE OVERRIDE OF SPECIAL CROSSHAIRS.', dict(on=False))],
 '5_audio': [
   (384, 105, 'slider', 'MASTER VOLUME', 'ADJUST THE VOLUME OF ALL SOUNDS', dict(value='100.0%', fill=975.5)),
   (509, 105, 'slider', 'MUSIC VOLUME', 'ADJUST THE VOLUME OF MUSIC', dict(value='100.0%', fill=975.5)),
   (634, 104, 'slider', 'SOUND EFFECTS VOLUME', 'ADJUST THE VOLUME OF SOUND EFFECTS', dict(value='100.0%', fill=975.5)),
   (758, 68, 'toggle', 'VISUALIZE SOUND EFFECTS', 'SHOW INDICATORS FOR NEARBY ENEMY SOUNDS', dict(on=False))],
}
INFO = {
 '1_general': ('TOGGLE MATCH INFO', 'When enabled, pressing the Match\nInfo bind toggles the screen. When\ndisabled, hold the bind to keep it\nopen.', 426.5),
 '2_visuals': ('SHOW VERIFIED BADGE', 'Toggle the visibility of your\nverification badge.', 426.5),
 '3_keybinds': ('JUMP', 'Propel your character into the air to\nnavigate obstacles or dodge attacks.', 426.5),
 '4_crosshair': ('OVERRIDE SPECIAL', 'When enabled, the special\ncrosshairs will be overridden with\nthe default one.', 643.5),
 '5_audio': ('MUSIC VOLUME', 'Change how loud the lobby music\nand other songs are', 426.5),
}
TABNAMES = ['GENERAL', 'VISUALS', 'KEYBINDS', 'CROSSHAIR', 'AUDIO']
TABQ = []
for i in range(5):
    dx = 215*i
    if i < 4: q = [[471.7+dx, 292.7], [677.7+dx, 292.7], [673.3+dx, 343.0], [465.7+dx, 343.0]]
    else:     q = [[1325.7, 292.7], [1537.9, 292.7], [1533.5, 343.0], [1319.7, 343.0]]
    TABQ.append(q)
TABLAB = [[507, 306, 638, 330], [727, 306, 848, 330], [929, 306, 1076, 330], [1135, 306, 1299, 330], [1386, 307, 1478, 330]]
for ti, t in enumerate(TABS):
    spec = dict(tab=t, active=ti, colors=C)
    spec['tabs'] = [dict(name=TABNAMES[i], quad=tp(TABQ[i]), label=B(TABLAB[i])) for i in range(5)]
    spec['close'] = tp([[1578, 229], [1662.4, 231.4], [1659, 304], [1579.4, 306]])
    spec['leftPanel'] = B([504, 362, 1062, 1083]); spec['divider'] = B([1063, 362, 1071, 1083]); spec['rightPanel'] = B([1071, 362, 1491, 1083])
    spec['listClip'] = B([504, 362, 1054, 1083])
    thumb = {'1_general': [1054, 396, 1062, 1072], '3_keybinds': [1054, 370, 1062, 718]}.get(t)
    spec['thumb'] = B(thumb) if thumb else None
    rows = []
    tb = TB[t]['rows']
    for ri, (R, h, typ, title, cap, opt) in enumerate(ROWS[t]):
        face, rim = row_shapes(R, h)
        r = dict(type=typ, title=title, caption=cap, face=tp(face), rim=tp(rim), opt=opt)
        m = tb[ri]
        tbox = m['title']
        if t == '1_general' and ri == 6: tbox = [535, 1007, 680, 1029]
        r['titleBox'] = B(tbox)
        if cap:
            cbox = m.get('caption')
            if t == '1_general' and ri == 6: cbox = [535, 1040, 852, 1049]
            r['captionBox'] = B(cbox)
        if typ == 'slider':
            s = slider(R, opt['fill'])
            r['slider'] = {k: (tp(v) if isinstance(v[0], list) else (B(v) if len(v) == 4 else P(*v))) for k, v in s.items()}
            r['valueBox'] = B(m['value'])
        if typ == 'toggle':
            r['toggle'] = {k: tp(v) for k, v in toggle(R, opt['on']).items()}
            if opt.get('hover'):
                r['hover'] = tp([[510.5, 898], [1053.2, 898], [1044.2, 985.5], [514.5, 985.5]])
        if typ == 'dropdown':
            d = dropdown(R); r['dropdown'] = {k: tp(v) for k, v in d.items()}
            r['ddTextBox'] = B(m['dd_text'])
            r['ddClip'] = B([876, R+16, 983, R+55]) if opt.get('clip') else None
        if typ == 'key':
            r['keyBoxes'] = [B(m['key1'])] if m.get('key1') else []
            if m.get('key2'): r['keyBoxes'].append(B(m['key2']))
            r['trash'] = B([976.7, R+19.3, 1004.3, R+49.3])
        if typ == 'swatch':
            r['swatch'] = tp(swatch(R))
        rows.append(r)
    spec['rows'] = rows
    it, desc, uy = INFO[t]
    spec['infoTitle'] = it; spec['infoTitleBox'] = B(TB[t]['info_title'])
    spec['underline'] = B([1091, uy-1.5, 1473, uy+1.5])
    dbox = [1085, 436, 1485, 560] if t != '4_crosshair' else [1085, 650, 1485, 760]
    lines = desc_lines(t, dbox)
    spec['desc'] = desc; spec['descLines'] = [B(l) for l in lines]
    if t == '4_crosshair':
        spec['preview'] = B([1113.5, 391.5, 1449, 565]); spec['previewCenter'] = P(1281.5, 478.5)
    json.dump(spec, open(f'work/spec_{t}.json', 'w'))
    print(t, 'rows', len(rows), 'desc lines', lines)
