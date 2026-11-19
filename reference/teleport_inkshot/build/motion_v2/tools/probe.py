import sys, numpy as np
from scipy import ndimage as ndi
from PIL import Image, ImageDraw
sys.path.insert(0, sys.argv[1]); from common import *
fs, ts = frame_list()
i = int(sys.argv[2])
g = load_gray(fs[i])
gm = ndi.gaussian_gradient_magnitude(g, 1.0)
loc = ndi.uniform_filter(gm, 11)
print('grad pct', np.percentile(loc, [10, 30, 50, 70, 90, 97]))
Image.fromarray(np.clip(loc*4, 0, 255).astype(np.uint8)).save(sys.argv[3])
