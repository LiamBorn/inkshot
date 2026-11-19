# (2026-11-12, Missions Panel build) the panel's pictures at 2x: the Figma exports (preview/art/missions) + made here:
# ring_sprite (101 frames, 0..100 %, 64 px each, 11 x 10 grid), disc (the ring's dark disc + its shadow), arrow_shape
# (your [Arrow] 2079:337, white, centred on the path's centre), arrow_blur (its shadow, blurred, centred the same way).
import shutil, math
from PIL import Image, ImageDraw, ImageFilter
SRC = '../../preview/art/missions/'
OUT = 'art/'
for f in ['backing', 'daily_header', 'weekly_header', 'stripe_daily', 'check_daily', 'stripe_weekly', 'check_weekly', 'viewall_bar']:
    shutil.copy(SRC + f + '.png', OUT + f + '.png')
SS = 8  # supersampling
# ---- ring sprite: annulus outer 30 / inner 23.4 px (2x of 15 / 11.7), from the top clockwise
F, COLS, ROWS = 64, 11, 10
sheet = Image.new('RGBA', (F * COLS, F * ROWS), (0, 0, 0, 0))
for i in range(101):
    p = i / 100
    big = Image.new('L', (F * SS, F * SS), 0)
    if p > 0:
        d = ImageDraw.Draw(big)
        c = F * SS / 2
        ro, ri = 30 * SS, 30 * 0.78 * SS
        if p >= 1:
            d.ellipse([c - ro, c - ro, c + ro, c + ro], fill=255)
        else:
            d.pieslice([c - ro, c - ro, c + ro, c + ro], -90, -90 + 360 * p, fill=255)
        d.ellipse([c - ri, c - ri, c + ri, c + ri], fill=0)
    a = big.resize((F, F), Image.LANCZOS)
    tile = Image.new('RGBA', (F, F), (255, 255, 255, 0)); tile.putalpha(a)
    sheet.paste(tile, ((i % COLS) * F, (i // COLS) * F))
sheet.save(OUT + 'ring_sprite.png')
# ---- disc: #18191B circle d 60 px + shadow (0, 3 px, blur 3 px, 45 %), centred in 76 x 76
D = 76
sh = Image.new('L', (D * SS, D * SS), 0); ImageDraw.Draw(sh).ellipse([(D / 2 - 30) * SS, (D / 2 - 30 + 3) * SS, (D / 2 + 30) * SS, (D / 2 + 30 + 3) * SS], fill=int(255 * 0.45))
sh = sh.resize((D, D), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.5))
disc = Image.new('RGBA', (D, D), (0, 0, 0, 0)); disc.putalpha(sh)
cm = Image.new('L', (D * SS, D * SS), 0); ImageDraw.Draw(cm).ellipse([(D / 2 - 30) * SS, (D / 2 - 30) * SS, (D / 2 + 30) * SS, (D / 2 + 30) * SS], fill=255)
cm = cm.resize((D, D), Image.LANCZOS)
body = Image.new('RGBA', (D, D), (0x18, 0x19, 0x1B, 0)); body.putalpha(cm)
disc.alpha_composite(body)
disc.save(OUT + 'disc.png')
# ---- arrow: the SVG path (a white rounded ▶) flattened; the canvas is centred on the path's centre (17.14, 17.3)
def cubic(p0, p1, p2, p3, n=24):
    return [tuple((1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * b + 3 * (1 - t) * t ** 2 * c + t ** 3 * e for a, b, c, e in zip(p0, p1, p2, p3)) for t in [k / n for k in range(1, n + 1)]]
pts = [(6.70127, 6.46682)]
pts += cubic((6.70127, 6.46682), (6.70127, 3.91357), (9.6075, 2.44773), (11.6608, 3.96536))
pts += [(26.3169, 14.7982)]
pts += cubic((26.3169, 14.7982), (27.9992, 16.0416), (27.9992, 18.5577), (26.3169, 19.8011))
pts += [(11.6608, 30.6339)]
pts += cubic((11.6608, 30.6339), (9.60749, 32.1516), (6.70127, 30.6857), (6.70127, 28.1325))
CX, CY = 17.14, 17.30
def shape(box, scale=2):
    W = box * scale
    big = Image.new('L', (W * SS, W * SS), 0)
    q = [((x - CX) * scale * SS + W * SS / 2, (y - CY) * scale * SS + W * SS / 2) for x, y in pts]
    ImageDraw.Draw(big).polygon(q, fill=255)
    return big.resize((W, W), Image.LANCZOS)
a = shape(34)
img = Image.new('RGBA', a.size, (255, 255, 255, 0)); img.putalpha(a); img.save(OUT + 'arrow_shape.png')
b = shape(50).filter(ImageFilter.GaussianBlur(3.35 * 2 / 2))
img = Image.new('RGBA', b.size, (255, 255, 255, 0)); img.putalpha(b); img.save(OUT + 'arrow_blur.png')
for f in ['ring_sprite', 'disc', 'arrow_shape', 'arrow_blur']:
    print(f, Image.open(OUT + f + '.png').size)
