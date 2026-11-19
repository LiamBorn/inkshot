import sys
from PIL import Image
def white_box(im, reg, thr=245):
    x0, y0, x1, y1 = reg; xs = []; ys = []
    px = im.load()
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b = px[x, y]
            if r >= thr and g >= thr and b >= thr: xs.append(x); ys.append(y)
    return (min(xs), min(ys), max(xs) + 1, max(ys) + 1, len(xs)) if xs else None
def yellow_box(im, reg):
    x0, y0, x1, y1 = reg; xs = []; ys = []; px = im.load()
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b = px[x, y]
            if r > 200 and 170 < g < 235 and b < 120: xs.append(x); ys.append(y)
    return (min(xs), min(ys), max(xs) + 1, max(ys) + 1, len(xs)) if xs else None
REG = {"title": (690, 236, 1240, 362), "name1": (310, 606, 705, 672), "name2": (748, 606, 1045, 672), "name3": (1190, 596, 1610, 668),
       "tagCTF": (320, 414, 392, 448), "tagTDM": (760, 414, 832, 448), "tagFFA": (1203, 406, 1282, 452)}
for path in sys.argv[1:]:
    im = Image.open(path).convert("RGB")
    print(path)
    for k, r in REG.items(): print(f"  {k:7s}", white_box(im, r))
    print("  replay ", yellow_box(im, (270, 330, 470, 410)))
