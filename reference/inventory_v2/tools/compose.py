"""Puts the crate show under the overlay frames: every fNNNNN.png in a scene's frame folder (transparent wipe + cursor +
captions, written by record.mjs during a crate show) is composited over the matching 3D frame from media/frames3d/<clip>/
and saved as fNNNNN.jpg.   python3 compose.py <scene frame dir>"""
import json, os, sys
from PIL import Image

d = sys.argv[1]
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "media", "frames3d")
ov = json.load(open(os.path.join(d, "overlay.json")))
cache = {}
for name, (clip, t) in sorted(ov.items()):
    folder = os.path.join(root, clip)
    if clip not in cache:
        cache[clip] = sorted(f for f in os.listdir(folder) if f.endswith(".jpg"))
    frames = cache[clip]
    i = max(0, min(len(frames) - 1, round(t * 30)))
    base = Image.open(os.path.join(folder, frames[i])).convert("RGBA")
    top = Image.open(os.path.join(d, name + ".png")).convert("RGBA")
    base.alpha_composite(top)
    base.convert("RGB").save(os.path.join(d, name + ".jpg"), quality=92)
    os.remove(os.path.join(d, name + ".png"))
print("composited", len(ov), "frames in", d)
