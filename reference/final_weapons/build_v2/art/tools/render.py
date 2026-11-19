"""Rasterize the FinalWeapons / FiringRangeUI vector layers (SVGs from Figma) to transparent 2x PNGs with headless Chrome.
download_assets' own PNG exports are flattened on the page colour (#1E1E1E), so the vectors go through here instead.
Run from build_v2/art: python3 tools/render.py"""
import re, os, subprocess, math, json, shutil
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
SVG, OUT, HTML = os.path.join(ROOT,'svg'), os.path.join(ROOT,'png'), os.path.join(ROOT,'html')
os.makedirs(OUT, exist_ok=True); os.makedirs(HTML, exist_ok=True)
CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
PROFILE = '/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/5b5b55a3-fd80-4439-a31b-5f1a5fb39177/scratchpad/chrome_wf2'
def load(n): return open(os.path.join(SVG, n + '.svg')).read()
def white_fill(s): return re.sub(r'fill="#[0-9A-Fa-f]{6}"', 'fill="white"', s)
def no_stroke(s): return re.sub(r' stroke="[^"]*"| stroke-width="[^"]*"', '', s)
def no_filter(s): return re.sub(r' filter="url\(#[^)]*\)"', '', s)
jobs = {
 'rest_plate': white_fill(load('rest_plate')),
 'rest_face': white_fill(no_filter(load('rest_face'))),
 'rest_shade': load('rest_shade'),
 'sel_edge': re.sub(r'fill="#[0-9A-Fa-f]{6}"','fill="white"', load('sel_plate')),
 'sel_plate': no_stroke(white_fill(load('sel_plate'))),
 'sel_stroke': re.sub(r'fill="#[0-9A-Fa-f]{6}"','fill="none"', load('sel_plate')),
 'sel_face': white_fill(no_filter(load('sel_face'))),
 'sel_shade': load('sel_shade'),
 'lock_shade': load('lock_shade'),
 'lock_icon': load('lock_icon').replace(' opacity="0.17"',''),
 'panel225': white_fill(load('panel225')),
 'panel144': white_fill(load('panel144')),
}
info = {}
for name, svg in jobs.items():
    w = float(re.search(r' width="([\d.]+)"', svg).group(1)); h = float(re.search(r' height="([\d.]+)"', svg).group(1))
    W, H = math.ceil(w - 1e-6), math.ceil(h - 1e-6)
    vb = f'0 0 {W} {H}'
    svg2 = re.sub(r' width="[\d.]+" height="[\d.]+" viewBox="[^"]*"', f' width="{W}" height="{H}" viewBox="{vb}"', svg, count=1)
    page = f'<!doctype html><html><body style="margin:0;background:transparent">{svg2}</body></html>'
    p = os.path.join(HTML, name + '.html'); open(p,'w').write(page)
    png = os.path.join(OUT, name + '.png')
    if os.path.exists(png): os.remove(png)
    subprocess.run([CHROME,'--headless=new','--disable-gpu','--hide-scrollbars','--no-first-run','--no-default-browser-check',
        f'--user-data-dir={PROFILE}','--force-device-scale-factor=2','--default-background-color=00000000',
        f'--window-size={W},{H+86}',f'--screenshot={png}','file://'+p], check=False, capture_output=True, timeout=120)
    info[name] = dict(svgW=w, svgH=h, W=W, H=H, ok=os.path.exists(png))
    print(name, info[name])
json.dump(info, open(os.path.join(ROOT,'render_info.json'),'w'), indent=1)
