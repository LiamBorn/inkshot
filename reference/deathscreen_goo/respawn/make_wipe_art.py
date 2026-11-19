"""Respawn wipe art (2026-10-07, the user's reference video): a full cover with a soft, blobby hole in the middle
and the glow around the hole's rim.

  wipe_hole.png   1024 x 1024 white, opaque outside a soft blob hole of radius R0 (of the half-size); painted
                  with the player's ink at runtime (ImageColor3)
  wipe_glow.png   1024 x 1024 white glow hugging the hole's rim, mostly on its inside (stays white)
  wipe_preview.png  both over a grey "scene", in lime

The blob: r(theta) = R0 * (1 + 0.06 sin(3 theta + 1.1) + 0.04 sin(5 theta + 2.3) + 0.025 sin(8 theta + 0.4)).
GooWipe.lua uses R0 and the smallest radius factor (1 - 0.06 - 0.04 - 0.025) to know when the screen is clear.
"""
import math
import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
N = 1024
R0 = 0.5  # hole radius, as a fraction of the half-size
EDGE = 0.035  # soft edge half-width (same units)
GLOW_IN, GLOW_OUT = 0.045, 0.02  # glow falloff inside / outside the rim (a narrow rim: the view stays clear)


def blob(theta):
    return 1 + 0.06 * math.sin(3 * theta + 1.1) + 0.04 * math.sin(5 * theta + 2.3) + 0.025 * math.sin(8 * theta + 0.4)


def smoothstep(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


hole = Image.new("RGBA", (N, N), (255, 255, 255, 255))
glow = Image.new("RGBA", (N, N), (255, 255, 255, 0))
ph, pg = hole.load(), glow.load()
half = N / 2
for y in range(N):
    for x in range(N):
        dx, dy = (x + 0.5 - half) / half, (y + 0.5 - half) / half
        dist = math.hypot(dx, dy)
        edge = R0 * blob(math.atan2(dy, dx))
        ph[x, y] = (255, 255, 255, int(round(255 * smoothstep(edge - EDGE, edge + EDGE, dist))))
        d = dist - edge
        falloff = GLOW_IN if d < 0 else GLOW_OUT
        pg[x, y] = (255, 255, 255, int(round(225 * math.exp(-(d / falloff) ** 2))))
hole.save(os.path.join(HERE, "wipe_hole.png"))
glow.save(os.path.join(HERE, "wipe_glow.png"))

scene = Image.new("RGBA", (N, N), (120, 130, 140, 255))
lime = (178, 240, 44)
r, g, b, a = hole.split()
tinted = Image.merge("RGBA", (r.point(lambda v: v * lime[0] // 255), g.point(lambda v: v * lime[1] // 255), b.point(lambda v: v * lime[2] // 255), a))
scene.alpha_composite(tinted)
scene.alpha_composite(glow)
scene.convert("RGB").resize((512, 512)).save(os.path.join(HERE, "wipe_preview.png"))
print("min radius factor", 1 - 0.06 - 0.04 - 0.025)
