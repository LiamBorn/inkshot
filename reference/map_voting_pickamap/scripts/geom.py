# Source-frame measurements -> 1920x1080 board coordinates (anchor-aware), written to work/geom.json
import json
S = 0.96
def T(x, y): return [round(x * S, 2), round((y - 137) * S, 2)]            # top-anchored HUD
def C(x, y): return [round(x * S, 2), round((y - 137) * S + 35, 2)]       # centred content
def Bm(x, y): return [round(x * S, 2), round(1080 - (1189 - y) * S, 2)]   # bottom-anchored
def box(f, x0, y0, x1, y1): a = f(x0, y0); b = f(x1, y1); return a + b
def poly(f, pts): return [f(x, y) for x, y in pts]
g = {}
# Roblox core top bar
g['rbx_circle'] = box(T, 17, 150, 62, 194)
g['rbx_pill'] = box(T, 71, 150, 170, 194)
g['menu_lines'] = [box(T, 87, yy - 1.25, 110, yy + 1.25) for yy in (166.3, 172, 177.7)]
g['chat_icon'] = box(T, 133, 164.5, 156, 183)
g['badge'] = [*T(153.8, 167.5), round(8.6 * S, 2)]
# Tutorial progress
g['tut_text'] = box(T, 86, 183, 284, 264)
cx = [99, 209.5, 320, 432]
g['steps'] = [[*T(x, 322), round(31 * S, 2)] for x in cx]
g['ring_w'] = round(6.5 * S, 2)
g['connectors'] = [box(T, a, 314, b, 330.5) for a, b in ((128, 181), (238, 292), (349, 404))]
g['check1'] = poly(T, [(126.12,280.88),(127.62,282.38),(129.62,290.12),(131.12,298.12),(130.62,300.62),(105.12,327.88),(98.62,333.88),(97.62,334.38),(96.38,333.88),(85.62,322.88),(82.38,320.62),(77.38,315.62),(77.62,312.88),(84.38,306.88),(86.12,305.88),(88.38,305.62),(89.88,306.38),(96.38,315.12),(98.62,315.38),(111.88,298.62),(123.38,282.38),(125.88,281.12)])
g['check2'] = poly(T, [(237.12,280.62),(238.62,280.88),(239.62,282.88),(242.38,296.62),(242.38,299.62),(241.62,301.38),(211.62,333.12),(210.12,333.88),(207.88,333.62),(201.38,327.88),(189.38,315.62),(189.12,313.38),(189.62,312.38),(196.38,306.88),(199.38,305.62),(202.88,308.38),(208.62,315.62),(209.88,315.62),(212.12,313.62),(223.12,299.12),(234.38,283.12),(236.88,280.88)])
g['step3_text'] = box(T, 308, 300, 335, 339)
# Match bar (top centre)
s = 32 / 71
def edge(d, y, side): return (1000 - d - s * (y - 220)) if side < 0 else (1000 + d + s * (y - 220))
segs = []
for side in (-1, 1):
    for k, (a, b) in enumerate(((75.5, 128.7), (140.5, 193.7), (205.5, 258.7))):
        y0, y1 = 181.5, 257.5
        pts = [(edge(a, y0, side), y0), (edge(b, y0, side), y0), (edge(b, y1, side), y1), (edge(a, y1, side), y1)]
        segs.append({'name': f"Slot {'L' if side < 0 else 'R'}{k + 1}", 'pts': poly(T, pts), 'op': 0.45})
    y0, y1 = 177.5, 261.5; xe = 666 if side < 0 else 1334
    pts = [(edge(270.5, y0, side), y0), (xe, y0), (xe, y1), (edge(270.5, y1, side), y1)]
    segs.append({'name': f"Slot {'L' if side < 0 else 'R'}4 (end)", 'pts': poly(T, pts), 'op': 0.45})
y0, y1 = 177.5, 261.5
segs.append({'name': 'Centre Slot', 'pts': poly(T, [(edge(63.7, y0, -1), y0), (edge(63.7, y0, 1), y0), (edge(63.7, y1, 1), y1), (edge(63.7, y1, -1), y1)]), 'op': 0.66})
g['segs'] = segs
g['red_end'] = box(T, 653, 177.5, 665.5, 262)
g['blue_end'] = box(T, 1334.5, 177.5, 1347, 262)
g['red_sq'] = box(T, 655, 274.5, 715, 323)
g['blue_sq'] = box(T, 1288.5, 275.5, 1347.5, 322)
g['hp_l'] = box(T, 653, 324, 716.5, 337.5)
g['hp_r'] = box(T, 1286, 324, 1349.5, 337.5)
g['timer'] = box(T, 945, 276, 1069, 323)
# Title (centred)
g['title'] = box(C, 774, 367, 1231, 434)
g['underline'] = poly(C, [(679, 469), (1327, 465), (1324, 471), (689, 488)])
# Cards (centred)
g['city_out'] = poly(C, [(329,504),(782,504),(778,821),(334,822)])
g['city_in'] = poly(C, [(352,528),(760,524),(769,781),(343,801)])
g['city_pic_box'] = box(C, 343, 524, 770, 802)
g['cab_out'] = poly(C, [(792,518),(1209,517),(1205,808),(795,807)])
g['cab_in'] = poly(C, [(811,537),(1190,532),(1199,772),(802,791)])
g['cab_pic_box'] = box(C, 802, 532, 1200, 792)
g['car_out'] = poly(C, [(1237,517),(1655,515),(1651,809),(1240,809)])
g['car_in'] = poly(C, [(1257,538),(1633,534),(1642,771),(1249,789)])
g['name_city'] = box(C, 356, 752, 453, 787)
g['name_cab'] = box(C, 816, 745, 964, 777)
g['name_car'] = box(C, 1261, 745, 1398, 777)
g['vote'] = poly(C, [(502,580),(607,582),(606,680),(501,682)])
# Level (top right)
g['lvl_text'] = box(T, 1721, 152, 1797, 169)
g['lvl_icon'] = box(T, 1677, 156, 1707, 194)
g['lvl_bar'] = poly(T, [(1719, 178), (1993, 173.5), (1993, 192.5), (1719, 192.5)])
# Build info (bottom)
g['build1'] = [*Bm(1997, 1144.7), round(489 * S, 2)]   # right x, top of ascenders, width
g['build2'] = [*Bm(1995, 1166), round(370 * S, 2)]
g['server'] = [*Bm(7, 1170), round(304 * S, 2)]
json.dump(g, open('work/geom.json', 'w'), separators=(',', ':'))
print(len(json.dumps(g, separators=(',', ':'))))
