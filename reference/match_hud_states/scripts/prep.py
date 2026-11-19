# Build the Reference crops and the "Game View (Preview Only)" backgrounds for the 3 boards.
# Run with: python3 -I prep.py <ref dir> <out dir> [flash params json]
import sys, json, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image, ImageFilter
import numpy as np
from scipy import ndimage
from img import inpaint
from boxes import REF1, REF2, REF3
from streak_lines import STREAKS
from PIL import ImageDraw

refdir, outdir = sys.argv[1], sys.argv[2]
FL = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
CURSORS = {1: [], 2: [(1735, 680, 1770, 720)], 3: [(1055, 640, 1085, 680), (1372, 998, 1400, 1035)]}

def flash_alpha(W=1920, H=1080, p=None):
    p = p or FL
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    if 'radial' in p:  # elliptical vignette: r = 1 at the edge middles, 1.414 in the corners
        A, r0, pw = p['radial']
        r = np.sqrt(((xx + 0.5 - W / 2) / (W / 2)) ** 2 + ((yy + 0.5 - H / 2) / (H / 2)) ** 2)
        return A * np.clip((r - r0) / (np.sqrt(2) - r0), 0, 1) ** pw
    keep = np.ones((H, W))
    for e, d in (('L', xx), ('R', W - 1 - xx), ('T', yy), ('B', H - 1 - yy)):
        A, Wd, pw = p[e]
        a = A * np.clip(1 - d / Wd, 0, 1) ** pw
        keep *= (1 - a)
    return 1 - keep

def build(n, fname, boxes):
    im = Image.open(os.path.join(refdir, fname)).convert('RGB')
    gv = im.crop((0, 137, 2000, 1189))
    gv.resize((1920, 1010), Image.LANCZOS).save(os.path.join(outdir, f'reference_{n}.png'))
    a = np.asarray(gv).astype(float)
    m = np.zeros(a.shape[:2], bool)
    for (x0, y0, x1, y1) in list(boxes.values()) + CURSORS[n]:
        m[max(0, y0 - 137):max(0, y1 - 137), x0:x1] = True
    if n == 2:
        st = np.asarray(Image.open(os.path.join(outdir, 'streak_mask_2.png'))) > 0
        lm = Image.new('L', (2000, 1052), 0); dr = ImageDraw.Draw(lm)
        for (x0, y0, x1, y1, w) in STREAKS:
            dr.line([(x0, y0), (x1, y1)], fill=255, width=int(w * 3) + 14)
        mn = a.min(2); th = mn - ndimage.median_filter(mn, size=31)
        hud = np.zeros_like(m)
        for (x0, y0, x1, y1) in boxes.values():
            hud[max(0, y0 - 137 - 20):max(0, y1 - 137 + 20), max(0, x0 - 20):x1 + 20] = True
        faint = ndimage.binary_opening(th > 14, iterations=1) & ~hud & ndimage.binary_dilation(np.asarray(lm) > 0, iterations=25)
        m |= ndimage.binary_dilation(st | faint, iterations=8) | (np.asarray(lm) > 0)
    f = inpaint(a, m, it=200, k=2)
    big = np.asarray(Image.fromarray(np.clip(f, 0, 255).astype(np.uint8)).resize((1920, 1080), Image.LANCZOS)).astype(float)
    if n == 2 and FL:
        al = np.minimum(flash_alpha(), FL.get('cap', 0.85))[..., None]
        G = np.array(FL['G'], float)
        big = np.clip((big - al * G) / (1 - al), 0, 255)
    out = Image.fromarray(big.astype(np.uint8)).filter(ImageFilter.GaussianBlur(5))
    out.save(os.path.join(outdir, f'game_view_{n}.png'))
    return out

if __name__ == '__main__':
    which = [int(x) for x in os.environ.get('ONLY', '1,2,3').split(',')]
    for n, fname, b in ((1, 'ref_1_playing_hit.webp', REF1), (2, 'ref_2_round_won_flash.webp', REF2), (3, 'ref_3_achievement_quest.webp', REF3)):
        if n in which:
            build(n, fname, b); print('built', n)
