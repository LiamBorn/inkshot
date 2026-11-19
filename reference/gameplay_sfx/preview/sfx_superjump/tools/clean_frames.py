# Hides the mock-up captions baked into the footage frames (tp_* and mm_teleport), in place (re-extract to undo).
#   python3 tools/clean_frames.py <frame dir> tp|mm [mm: always-clear-from frame index]
# tp: the bottom-left caption box is found per frame (a dark run from x 33) and replaced by the rows above it,
#     mirrored (so the seam is continuous); world frames stop at x 735 so the player's leg is never touched.
# mm: the top-left tag and the top caption (teleport-screen layout y 64-188, lobby layout y 194-308) are filled by a
#     vertical blend of the rows just outside, only where the caption box's empty left padding is found dark.
import os, sys
import numpy as np
from PIL import Image, ImageFilter

def L(a):
    r = a.astype(np.float32); return 0.3 * r[..., 0] + 0.59 * r[..., 1] + 0.11 * r[..., 2]

def vfill(a, x0, x1, y0, y1):
    top = a[y0 - 2, x0:x1].astype(np.float32); bot = a[y1 + 2, x0:x1].astype(np.float32)
    n = y1 - y0
    for i in range(n):
        u = (i + 0.5) / n
        a[y0 + i, x0:x1] = (top * (1 - u) + bot * u).astype(np.uint8)

def soften(im, box):
    x0, y0, x1, y1 = box; pad = 10
    reg = im.crop((x0 - pad, y0 - pad, x1 + pad, y1 + pad)).filter(ImageFilter.GaussianBlur(4))
    im.paste(reg.crop((pad, pad, pad + x1 - x0, pad + y1 - y0)), (x0, y0))

d, kind = sys.argv[1], sys.argv[2]
always = int(sys.argv[3]) if len(sys.argv) > 3 else None   # mm: clear the top band on every frame from this index
n = 0
for f in sorted(os.listdir(d)):
    if not f.endswith(".jpg"): continue
    p = os.path.join(d, f)
    im = Image.open(p).convert("RGB"); a = np.array(im)
    lum = L(a)
    boxes = []
    if kind == "tp":
        world = lum[60:300, 200:1700].mean() > 110          # sky up top = the 3D view, dark teal = the map
        y0, y1 = 946, 1054
        col = lum[1036:1045, :].mean(axis=0)                 # the box's text-free bottom padding
        ref = lum[900:930, :].mean(axis=0)                   # just above the box
        dark = (col < ref - 12) | (col < 17)
        if dark[40:60].all():                               # the box starts at x 33
            x = 60
            while x < 770 and dark[x:x + 6].any(): x += 1
            x1 = min(x + 4, 735 if world else 748)
            yt = 1036                                       # the box's top: climb its left padding (x 38-50)
            while yt > 860 and (lum[yt - 1, 38:50].mean() < lum[yt - 1, 8:20].mean() - 12 or lum[yt - 1, 38:50].mean() < 17): yt -= 1
            y0 = min(946, yt - 6)
            h = y1 - y0
            a[y0:y1, 22:x1] = a[y0 - h:y0, 22:x1][::-1]
            if not world:  # columns whose source rows hold the map stage: take the plain teal from 300 px to the left
                stage = lum[y0 - h:y0, :].max(axis=0) > 75
                for x in range(22, x1):
                    if stage[x] and x - 300 >= 22: a[y0:y1, x] = a[y0:y1, x - 300]
            boxes.append((22, y0, x1, y1))
    else:
        vfill(a, 18, 548, 16, 68); boxes.append((18, 16, 548, 68))  # "Matchmaking · Teleport 1 into a 2v2 match"
        lum = L(a)
        idx = int(f[1:6])
        if always is not None and 21 <= idx < always:                # the solid lime cover: clear the whole top
            vfill(a, 0, 1920, 10, 330); boxes.append((10, 10, 1910, 330))
        elif always is not None and idx >= always:                     # teleport / arrival screens: the top band is plain
            vfill(a, 300, 1620, 62, 196); boxes.append((300, 62, 1620, 196))   # backdrop, so it is always cleared (faint
        else:                                                        # fading captions slip past the detection)
          for (y0, y1) in ((68, 190), (194, 308)):                   # the caption box, two layouts
            inside = lum[y0 + 20:y1 - 20, 486:500].mean()
            out = min(lum[y0 - 10:y0 - 4, 486:500].mean(), lum[y1 + 4:y1 + 10, 486:500].mean())
            if inside < out - 10:
                vfill(a, 470, 1452, y0, y1); boxes.append((470, y0, 1452, y1))
    im = Image.fromarray(a)
    for b in boxes: soften(im, b)
    if boxes: n += 1
    im.save(p, quality=82)
print("cleaned", d, n, "frames patched")
