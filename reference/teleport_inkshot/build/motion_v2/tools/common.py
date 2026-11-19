import os, glob, re
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FR = os.path.join(ROOT, 'clip_frames')
def frame_list():
    fs = sorted(glob.glob(os.path.join(FR, 'f*.jpg')))
    ts = [float(re.search(r'_(\d+\.\d+)\.jpg', f).group(1)) for f in fs]
    return fs, np.array(ts)
def load_gray(f):
    return np.asarray(Image.open(f).convert('L'), dtype=np.float32)
def load_rgb(f):
    return np.asarray(Image.open(f).convert('RGB'), dtype=np.float32)
# UI boxes (x0,y0,x1,y1) at 1470x826, generous
UI_BOXES = [
    (35, 30, 145, 145),     # X close
    (535, 25, 935, 115),    # TonyBaloney card
    (1145, 28, 1445, 252),  # weapons panel
    (15, 368, 425, 462),    # Cintaro card
    (1045, 368, 1455, 462), # Roofus card
    (15, 712, 370, 808),    # Player card
    (590, 722, 880, 802),   # Spawn Point card
]
def ui_mask(shape, pad=0):
    m = np.zeros(shape, bool)
    for x0, y0, x1, y1 in UI_BOXES:
        m[max(0, y0-pad):y1+pad, max(0, x0-pad):x1+pad] = True
    return m
