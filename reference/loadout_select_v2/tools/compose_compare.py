"""Side-by-side frames for ls2_compare.mp4: the user's RIVALS clip (left) and the new LoadoutSelect preview (right) on
the same clock, half speed. Both inputs are frames every 1/60 s from t = 0:
  clip:    <clipdir>/f0000_00.000.jpg ...   (framegrab, step 1/60)
  preview: <prevdir>/f00000.jpg ...         (tools/record.mjs video compare <dir> 30 2)
Usage: python3 compose_compare.py <clipdir> <prevdir> <outdir>
"""
import glob
import os
import sys

from PIL import Image, ImageDraw, ImageFont

clipdir, prevdir, outdir = sys.argv[1:4]
os.makedirs(outdir, exist_ok=True)
FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../preview/fonts/BuilderSans-ExtraBold.otf")
big = ImageFont.truetype(FONT, 40)
mid = ImageFont.truetype(FONT, 30)
small = ImageFont.truetype(FONT, 26)
clips = sorted(glob.glob(os.path.join(clipdir, "f*.jpg")))
prevs = sorted(glob.glob(os.path.join(prevdir, "f*.jpg")))
n = min(len(clips), len(prevs))
PW, PH = 944, 531
BEATS = [(0.0, 0.5, "The world blurs"), (0.5, 0.6, "The whole screen appears at once"), (0.55, 0.75, "The stroke pops onto the slot"),
         (0.6, 0.8, "Pictures pop in as they load"), (2.5, 2.85, "Hover: the tile grows x1.1"), (2.85, 3.0, "Press: x0.9"),
         (3.0, 3.6, "Instant swap: the slot holds it, the stroke pops on"), (4.45, 4.8, "The next pick, the same way"),
         (5.85, 6.3, "The last pick"), (6.3, 6.5, "Gone 0.3 s later")]


def text_c(d, cx, y, s, f, fill=(255, 255, 255)):
    w = d.textlength(s, font=f)
    d.text((cx - w / 2, y), s, font=f, fill=fill, stroke_width=4, stroke_fill=(5, 7, 12))


for i in range(n):
    t = i / 60.0
    canvas = Image.new("RGB", (1920, 1080), (14, 16, 24))
    d = ImageDraw.Draw(canvas)
    text_c(d, 960, 60, "Your clip vs the new LoadoutSelect  (half speed)", big)
    left = Image.open(clips[i]).convert("RGB").resize((PW, PH), Image.LANCZOS)
    right = Image.open(prevs[i]).convert("RGB").resize((PW, PH), Image.LANCZOS)
    canvas.paste(left, (12, 250))
    canvas.paste(right, (964, 250))
    d.rounded_rectangle((10, 248, 12 + PW + 1, 250 + PH + 1), radius=6, outline=(255, 255, 255), width=2)
    d.rounded_rectangle((962, 248, 964 + PW + 1, 250 + PH + 1), radius=6, outline=(255, 255, 255), width=2)
    text_c(d, 12 + PW / 2, 190, "Your clip (RIVALS)", mid)
    text_c(d, 964 + PW / 2, 190, "New LoadoutSelect (preview)", mid, (126, 255, 96))
    text_c(d, 960, 818, f"t = {t:4.2f} s", mid)
    notes = [b[2] for b in BEATS if b[0] <= t < b[1]]
    if notes:
        text_c(d, 960, 880, "  ·  ".join(notes), small, (255, 216, 74))
    canvas.save(os.path.join(outdir, f"f{i:05d}.jpg"), quality=90)
print("frames", n)
