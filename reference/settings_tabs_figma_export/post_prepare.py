"""After prepare.py: the five tab plates (R2 = Tab1-4, R10 = Tab5) were exported white at the kit's 42 %; make them opaque
white so the binder can paint the selected tab white (ImageTransparency 0). plan_fixed.lua gives them imgT 0.58, so the
default look (dark at 42 %) is unchanged."""
from PIL import Image
import numpy as np
for key in ("R2", "R10"):
    im = Image.open(f"final/{key}.png").convert("RGBA"); a = np.asarray(im).astype(np.float32)
    before = a[..., 3].max()
    a[..., 3] = np.clip(a[..., 3] / 0.42, 0, 255); a[..., :3] = 255
    Image.fromarray(a.round().astype(np.uint8)).save(f"final/{key}.png")
    print(key, im.size, "alpha max", before, "->", a[..., 3].max())
