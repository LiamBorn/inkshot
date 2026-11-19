# Measures captures/measure_font_stroke_gradient.jpg (Edit capture, 2026-11-18): a white 8 x 100 GUI-px bar at (6, 10),
# "0123456789" in FredokaOne at (30, 10) and in LuckiestGuy at (30, 130), both TextSize 100, TextYAlignment Top (so the
# line box starts at the label's top). Prints each face's digit heights per TextSize. Run: python3 measure.py <jpg>
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
W, H = im.size
px = im.load()
white = lambda p: p[0] > 150 and p[1] > 150 and p[2] > 150
def rows(x0, x1, y0, y1):
    ys = [y for y in range(y0, y1) if any(white(px[x, y]) for x in range(x0, x1))]
    return (min(ys), max(ys)) if ys else None
s = H / 640  # the viewport was 1249 x 640
bar = rows(int(7 * s), int(13 * s), 0, int(140 * s))
k = (bar[1] - bar[0] + 1) / 100.0  # image px per GUI px
for name, top, x1 in (("FredokaOne", 10, 660), ("LuckiestGuy", 130, 760)):
    y0, y1 = int((top - 6) * s), int((top + 110) * s)
    r = rows(int(28 * s), int(x1 * s), y0, y1)
    toppx = top * k + (bar[0] - 10 * k)
    xs = [x for x in range(int(28 * s), int(x1 * s)) if any(white(px[x, y]) for y in range(y0, y1))]
    blobs = []
    for x in xs:
        if blobs and x - blobs[-1][1] <= 2:
            blobs[-1][1] = x
        else:
            blobs.append([x, x])
    hs = []
    for b in blobs:
        rr = rows(b[0], b[1] + 1, y0, y1)
        hs.append(round((rr[1] - rr[0] + 1) / k, 1))
    print("%-11s row %.1f..%.1f px below the line's top (height %.1f = %.3f x TextSize); per digit %s" % (
        name, (r[0] - toppx) / k, (r[1] + 1 - toppx) / k, (r[1] - r[0] + 1) / k, (r[1] - r[0] + 1) / k / 100, hs))
