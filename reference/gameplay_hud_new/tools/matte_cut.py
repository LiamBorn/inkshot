# Cuts transparent pictures out of the black/white matte sheet exported from Figma (figma/matte_3x.png).
# alpha = 1 - (W - B)/255, rgb = B / alpha   (B = over black, W = over white)
import json, sys
import numpy as np
from PIL import Image
import os
S = 3; WHALF = int(os.environ.get("WHALF", "1400"))
boxes = json.loads(sys.argv[1]); out = sys.argv[2]
im = np.asarray(Image.open(os.environ.get("SHEET", "figma/matte_3x.png")).convert("RGB")).astype(np.float32)
offs = {}
for k, (x, y, w, h) in boxes.items():
    pad = int(__import__("os").environ.get("PAD", "2"))
    x0, y0, x1, y1 = (x - pad) * S, (y - pad) * S, (x + w + pad) * S, (y + h + pad) * S
    B = im[y0:y1, x0:x1]; Wt = im[y0:y1, x0 + WHALF * S:x1 + WHALF * S]
    a = 1 - (Wt - B).mean(axis=2) / 255.0
    a = np.clip(a, 0, 1)
    rgb = np.where(a[..., None] > 1e-3, B / np.maximum(a[..., None], 1e-3), 0)
    rgba = np.dstack([np.clip(rgb, 0, 255), a * 255]).astype(np.uint8)
    img = Image.fromarray(rgba)
    bb = img.getbbox(); img = img.crop(bb) if bb else img
    img.save(f"{out}/{k}.png"); offs[k] = [round(-pad + (bb[0] if bb else 0) / S, 2), round(-pad + (bb[1] if bb else 0) / S, 2), round(img.size[0] / S, 2), round(img.size[1] / S, 2)]

import json as _j; open(f"{out}/offsets.json","w").write(_j.dumps(offs, indent=1)); print(_j.dumps(offs))
