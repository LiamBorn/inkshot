import sys, os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
from PIL import Image
import numpy as np
for f in sys.argv[1:]:
    im = Image.open(f)
    a = np.asarray(im.convert("RGBA")).astype(float)
    rgb = a[..., :3]; al = a[..., 3]
    vis = al > 8
    print(os.path.basename(f), im.size, im.mode,
          "alpha>8: %.1f%%" % (100 * vis.mean()),
          "rgb mean (alpha-weighted): %s" % (np.round((rgb * al[..., None]).sum((0, 1)) / max(al.sum(), 1), 1)),
          "grey spread: %.1f" % (np.abs(rgb[..., 0] - rgb[..., 1]).max() if vis.any() else 0))
