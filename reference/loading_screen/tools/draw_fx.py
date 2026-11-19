# Draws the loading screen's effect art (PLAN.md §6) into art/:
#   Chevrons  1024x384  three nested ink-neon V's: blue on the left, purple on the right, white cores (baked colours)
#   InkShot   1024x128  the ink shot: a glossy purple head on the right, a tapering blue -> purple trail
#   Reticle   512x512   the lock-on: a ring + 4 ticks, white with a thin dark rim
#   Sparkle   128x128   a 4-point star with a soft glow, white (tinted per sparkle)
#   Vignette  512x512   radial darkening, black
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
SS = 4  # supersampling

BLUE = np.array([46, 150, 255], np.float32)
PURPLE = np.array([196, 74, 255], np.float32)


def lerp(a, b, u):
    return a + (b - a) * u


def down(img, size):
    return img.resize(size, Image.LANCZOS)


# ---------------------------------------------------------------- Chevrons
def chevrons():
    W, H = 1024 * SS, 384 * SS
    core = Image.new("L", (W, H), 0)
    halo = Image.new("L", (W, H), 0)
    dc, dh = ImageDraw.Draw(core), ImageDraw.Draw(halo)
    cx = W / 2
    # three nested, parallel V's: the same slope, each one lower and its arms a little shorter
    top0, bottom0, left0 = 0.06 * H, 0.60 * H, 0.03 * W
    slope = (bottom0 - top0) / (cx - left0)
    for k in range(3):
        bottom = bottom0 + 0.12 * H * k
        left = left0 + 0.06 * W * k
        top = bottom - slope * (cx - left)
        pts = [(left, top), (cx, bottom), (W - left, top)]
        dh.line(pts, fill=255, width=int(16 * SS), joint="curve")
        dc.line(pts, fill=255, width=int(3.2 * SS), joint="curve")
    halo = halo.filter(ImageFilter.GaussianBlur(9 * SS))
    core_soft = core.filter(ImageFilter.GaussianBlur(1.2 * SS))
    a_halo = np.asarray(halo).astype(np.float32) / 255 * 0.85
    a_core = np.asarray(core_soft).astype(np.float32) / 255
    u = np.clip((np.arange(W) / W - 0.42) / 0.16, 0, 1)[None, :, None]  # blue -> purple across the middle
    tint = lerp(BLUE, PURPLE, u) * np.ones((H, 1, 1), np.float32)
    pale = lerp(tint, np.array([255, 255, 255], np.float32), 0.78)
    alpha = np.clip(a_core + a_halo * (1 - a_core), 0, 1)
    w_core = np.where(alpha > 0, a_core / np.maximum(alpha, 1e-6), 0)[..., None]
    rgb = lerp(tint, pale, w_core)
    img = np.dstack([np.clip(rgb, 0, 255), alpha * 255]).astype(np.uint8)
    down(Image.fromarray(img), (1024, 384)).save(os.path.join(OUT, "Chevrons.png"))


# ---------------------------------------------------------------- InkShot
def inkshot():
    W, H = 1024 * SS, 128 * SS
    cy = H / 2
    head_x, head_rx, head_ry = 0.925 * W, 0.058 * W, 0.30 * H
    trail = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(trail)
    # tapering trail: from a point at the left to the head's height
    pts_top, pts_bot = [], []
    for i in range(0, 101):
        u = i / 100
        x = u * head_x
        half = lerp(0.6 * SS, head_ry * 0.78, u ** 1.6)
        wob = math.sin(u * 23) * 0.9 * SS * u
        pts_top.append((x, cy - half + wob))
        pts_bot.append((x, cy + half + wob))
    d.polygon(pts_top + pts_bot[::-1], fill=255)
    d.ellipse((head_x - head_rx, cy - head_ry, head_x + head_rx, cy + head_ry), fill=255)
    outline = trail.filter(ImageFilter.MaxFilter(2 * (2 * SS) + 1))
    a_fill = np.asarray(trail).astype(np.float32) / 255
    a_out = np.asarray(outline).astype(np.float32) / 255
    xs = np.arange(W)[None, :] / W
    u = np.clip(xs / 0.9, 0, 1)
    col = lerp(BLUE, PURPLE, u[..., None]) * np.ones((H, 1, 1), np.float32)
    # inner light stripe along the trail and the head's gloss
    yy = (np.arange(H)[:, None] - cy) / (H / 2)
    stripe = np.clip(1 - np.abs(yy + 0.18) / 0.22, 0, 1) * 0.45
    col = lerp(col, np.array([255, 255, 255], np.float32), stripe[..., None])
    gloss = Image.new("L", (W, H), 0)
    ImageDraw.Draw(gloss).ellipse((head_x - head_rx * 0.15, cy - head_ry * 0.72, head_x + head_rx * 0.62, cy - head_ry * 0.18), fill=255)
    gloss = np.asarray(gloss.filter(ImageFilter.GaussianBlur(2 * SS))).astype(np.float32) / 255
    col = lerp(col, np.array([255, 255, 255], np.float32), gloss[..., None] * 0.9)
    dark = np.array([30, 10, 52], np.float32)
    rgb = np.where(a_fill[..., None] > 0.5, col, dark)
    # the trail fades out towards its far end
    fade = np.clip(xs / 0.35, 0, 1) ** 1.3
    alpha = np.maximum(a_fill, a_out * 0.9) * fade
    img = np.dstack([np.clip(rgb, 0, 255), np.clip(alpha, 0, 1) * 255]).astype(np.uint8)
    down(Image.fromarray(img), (1024, 128)).save(os.path.join(OUT, "InkShot.png"))


