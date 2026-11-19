"""(2026-11-10) The updated FinalWeapons art: Figma SVG exports (build_v3/art/dl) -> transparent 2x PNGs (headless Chrome) -> final/ (cropped,
white where the game tints it). download_assets' PNGs are flattened on the page colour, so the vectors go through Chrome instead.
Run: python3 -I tools/render3.py   (from anywhere; paths are absolute)

  tex_rest / tex_sel   "Card Texture · Sunburst" of a rest card (1916:89) and the Selected card (1916:183): sunburst + checker at 12-13 %,
                       the corner accent (band 55 % + triangle) in WHITE, 4 blurred sparkles. Tinted per rarity in game (ImageColor3).
  tab_splat_l / _r     the open tab's two splats (1926:38 / 1926:41), white.
  price_splat          the yellow price splat (page overlay 1911:240): panel + 2 border splats in WHITE (tinted #FFC25A in game), no label.
Boxes (boxes.json): tex_* in card px from the card's top-left; tab splats in px from the tab panel's top-left; price_splat in board px."""
import json, math, os, re, subprocess
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DL, HTML, PNG, FINAL = ROOT / 'dl', ROOT / 'html', ROOT / 'png', ROOT / 'final'
for d in (HTML, PNG, FINAL):
    d.mkdir(exist_ok=True)
CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
PROFILE = '/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/5b5b55a3-fd80-4439-a31b-5f1a5fb39177/scratchpad/chrome_wf3'
SCALE = 2


def load(name):
    s = (DL / (name + '.svg')).read_text()
    # the page-colour backdrop Figma adds to every export
    s, n = re.subn(r'<rect width="[\d.]+" height="[\d.]+" fill="#1E1E1E"/>\s*', '', s, count=1)
    assert n == 1, name + ': no backdrop rect'
    return s


def to_white(s, colours):
    for c in colours:
        s, n = re.subn('fill="' + c + '"', 'fill="white"', s, flags=re.I)
        assert n >= 1, c
    return s


def no_accent(s):
    s, n = re.subn(r'<g id="Corner Accent">.*?</g>\s*', '', s, count=1, flags=re.S)
    assert n == 1
    return s


def accent_only(s):
    s, n1 = re.subn(r'<rect id="(Sunburst|Checker) Texture \(ui-resources\)"[^>]*/>\s*', '', s, flags=re.S)
    s, n2 = re.subn(r'<g id="Sparkle(_\d)?" filter="[^"]*">\s*<ellipse[^>]*/>\s*</g>\s*', '', s, flags=re.S)
    assert n1 == 2 and n2 == 4, (n1, n2)
    return s


jobs = {
    'tex_rest': to_white(load('tex_rest'), ['#A9F2AE', '#B1F1B5']),
    'tex_sel': to_white(load('tex_sel'), ['#F2D4A9', '#F1D6B1']),
    # (2026-11-10, second pass) the texture untinted (its own white at 12-13 %, as in the Figma) and the accent alone (tinted per rarity)
    'tex_rest_bare': no_accent(load('tex_rest')),
    'tex_sel_bare': no_accent(load('tex_sel')),
    'acc_rest': accent_only(to_white(load('tex_rest'), ['#A9F2AE', '#B1F1B5'])),
    'acc_sel': accent_only(to_white(load('tex_sel'), ['#F2D4A9', '#F1D6B1'])),
    'tab_splat_l': load('tab_splat_l'),
    'tab_splat_r': load('tab_splat_r'),
    'price_splat': re.sub(r'<path id="Label" d="[^"]*" fill="black"/>\s*', '', to_white(load('price_splat'), ['#FFC25A'])),
}
assert 'id="Label"' not in jobs['price_splat']

info = {}
for name, svg in jobs.items():
    w = float(re.search(r' width="([\d.]+)"', svg).group(1))
    h = float(re.search(r' height="([\d.]+)"', svg).group(1))
    W, H = math.ceil(w - 1e-6), math.ceil(h - 1e-6)
    page = f'<!doctype html><html><body style="margin:0;background:transparent">{svg}</body></html>'
    p = HTML / (name + '.html')
    p.write_text(page)
    png = PNG / (name + '.png')
    if png.exists():
        png.unlink()
    subprocess.run([CHROME, '--headless=new', '--disable-gpu', '--hide-scrollbars', '--no-first-run', '--no-default-browser-check',
                    f'--user-data-dir={PROFILE}', f'--force-device-scale-factor={SCALE}', '--default-background-color=00000000',
                    f'--window-size={W},{H + 86}', f'--screenshot={png}', p.as_uri()], check=False, capture_output=True, timeout=120)
    ok = png.exists()
    info[name] = dict(W=W, H=H, ok=ok)
    print(name, info[name])

# ---- post: crop to the canvas (Chrome's window is taller), make the tinted ones pure white silhouettes, crop splats to their ink
boxes = {}
ORIGIN = {  # the SVG canvas's top-left in each box's own space (Figma absoluteBoundingBox, read 2026-11-10)
    'tex_rest': (4.773, 4.772),  # card px
    'tex_sel': (4.448, 4.6),  # card px (the Selected look's tilted face)
    'tex_rest_bare': (4.773, 4.772), 'acc_rest': (4.773, 4.772),
    'tex_sel_bare': (4.448, 4.6), 'acc_sel': (4.448, 4.6),
    'tab_splat_l': (-80.46, -38.053),  # px from the tab panel's top-left (PRIMARY 72, 218)
    'tab_splat_r': (99.001, -38.076),
    'price_splat': (853.0, 597.999),  # board px
}
for name in jobs:
    i = info[name]
    im = Image.open(PNG / (name + '.png')).convert('RGBA').crop((0, 0, i['W'] * SCALE, i['H'] * SCALE))
    a = np.array(im).astype(np.float32) / 255
    alpha = a[..., 3]
    ox, oy = ORIGIN[name]
    if name.endswith('_bare'):
        # untinted in game: keep the rendered colours (straight alpha) over the face box's canvas
        out = a.copy()
        x0, y0, x1, y1 = 0, 0, a.shape[1], a.shape[0]
    elif name.startswith('tex_') or name.startswith('acc_'):
        # keep the canvas (the card's face box); everything in it is white already: store as a white silhouette
        out = np.zeros_like(a)
        out[..., 0:3] = 1
        out[..., 3] = alpha
        x0, y0, x1, y1 = 0, 0, a.shape[1], a.shape[0]
    else:
        ys, xs = np.where(alpha > 2 / 255)
        x0, y0, x1, y1 = max(0, xs.min() - 2), max(0, ys.min() - 2), min(a.shape[1], xs.max() + 3), min(a.shape[0], ys.max() + 3)
        out = np.zeros((y1 - y0, x1 - x0, 4), np.float32)
        out[..., 0:3] = 1
        out[..., 3] = alpha[y0:y1, x0:x1]
    Image.fromarray((out * 255 + 0.5).astype(np.uint8), 'RGBA').save(FINAL / (name + '.png'))
    boxes[name] = [round(ox + x0 / SCALE, 3), round(oy + y0 / SCALE, 3), round((x1 - x0) / SCALE, 3), round((y1 - y0) / SCALE, 3)]
    print(name, 'box', boxes[name], 'px', out.shape[1], 'x', out.shape[0], 'alpha max', round(float(out[..., 3].max()), 3))
(ROOT / 'boxes.json').write_text(json.dumps(boxes, indent=1))
(ROOT / 'render_info.json').write_text(json.dumps(info, indent=1))
