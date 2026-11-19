# Frames folder -> animated WebP preview for the doc (no ffmpeg). Usage: python3 -I webp.py <framesDir> <out.webp> [fps] [width] [quality]
import sys, os
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
fps = int(sys.argv[3]) if len(sys.argv) > 3 else 15
w = int(sys.argv[4]) if len(sys.argv) > 4 else 960
q = int(sys.argv[5]) if len(sys.argv) > 5 else 72
files = sorted(f for f in os.listdir(src) if f.endswith(".jpg"))
step = max(1, round(30 / fps))
frames = []
for f in files[::step]:
    im = Image.open(os.path.join(src, f)).convert("RGB")
    frames.append(im.resize((w, round(im.height * w / im.width)), Image.LANCZOS))
frames[0].save(out, save_all=True, append_images=frames[1:], duration=round(1000 / fps), loop=0, quality=q, method=4)
print(out, len(frames), "frames", os.path.getsize(out) // 1024, "KB")
