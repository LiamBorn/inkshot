"""Spectrogram contact sheets of the default takes (sounds/specsheet_<n>.png), for an eyeball check."""
import json, os, wave
import numpy as np
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
cat = json.load(open(os.path.join(HERE, "catalog.json")))["entries"]
picks = json.load(open(os.path.join(HERE, "picks.json")))
F = ImageFont.truetype(os.path.join(HERE, "tools/fonts/FredokaOne-Regular.ttf"), 13)
def load(c, t):
    with wave.open(os.path.join(HERE, "sounds/final", f"{c}__t{t}.wav")) as w:
        return np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(float) / 32768
def spec(x, W=220, H=90):
    n = 1024; hop = max(64, (len(x) - n) // W) if len(x) > n else 64
    frames = [x[i:i + n] * np.hanning(n) for i in range(0, max(1, len(x) - n), hop)][:W] or [np.zeros(n)]
    S = np.abs(np.fft.rfft(np.array(frames), axis=1))[:, :n // 2]
    S = 20 * np.log10(S + 1e-6); S = np.clip((S + 60) / 60, 0, 1)
    # log-frequency rows
    rows = np.unique(np.clip(np.round(np.geomspace(2, n // 2 - 1, H)).astype(int), 0, n // 2 - 1))
    img = (S[:, rows].T[::-1] * 255).astype(np.uint8)
    return Image.fromarray(img).resize((W, H))
cells = []
for e in cat:
    for t in picks[e["id"]]["use"]:
        cells.append((f"{e['id']} t{t}{' (loop)' if e['loop'] else ''}", load(e["id"], t)))
cols, cw, ch = 6, 236, 118
per = 48
for s in range(0, len(cells), per):
    part = cells[s:s + per]
    rows = (len(part) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cw, rows * ch), (16, 18, 24))
    d = ImageDraw.Draw(sheet)
    for i, (name, x) in enumerate(part):
        cx, cy = (i % cols) * cw + 8, (i // cols) * ch + 6
        d.text((cx, cy), f"{name} {len(x)/44100:.2f}s", font=F, fill=(230, 230, 240))
        im = spec(x).convert("L"); sheet.paste(Image.merge("RGB", (im, im.point(lambda v: int(v*0.8)), im.point(lambda v: 255 - v // 2 if v else 40))), (cx, cy + 20))
    sheet.save(os.path.join(HERE, "sounds", f"specsheet_{s // per + 1}.png"))
print(len(cells), "cells")