# ---------------------------------------------------------------- Reticle
def reticle():
    W = 512 * SS
    c = W / 2
    shape = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(shape)
    r_out, r_in = 212 * SS, 190 * SS
    d.ellipse((c - r_out, c - r_out, c + r_out, c + r_out), fill=255)
    d.ellipse((c - r_in, c - r_in, c + r_in, c + r_in), fill=0)
    t = 11 * SS
    for a in range(4):
        ang = a * math.pi / 2
        x0, y0 = c + math.cos(ang) * 150 * SS, c + math.sin(ang) * 150 * SS
        x1, y1 = c + math.cos(ang) * 246 * SS, c + math.sin(ang) * 246 * SS
        d.line([(x0, y0), (x1, y1)], fill=255, width=2 * t)
    rim = shape.filter(ImageFilter.MaxFilter(2 * (3 * SS) + 1))
    a_s = np.asarray(shape).astype(np.float32) / 255
    a_r = np.asarray(rim).astype(np.float32) / 255
    rgb = np.where(a_s[..., None] > 0.5, np.array([255, 255, 255], np.float32), np.array([25, 12, 45], np.float32))
    alpha = np.maximum(a_s, a_r * 0.75)
    img = np.dstack([rgb * np.ones((W, W, 1), np.float32), alpha * 255]).astype(np.uint8)
    down(Image.fromarray(img), (512, 512)).save(os.path.join(OUT, "Reticle.png"))


# ---------------------------------------------------------------- Sparkle
def sparkle():
    W = 128 * SS
    c = W / 2
    star = Image.new("L", (W, W), 0)
    pts = []
    for i in range(16):
        ang = i * math.pi / 8 - math.pi / 2
        if i % 4 == 0:
            r = 0.47 * W
        elif i % 2 == 0:
            r = 0.07 * W
        else:
            r = 0.11 * W
        pts.append((c + math.cos(ang) * r, c + math.sin(ang) * r))
    ImageDraw.Draw(star).polygon(pts, fill=255)
    glow = star.filter(ImageFilter.GaussianBlur(7 * SS))
    a = np.maximum(np.asarray(star).astype(np.float32) / 255, np.asarray(glow).astype(np.float32) / 255 * 0.7)
    img = np.dstack([np.full((W, W, 3), 255, np.float32), a * 255]).astype(np.uint8)
    down(Image.fromarray(img), (128, 128)).save(os.path.join(OUT, "Sparkle.png"))


# ---------------------------------------------------------------- Vignette
def vignette():
    W = 512
    yy, xx = np.mgrid[0:W, 0:W].astype(np.float32)
    r = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - W / 2) / (W / 2)) ** 2) / math.sqrt(2)
    a = np.clip((r - 0.3) / 0.7, 0, 1) ** 1.5 * 0.9
    img = np.dstack([np.zeros((W, W, 3), np.float32), a * 255]).astype(np.uint8)
    Image.fromarray(img).save(os.path.join(OUT, "Vignette.png"))


chevrons()
inkshot()
reticle()
sparkle()
vignette()
print("ok")
