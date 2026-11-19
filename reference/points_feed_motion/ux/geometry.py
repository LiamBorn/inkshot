"""UX check geometry for CombatTextScreen.PointsFeed (2026-10-11).

Rects measured in Studio (Edit, 1919x1080 viewport, template clones) are in design px (1920x1080).
"Now" = the live template; "New" = the plan (0.72 size; PC/pad below the crosshair line, touch at today's spot).
Prints the numbers used in PLAN.md section 4.
"""
from PIL import Image
import json, math, os, sys

W, H = 1920, 1080
RATIO = 2.5291  # PointsFeed UIAspectRatioConstraint (FitWithinMaxSize, Width)

def rect(x0, x1, y0, y1):
    return dict(x0=x0, x1=x1, y0=y0, y1=y1)

def area(r):
    return max(0, r['x1'] - r['x0']) * max(0, r['y1'] - r['y0'])

def inter(a, b):
    return rect(max(a['x0'], b['x0']), min(a['x1'], b['x1']), max(a['y0'], b['y0']), min(a['y1'], b['y1']))

def overlaps(a, b):
    return a['x0'] < b['x1'] and b['x0'] < a['x1'] and a['y0'] < b['y1'] and b['y0'] < a['y1']

# HUD parts near the feed (Studio measure, 2026-10-11)
HUD = {
    'Crosshair box': rect(860, 1059, 440, 640),
    'Reticle': rect(924, 995, 504, 576),
    'Ammo gauge': rect(999, 1020, 474, 574),
    'RELOADING label': rect(900, 1019, 624, 656),
    'Incoming-shot arrow': rect(843, 1061, 580, 652),
    'Kill feed (5 pills)': rect(1507, 1887, 96, 478),
    'Lobby L': rect(1717, 1885, 442, 488),
    'Settings K': rect(1717, 1885, 502, 548),
    'Inspect V': rect(1729, 1885, 562, 608),
    'Gun list': rect(1563, 1883, 657, 975),
    'Abilities': rect(688, 1231, 892, 1066),
    'Special prompt': rect(745, 1175, 828, 884),
    'Key bar': rect(1383, 1882, 989, 1039),
    'Kill banner / call-out': rect(667, 1252, 285, 452),
}

# template proportions of the feed's parts (fractions of the feed box)
PARTS = {
    'KillRow': (0.0, 1.0, 0.0, 0.4762),
    'BonusRow1': (0.0, 0.5774, 0.4762, 0.6931),
    'BonusRow2': (0.0, 0.6527, 0.7830, 1.0),
}

MAXRIGHT = {'KillRow': 1.2, 'BonusRow1': 1.2, 'BonusRow2': 1.0}

def row_reaches(f):
    w = f['x1'] - f['x0']; h = f['y1'] - f['y0']
    out = []
    for name, (fx0, fx1, fy0, fy1) in PARTS.items():
        out.append(rect(f['x0'] + fx0 * w, f['x0'] + MAXRIGHT[name] * w, f['y0'] + fy0 * h, f['y0'] + fy1 * h))
    return out

def feed(left, top, k=1.0):
    w, h = 478 * k, 189 * k
    return rect(left, left + w, top, top + h)

now = feed(1079, 490)
new = feed(1100, 596, 0.72)
screen = rect(0, W, 0, H)
aim_line = rect(480, 1440, 500, 580)       # targets' band: crosshair line +-40 px across the middle half
centre = rect(576, 1344, 324, 756)         # centre 40 % x 40 %
right_of_cross = rect(960, 1440, 500, 580)

# splash art fill (how much of its box is ink)
art = Image.open(sys.argv[1]).convert('RGBA') if len(sys.argv) > 1 else None
fill = None
if art is not None:
    a = art.getchannel('A')
    px = list(a.getdata())
    fill = sum(1 for v in px if v > 128) / len(px)

