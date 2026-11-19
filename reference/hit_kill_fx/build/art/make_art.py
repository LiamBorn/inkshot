"""make_art.py (2026-10-28, hit markers + kill streak, reference/hit_kill_fx): the two pictures the new hit markers
and the XP Feed's kill streak use. White so the game tints them (ImageColor3); drawn at 4x and downsampled.
  hit_spike.png   128x40: an ink spike along +X: a long teardrop, pointed at the left (the hit point side), widening to
                  a round end at the right; a slightly darker rim (gray 150) so a tinted spike keeps an edge on bright backgrounds.
  kill_streak.png 512x112: a horizontal goo smear: thick in the middle, tapering to drippy points, three short drips
                  hanging under it and a few satellite droplets off each end (the reference's light streak, as goo).
"""
import math, random
from PIL import Image, ImageDraw, ImageFilter

S = 4  # supersampling

def finish(mask, rim_gray, out, size):
    inner = mask.filter(ImageFilter.MinFilter(9))  # ~1 px rim at 1x
    rgb = Image.new("L", mask.size, rim_gray)
    rgb.paste(255, mask=inner)
    img = Image.merge("RGBA", (rgb, rgb, rgb, mask))
    img = img.resize(size, Image.LANCZOS)
    img.save(out)
    return img

# --- hit spike: a long teardrop (the reference's wedge as an ink drop): a point at the left, widening to a round end
W, H = 128 * S, 40 * S
m = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(m)
cy = H / 2
tip, end_x, end_r = 5 * S, 104 * S, 11 * S
# the cone meets the round end tangentially: half-width at the neck = end_r
d.polygon([(tip, cy - 0.7 * S), (end_x, cy - end_r), (end_x, cy + end_r), (tip, cy + 0.7 * S)], fill=255)
d.ellipse([end_x - end_r, cy - end_r, end_x + end_r, cy + end_r], fill=255)
m = m.filter(ImageFilter.GaussianBlur(1.2 * S / 2))
m = m.point(lambda v: 255 if v > 140 else int(v * 255 / 140))
finish(m, 150, "hit_spike.png", (128, 40))

# --- kill streak
W, H = 512 * S, 112 * S
m = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(m)
cy = 52 * S
rng = random.Random(7)
x0, x1 = 22 * S, 490 * S
steps = 260
for i in range(steps + 1):
    u = i / steps
    x = x0 + (x1 - x0) * u
    profile = max(0.0, 1 - abs(2 * u - 1) ** 2.1) ** 0.62
    wob = 1 + 0.07 * math.sin(u * 19.0) + 0.05 * math.sin(u * 7.3 + 1.1)
    h = (3 + 24 * profile * wob) * S
    yc = cy + (1.6 * math.sin(u * 5.0)) * S
    d.ellipse([x - h * 0.9, yc - h, x + h * 0.9, yc + h], fill=255)
# drips hanging under the body
for u, length, r in [(0.31, 15, 4.6), (0.56, 22, 5.4), (0.74, 11, 3.8)]:
    x = x0 + (x1 - x0) * u
    profile = max(0.0, 1 - abs(2 * u - 1) ** 2.1) ** 0.62
    top = cy + (3 + 24 * profile) * S * 0.7
    bottom = top + length * S
    d.rounded_rectangle([x - r * 0.75 * S, top, x + r * 0.75 * S, bottom], radius=r * 0.75 * S, fill=255)
    d.ellipse([x - r * S, bottom - r * S, x + r * S, bottom + r * S], fill=255)
# satellite droplets off both ends
for (x, y, r) in [(12, 50, 4.2), (4, 57, 2.4), (17, 61, 2.0), (500, 49, 4.4), (508, 56, 2.6), (494, 62, 2.1)]:
    d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=255)
m = m.filter(ImageFilter.GaussianBlur(1.6 * S / 2))
m = m.point(lambda v: 255 if v > 130 else int(v * 255 / 130))
finish(m, 255, "kill_streak.png", (512, 112))

# preview: both tinted on a dark backdrop
bg = Image.new("RGBA", (560, 200), (40, 46, 66, 255))
spike = Image.open("hit_spike.png")
red = Image.new("RGBA", spike.size, (255, 42, 42, 255))
tinted = Image.composite(Image.new("RGBA", spike.size, (0, 0, 0, 0)), red, Image.new("L", spike.size, 0))
r, g, b, a = spike.split()
sp = Image.merge("RGBA", (r.point(lambda v: v * 255 // 255), g.point(lambda v: v * 42 // 255), b.point(lambda v: v * 42 // 255), a))
for i, ang in enumerate([0, 72, 144, 216, 288]):
    rot = sp.rotate(-ang, expand=True, resample=Image.BICUBIC)
    bg.alpha_composite(rot, (90 - rot.size[0] // 2 + int(40 * math.cos(math.radians(ang))), 100 - rot.size[1] // 2 + int(40 * math.sin(math.radians(ang)))))
st = Image.open("kill_streak.png")
r, g, b, a = st.split()
ink = Image.merge("RGBA", (r.point(lambda v: v * 255 // 255), g.point(lambda v: v * 63 // 255), b.point(lambda v: v * 158 // 255), a))
bg.alpha_composite(ink.resize((360, 79)), (190, 60))
bg.save("preview.png")
print("ok")
