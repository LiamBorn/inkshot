#!/usr/bin/env python3
"""Measure a reference picture before modelling from it (needs Pillow).

  grid     Zoom into one view of the sheet and draw a labelled pixel grid over it, so part edges can be read off in
           the picture's own pixel coordinates. Those numbers go straight into build_<model>.py.
             measure_reference.py grid <image> <x0,y0,x1,y1> <out.png> [--scale 4] [--step 10]

  colours  Print the median colour at named points (5 x 5 pixels each). Sample the mid-lit part of each surface,
           not a highlight or a shadow.
             measure_reference.py colours <image> dark=450,218 grey=90,245 cyan=235,180

  extent   Print the bounding box of everything that is not background in a region (the gun's length and height
           in pixels). The background colour is taken from the region's top-left pixel.
             measure_reference.py extent <image> <x0,y0,x1,y1> [--tolerance 30]
"""
import statistics
import sys

from PIL import Image, ImageDraw


def _open(path):
    im = Image.open(path)
    if im.mode == "RGBA":  # put transparent pictures on white so the gun's edge is visible
        bg = Image.new("RGBA", im.size, (255, 255, 255, 255))
        bg.alpha_composite(im)
        im = bg
    return im.convert("RGB")


def _box(text):
    x0, y0, x1, y1 = (int(float(v)) for v in text.split(","))
    return x0, y0, x1, y1


def _opt(args, name, default):
    return type(default)(args[args.index(name) + 1]) if name in args else default


def grid(args):
    im = _open(args[0])
    box = _box(args[1])
    scale, step = _opt(args, "--scale", 4), _opt(args, "--step", 10)
    x0, y0, x1, y1 = box
    crop = im.crop(box).resize(((x1 - x0) * scale, (y1 - y0) * scale), Image.LANCZOS)
    d = ImageDraw.Draw(crop)
    for x in range((x0 // step + 1) * step, x1, step):
        major = x % (step * 5) == 0
        d.line([((x - x0) * scale, 0), ((x - x0) * scale, crop.size[1])], fill=(255, 0, 0) if major else (255, 190, 190),
               width=2 if major else 1)
        if major:
            d.text(((x - x0) * scale + 3, 3), str(x), fill=(255, 255, 0))
    for y in range((y0 // step + 1) * step, y1, step):
        major = y % (step * 5) == 0
        d.line([(0, (y - y0) * scale), (crop.size[0], (y - y0) * scale)], fill=(255, 0, 0) if major else (255, 190, 190),
               width=2 if major else 1)
        if major:
            d.text((3, (y - y0) * scale + 3), str(y), fill=(255, 255, 0))
    crop.save(args[2])
    print(f"wrote {args[2]} ({crop.size[0]} x {crop.size[1]}): thin lines every {step} px, thick red lines with "
          f"labels every {step * 5} px, in the original picture's coordinates")


def colours(args):
    im = _open(args[0])
    px = im.load()
    for item in args[1:]:
        name, pos = item.split("=")
        x, y = (int(float(v)) for v in pos.split(","))
        cs = [px[i, j] for i in range(x - 2, x + 3) for j in range(y - 2, y + 3)
              if 0 <= i < im.width and 0 <= j < im.height]
        m = tuple(int(statistics.median(c[k] for c in cs)) for k in range(3))
        print(f"{name:22s} ({x},{y})  rgb {m}  #{m[0]:02x}{m[1]:02x}{m[2]:02x}")


def extent(args):
    im = _open(args[0])
    x0, y0, x1, y1 = _box(args[1])
    tol = _opt(args, "--tolerance", 30)
    px = im.load()
    bg = px[x0, y0]
    xs, ys = [], []
    for y in range(y0, y1):
        for x in range(x0, x1):
            c = px[x, y]
            if abs(c[0] - bg[0]) + abs(c[1] - bg[1]) + abs(c[2] - bg[2]) > tol:
                xs.append(x)
                ys.append(y)
    if not xs:
        print("nothing but background in that region")
        return
    print(f"background {bg} | x {min(xs)} to {max(xs)} (length {max(xs) - min(xs)} px) | y {min(ys)} to {max(ys)} "
          f"(height {max(ys) - min(ys)} px)")


if __name__ == "__main__":
    cmds = {"grid": grid, "colours": colours, "colors": colours, "extent": extent}
    if len(sys.argv) < 3 or sys.argv[1] not in cmds:
        print(__doc__)
        sys.exit(2)
    cmds[sys.argv[1]](sys.argv[2:])
