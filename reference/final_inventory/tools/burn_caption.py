# Burns this plan's caption box over the frames of a spliced clip (today's crate frame, from reference/lobby_minimal),
# covering that clip's own caption + input tag in the bottom-left corner. Styled like the kit's #caption (kit/kit.css).
#   python3 tools/burn_caption.py <framesDir> <fps> '<json: [[t0, t1, title, sub], ...]>'
import json, os, sys
from PIL import Image, ImageDraw, ImageFont

d, fps, caps = sys.argv[1], float(sys.argv[2]), json.loads(sys.argv[3])
here = os.path.dirname(os.path.abspath(__file__))
fb = ImageFont.truetype(os.path.join(here, "..", "kit", "fonts", "BuilderSans-Bold.otf"), 30)
fm = ImageFont.truetype(os.path.join(here, "..", "kit", "fonts", "BuilderSans-Medium.otf"), 22)
files = sorted(f for f in os.listdir(d) if f.endswith(".jpg"))
for i, f in enumerate(files):
    t = i / fps
    im = Image.open(os.path.join(d, f)).convert("RGB")
    dr = ImageDraw.Draw(im, "RGBA")
    # always cover the clip's own caption + "Mouse" tag (x 30..870, y 915..1060)
    dr.rounded_rectangle((30, 912, 1290, 1062), radius=14, fill=(8, 10, 16, 255))
    for t0, t1, title, sub in caps:
        if t0 <= t < t1:
            a = min(1.0, (t - t0) / 0.15, (t1 - t) / 0.15)
            col = (255, 255, 255, int(255 * a)); col2 = (201, 205, 214, int(255 * a))
            dr.text((54, 934), title, font=fb, fill=col)
            # wrap the sub line at ~1200 px
            words, line, y = sub.split(" "), "", 978
            for w in words:
                trial = (line + " " + w).strip()
                if dr.textlength(trial, font=fm) > 1210 and line:
                    dr.text((54, y), line, font=fm, fill=col2); y += 30; line = w
                else:
                    line = trial
            if line: dr.text((54, y), line, font=fm, fill=col2)
    im.save(os.path.join(d, f), quality=92)
print("burned", len(files), "frames")
