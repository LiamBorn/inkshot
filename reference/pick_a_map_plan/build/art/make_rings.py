"""Ring overlays for the Pick A Map runtime cards (2026-11-17): the card plate (outer + inner + its shadow) with the
photo window cut out, drawn ABOVE the map photo so the photo's rectangle never shows past the window's chamfers / slants.
Inputs: the import's prepared pictures (../../../pick_a_map_figma_export/final: R3 plate silhouette (tinted navy in Roblox),
R4 inner, R28 Selected plate, R29 Selected inner) at 2x, and Figma's window paths (window_rest.svg, window_sel.svg).
Boxes (board px) from the import plan: R3 (301, 397.5) 403x282; R4 (293.4, 395) 418x297; R28 (1175.1, 356.55) 452x323;
R29 (1175.7, 362.35) 452x322; rest window (309.6, 406.1) 385.06x264.16; Selected window (1191.2, 373) 420.327x290.28."""
import re, json
from PIL import Image, ImageDraw
F = "../../../pick_a_map_figma_export/final/"
S = 2
def poly(svg):
    d = re.search(r' d="([^"]+)"', open(svg).read()).group(1)
    pts, x, y = [], 0.0, 0.0
    for cmd, args in re.findall(r"([MLHVZ])([^MLHVZ]*)", d):
        nums = [float(v) for v in re.findall(r"-?\d+\.?\d*", args)]
        if cmd in "ML":
            for i in range(0, len(nums), 2): x, y = nums[i], nums[i + 1]; pts.append((x, y))
        elif cmd == "H":
            for v in nums: x = v; pts.append((x, y))
        elif cmd == "V":
            for v in nums: y = v; pts.append((x, y))
    return pts
def mask(pts, size, off, ss=4):
    W, H = size
    big = Image.new("L", (W * ss, H * ss), 0)
    ImageDraw.Draw(big).polygon([((off[0] + px * S) * ss, (off[1] + py * S) * ss) for px, py in pts], fill=255)
    return big.resize((W, H), Image.LANCZOS)
def tint(img, rgb):
    r, g, b, a = img.split()
    solid = Image.new("RGBA", img.size, rgb + (255,)); solid.putalpha(a); return solid
def ring(name, layers, canvas_box, window_svg, window_xy, out):
    x0, y0, w, h = canvas_box
    W, H = round(w * S), round(h * S)
    can = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for img, bx, by in layers:
        can.alpha_composite(img, (round((bx - x0) * S), round((by - y0) * S)))
    pts = poly(window_svg)
    win = mask(pts, (W, H), ((window_xy[0] - x0) * S, (window_xy[1] - y0) * S))
    r, g, b, a = can.split()
    a2 = Image.eval(Image.merge("LA", (a, win)).getchannel(0), lambda v: v)  # copy
    import numpy as np
    A = np.asarray(a, dtype=np.float32); Wm = np.asarray(win, dtype=np.float32) / 255
    cut = Image.fromarray((A * (1 - Wm)).round().astype("uint8"))
    res = Image.merge("RGBA", (r, g, b, cut)); res.save(out)
    return can, win, res, pts
R3 = tint(Image.open(F + "R3.png").convert("RGBA"), (0, 5, 26))
R4 = Image.open(F + "R4.png").convert("RGBA")
R28 = Image.open(F + "R28.png").convert("RGBA"); R29 = Image.open(F + "R29.png").convert("RGBA")
print("sizes", R3.size, R4.size, R28.size, R29.size)
rest_box = (293.4, 395.0, 418, 297)
rc, rw, rr, rp = ring("rest", [(R3, 301.0, 397.5), (R4, 293.4, 395.0)], rest_box, "window_rest.svg", (309.6, 406.1), "ring_rest.png")
sel_box = (1175.1, 356.55, 452.6, 327.8)
sc, sw, sr, sp = ring("sel", [(R28, 1175.1, 356.55), (R29, 1175.7, 362.35)], sel_box, "window_sel.svg", (1191.2, 373.0), "ring_sel.png")
import numpy as np
def coverage(canvas_box, ring_img, window_xy, wsize, cut=None):
    """photo rect (window bbox) minus the window: is it covered by the ring (alpha >= 250)? cut = (angle_deg, x_at_left, y_at_left) line in window px:
    pixels above it are clipped away (the tilted CanvasGroup)."""
    x0, y0 = canvas_box[0], canvas_box[1]
    A = np.asarray(ring_img.getchannel("A"))
    ox, oy = (window_xy[0] - x0) * S, (window_xy[1] - y0) * S
    pts = poly("window_rest.svg" if wsize[0] < 400 else "window_sel.svg")
    Wm = np.asarray(mask(pts, ring_img.size, (ox, oy))) / 255
    bad = 0; worst = []
    H, W = A.shape
    for y in range(int(oy), int(oy + wsize[1] * S)):
        for x in range(int(ox), int(ox + wsize[0] * S)):
            if Wm[y, x] > 0.5: continue
            if cut is not None:
                lx, ly = (x - ox) / S, (y - oy) / S
                ang, xa, ya = cut
                yl = ya - (lx - xa) * np.tan(np.radians(ang))
                if ly < yl: continue
            if A[y, x] < 250:
                bad += 1
                if len(worst) < 6: worst.append(((x - ox) / S, (y - oy) / S, int(A[y, x])))
    return bad, worst
print("rest uncovered px (2x):", coverage(rest_box, rr, (309.6, 406.1), (385.06, 264.16)))
print("sel uncovered px (2x), no cut:", coverage(sel_box, sr, (1191.2, 373.0), (420.327, 290.28))[0])
alpha = np.degrees(np.arctan2(41.7403, 411.281))
for margin in (0, 1, 2, 3, 4):
    print("sel uncovered with cut margin", margin, ":", coverage(sel_box, sr, (1191.2, 373.0), (420.327, 290.28), (alpha, 0, 41.7403 - margin)))
print("alpha", alpha)
