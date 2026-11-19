import math, sys
import frame_fix1 as F
from frame_fix1 import *
from p2c import blend_fr, R
from p2d import KW
F.CANDS['FR'] = (blend_fr, KW)
study_launch(['FR'], (60,), seeded=False, n_facing=24, cursors=[(0.0, 0.0), (1.0, 0.0)])
study_launch(['FR'], (30, 60, 144), seeded=True, n_facing=24, cursors=[(0.0, 0.0), (1.0, 0.0)])
