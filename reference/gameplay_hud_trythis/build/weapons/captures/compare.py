"""compare.py (2026-10-19, WeaponSlots preview): the approved video frame over a Studio Edit capture, both cropped to
the gun row and drawn at the same design-px scale, so positions / sizes / gaps line up.

  python3 compare.py --video <frame.png> --studio <capture.png> --gs <x>,<y>,<w> [--viewport <vw>,<vh>]
                     --out <out.jpg> [--label "..."] [--scale 2]

--gs is GunSlots' AbsolutePosition X, Y and AbsoluteSize X in Studio viewport px (preview_cards.lua `inspect`:
gunSlots.px); --viewport the camera ViewportSize when the capture image has another size (the crop is rescaled).
The video (videos/trythis_weapons.mp4) is 1920 x 1080 at 2.2x zoom on design (1483.6, 834.5): video = 960 + (x - cx) * 2.2.
"""
import argparse

from PIL import Image, ImageDraw, ImageFont

W, H = 553, 134  # GunSlots in design px
ORIGIN = (1338, 882)  # its top-left in the 1920 x 1080 frame
ZOOM, CX, CY = 2.2, 1920 - 960 / 2.2, 1080 - 540 / 2.2  # the video camera (cx / cy clamped to the frame's corner)
X0, X1, Y0, Y1 = -190, 560, -45, 150  # the crop, design px relative to GunSlots' top-left


def crop_video(path, scale):
    im = Image.open(path).convert("RGB")
    def vx(x):
        return 960 + (ORIGIN[0] + x - CX) * ZOOM
    def vy(y):
        return 540 + (ORIGIN[1] + y - CY) * ZOOM
    box = (vx(X0), vy(Y0), vx(X1), vy(Y1))
    out = im.crop(tuple(round(v) for v in box))
    return out.resize((round((X1 - X0) * scale), round((Y1 - Y0) * scale)), Image.LANCZOS)


def crop_studio(path, gs, viewport, scale):
    im = Image.open(path).convert("RGB")
    gx, gy, gw = gs
    rx = ry = 1.0
    if viewport:
        rx, ry = im.width / viewport[0], im.height / viewport[1]
    k = gw / W
    box = ((gx + X0 * k) * rx, (gy + Y0 * k) * ry, (gx + X1 * k) * rx, (gy + Y1 * k) * ry)
    out = im.crop(tuple(round(v) for v in box))
    return out.resize((round((X1 - X0) * scale), round((Y1 - Y0) * scale)), Image.LANCZOS)


def guides(im, scale, colour):
    d = ImageDraw.Draw(im)
    # the cards' bottom line (y 1016), the row's right edge (x 1883) and the drawn card lefts (1518 / 1658 / 1778 held 1 ... are layout
    # dependent, so only the fixed lines are drawn)
    yb = (134 - Y0) * scale
    xr = (545 - X0) * scale
    d.line([(0, yb), (im.width, yb)], fill=colour, width=1)
    d.line([(xr, 0), (xr, im.height)], fill=colour, width=1)
    return im


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--video", required=True)
    ap.add_argument("--studio", required=True)
    ap.add_argument("--gs", required=True)
    ap.add_argument("--viewport")
    ap.add_argument("--out", required=True)
    ap.add_argument("--label", default="")
    ap.add_argument("--scale", type=float, default=2)
    ap.add_argument("--guides", action="store_true")
    a = ap.parse_args()
    gs = [float(v) for v in a.gs.split(",")]
    vp = [float(v) for v in a.viewport.split(",")] if a.viewport else None
    top = crop_video(a.video, a.scale)
    bottom = crop_studio(a.studio, gs, vp, a.scale)
    if a.guides:
        guides(top, a.scale, (255, 0, 255))
        guides(bottom, a.scale, (255, 0, 255))
    bar = 26
    sheet = Image.new("RGB", (top.width, top.height + bottom.height + 3 * bar), (24, 24, 30))
    d = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial Bold.ttf", 16)
    except OSError:
        font = ImageFont.load_default()
    d.text((8, 4), a.label, fill=(255, 230, 90), font=font)
    d.text((8, bar + 4), "approved video (trythis_weapons.mp4)", fill=(220, 220, 220), font=font)
    sheet.paste(top, (0, 2 * bar))
    d.text((8, 2 * bar + top.height + 4), "Studio Edit preview (preview_cards.lua, the live template + GameplayHUDNew.Cards)", fill=(220, 220, 220), font=font)
    sheet.paste(bottom, (0, 3 * bar + top.height))
    sheet.save(a.out, quality=90)
    print("wrote", a.out, sheet.size)


if __name__ == "__main__":
    main()
