# Gold ground splat for the coin drop: a round ink splat (centre + round-ended arms, metaball-merged) with
# droplets; dark orange rim, gold body, light centre, white gloss. Usage: python3 make_splat.py <outdir> <preview.png>
from PIL import Image, ImageDraw, ImageFilter, ImageChops
import math, random, sys
random.seed(7)
N, S = 512, 2
W = N * S
c = W / 2
R = W * 0.5
m = Image.new("L", (W, W), 0)
d = ImageDraw.Draw(m)
def disc(x, y, r):
    d.ellipse([x - r, y - r, x + r, y + r], fill=255)
disc(c, c, 0.34 * R)
arms = 7
phase = random.random() * math.tau
for k in range(arms):
    a = phase + k / arms * math.tau + random.uniform(-0.25, 0.25)
    length = random.uniform(0.50, 0.66) * R
    end_r = random.uniform(0.085, 0.13) * R
    # the arm: discs along the line, shrinking then swelling into the round end
    steps = 24
    for i in range(steps + 1):
        t = i / steps
        dist = 0.2 * R + (length - 0.2 * R) * t
        width = (0.15 - 0.09 * math.sin(t * math.pi * 0.85)) * R
        if t > 0.85:
            width = max(width, end_r)
        disc(c + math.cos(a) * dist, c + math.sin(a) * dist, width * (1 - 0.25 * t) if t < 0.85 else end_r)
    # a droplet beyond some arms
    if random.random() < 0.7:
        dd = length + end_r + random.uniform(0.06, 0.12) * R
        disc(c + math.cos(a + random.uniform(-0.15, 0.15)) * dd, c + math.sin(a) * dd, random.uniform(0.05, 0.075) * R)
for k in range(4):
    a = random.random() * math.tau
    dd = random.uniform(0.55, 0.8) * R
    disc(c + math.cos(a) * dd, c + math.sin(a) * dd, random.uniform(0.045, 0.06) * R)
mask = m.filter(ImageFilter.GaussianBlur(S * 9)).point(lambda v: 255 if v > 118 else 0)
mask = mask.filter(ImageFilter.GaussianBlur(S * 1.2))
def shrink(msk, px, keep=245):
    return msk.filter(ImageFilter.GaussianBlur(px)).point(lambda v: 255 if v > keep else 0)
m_body = shrink(mask, 5 * S)
m_inner = shrink(mask, 18 * S).filter(ImageFilter.GaussianBlur(10 * S))
img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
img.paste(Image.new("RGBA", (W, W), (190, 88, 8, 255)), (0, 0), mask)
img.paste(Image.new("RGBA", (W, W), (255, 172, 18, 255)), (0, 0), m_body.filter(ImageFilter.GaussianBlur(S)))
img.paste(Image.new("RGBA", (W, W), (255, 224, 80, 255)), (0, 0), m_inner)
gloss = Image.new("L", (W, W), 0)
gd = ImageDraw.Draw(gloss)
gd.ellipse([c - 0.30 * R, c - 0.26 * R, c - 0.02 * R, c - 0.10 * R], fill=190)
for k in range(3):
    a = phase + k * 2.1
    x, y = c + math.cos(a) * 0.55 * R, c + math.sin(a) * 0.55 * R
    gd.ellipse([x - 0.035 * R, y - 0.025 * R, x + 0.035 * R, y + 0.025 * R], fill=150)
gloss = ImageChops.multiply(gloss.filter(ImageFilter.GaussianBlur(4 * S)), shrink(mask, 8 * S, 200))
img.paste(Image.new("RGBA", (W, W), (255, 255, 236, 255)), (0, 0), gloss)
img = img.resize((N, N), Image.LANCZOS)
img.save(sys.argv[1] + "/coin_splat_512.png")
img.resize((256, 256), Image.LANCZOS).save(sys.argv[1] + "/coin_splat_256.png")
bg = Image.new("RGBA", (N, N), (60, 66, 80, 255)); bg.alpha_composite(img); bg.save(sys.argv[2])
print("ok")
