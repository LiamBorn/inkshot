"""Run after prepare.py: the countdown ring (one colour, but blurred, so the planner didn't tint it) becomes a white
picture; plan_fixed.lua tints it #D8FFCA (Figma's colour), and the binder tints it red during the last 10 s."""
import re
import numpy as np
from PIL import Image
key = re.search(r'n="Ring",tint=\{[\d,]+\},img="(R\d+)"', open("plan.lua").read()).group(1)
p = "final/%s.png" % key
a = np.asarray(Image.open(p).convert("RGBA")).copy()
a[..., :3] = 255
Image.fromarray(a).save(p)
print("whitened", p)