out = {}
for name, f, k in (('Now', now, 1.0), ('New', new, 0.72)):
    w = f['x1'] - f['x0']; h = f['y1'] - f['y0']
    reaches = row_reaches(f)
    reach = rect(f['x0'], max(r['x1'] for r in reaches), f['y0'], f['y1'])
    kill = rect(f['x0'], f['x1'], f['y0'], f['y0'] + 0.4762 * h)
    clear = {n: any(overlaps(rr, r) for rr in reaches) for n, r in HUD.items()}
    gaps = {}
    for n, r in HUD.items():
        best = 1e9
        for rr in reaches:
            dx = max(r['x0'] - rr['x1'], rr['x0'] - r['x1'], 0)
            dy = max(r['y0'] - rr['y1'], rr['y0'] - r['y1'], 0)
            best = min(best, math.hypot(dx, dy))
        gaps[n] = round(best, 1)
    o = dict(
        box=[round(v, 1) for v in (f['x0'], f['x1'], f['y0'], f['y1'])],
        size=[round(w, 1), round(h, 1)],
        screen_pct=round(100 * area(f) / area(screen), 2),
        reach_pct=round(100 * area(reach) / area(screen), 2),
        kill_line_pct=round(100 * area(kill) / area(screen), 2),
        splash_ink_px=round(area(kill) * 1.0063 * 1.0222 * (fill or 0)),
        text_px=round(39.3 * k * 0.9585, 1),
        left_of_crosshair_px=round(f['x0'] - 960, 1),
        top_vs_crosshair_line_px=round(f['y0'] - 540, 1),
        aim_line_cover_pct=round(100 * sum(area(inter(rr, right_of_cross)) for rr in reaches) / area(right_of_cross), 1),
        centre_cover_pct=round(100 * sum(area(inter(rr, centre)) for rr in reaches) / area(centre), 1),
        overlaps=[n for n, v in clear.items() if v],
        nearest=sorted(gaps.items(), key=lambda kv: kv[1])[:5],
    )
    out[name] = o

# phones / tablets: the feed box in pixels (Screen is full-size; the aspect constraint limits the long side)
def device_rect(cx_s, cy_s, sw_s, sh_s, dw, dh):
    w, h = sw_s * dw, sh_s * dh
    if w / h > RATIO:
        w = h * RATIO
    else:
        h = w / RATIO
    cx, cy = cx_s * dw, cy_s * dh
    return rect(cx - w / 2, cx + w / 2, cy - h / 2, cy + h / 2)

def scale_of(f):
    w = f['x1'] - f['x0']; h = f['y1'] - f['y0']
    return ((f['x0'] + w / 2) / W, (f['y0'] + h / 2) / H, w / W, h / H)

touch_new = feed(1079, 490, 0.72)  # touch keeps today's top-left
devices = {'Phone 844x390': (844, 390, 0.513), 'Phone 667x375': (667, 375, None), 'Tablet 1024x768': (1024, 768, None)}
BUTTONS = {  # TouchConfig: anchor (1,1), offset, size (design units)
    'Fire': (-266, -120, 180), 'Squid': (-441, -95, 130), 'Jump': (-91, -95, 130),
    'Grenade': (-441, -245, 116), 'Special': (-91, -245, 116), 'Reload': (-200, -272, 84), 'Zoom': (-330, -272, 84),
}
phones = {}
for dname, (dw, dh, unit) in devices.items():
    row = {}
    for name, f in (('Now', now), ('New (PC spot)', new), ('New (touch spot)', touch_new)):
        r = device_rect(*scale_of(f), dw, dh)
        hits = []
        if unit is not None:
            for b, (ox, oy, size) in BUTTONS.items():
                cx, cy, rad = dw + ox * unit, dh + oy * unit, size / 2 * unit
                best = 1e9
                for reach in row_reaches(r):  # circle vs each row's reach
                    nx = min(max(cx, reach['x0']), reach['x1']); ny = min(max(cy, reach['y0']), reach['y1'])
                    best = min(best, math.hypot(cx - nx, cy - ny) - rad)
                hits.append((b, round(best, 1)))
        row[name] = dict(
            box=[round(v, 1) for v in (r['x0'], r['x1'], r['y0'], r['y1'])],
            screen_pct=round(100 * area(r) / (dw * dh), 2),
            height_pct=round(100 * (r['y1'] - r['y0']) / dh, 1),
            touch_clearance=sorted(hits, key=lambda kv: kv[1])[:3],
        )
    phones[dname] = row
out['devices'] = phones
out['splash_fill'] = round(fill, 3) if fill else None
print(json.dumps(out, indent=1))
