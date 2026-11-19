# Plan v3 page figures (2026-10-29), from stills rendered by tools/record.mjs (see PLAN.md §2 / §8):
#   figs/walk_01..13.webp  the walkthrough's 13 steps (frames of the walkthrough demo, NOCAP=1)
#   figs/dev_<name>.webp   the board on 7 devices (frames of the scaling demo, NOCAP=1)
#   figs/compare.jpg       your Figma frame (1404:444, 2026-10-29 render) next to the preview at rest
# Run: python3 preview/make_figs_v3.py <dir with walk/ dev/ rest.jpg>
import glob, os, sys
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = sys.argv[1]
OUT = os.path.join(HERE, "figs")
os.makedirs(OUT, exist_ok=True)
key = lambda f: float(os.path.basename(f).split("_")[1][:-4])
for i, f in enumerate(sorted(glob.glob(os.path.join(SRC, "walk", "*.jpg")), key=key), 1):
    Image.open(f).convert("RGB").resize((1280, 720), Image.LANCZOS).save(os.path.join(OUT, f"walk_{i:02d}.webp"), quality=80, method=6)
DEV = ["pc", "ultrawide", "ipad", "iphone", "android", "deck", "tv"]
for name, f in zip(DEV, sorted(glob.glob(os.path.join(SRC, "dev", "*.jpg")), key=key)):
    Image.open(f).convert("RGB").resize((1280, 720), Image.LANCZOS).save(os.path.join(OUT, f"dev_{name}.webp"), quality=80, method=6)
# Figma next to the preview, each 960 x 540, with a small label
fig = Image.open(os.path.join(HERE, "..", "figma", "v3", "weapons_1404_444_1029b.png"))
bg = Image.new("RGB", fig.size, (10, 7, 18)); bg.paste(fig, (0, 0), fig)   # the frame's corners are transparent
rest = Image.open(os.path.join(SRC, "rest.jpg")).convert("RGB")
W, H, G = 960, 540, 16
out = Image.new("RGB", (W * 2 + G, H), (10, 7, 18))
out.paste(bg.resize((W, H), Image.LANCZOS), (0, 0)); out.paste(rest.resize((W, H), Image.LANCZOS), (W + G, 0))
out.save(os.path.join(OUT, "compare.jpg"), quality=86)
print("figures:", sorted(os.listdir(OUT)))
