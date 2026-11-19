# Fit the new teardrop's Bezier tail (k1, c2, k2) so its half-width follows the old drop's MEASURED proportions
# (drop_profile.py numbers, typed in below), then print the best values for make_textures.DROP.
import sys, os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
import numpy as np
import make_textures as M
meas = np.array([  # (v, half-width) of the old drop, every ~0.02 (drop_profile.py, 50 rows)
    (0.019, .0843), (0.041, .1160), (0.060, .1330), (0.081, .1515), (0.100, .1659), (0.119, .1775), (0.141, .1871),
    (0.160, .1948), (0.179, .2004), (0.200, .2030), (0.220, .2029), (0.241, .1993), (0.260, .1943), (0.279, .1877),
    (0.301, .1798), (0.320, .1719), (0.339, .1642), (0.360, .1553), (0.379, .1476), (0.401, .1392), (0.420, .1316),
    (0.439, .1247), (0.461, .1167), (0.480, .1102), (0.501, .1031), (0.520, .0968), (0.539, .0911), (0.561, .0849),
    (0.580, .0793), (0.599, .0741), (0.621, .0686), (0.640, .0638), (0.661, .0587), (0.680, .0542), (0.699, .0503),
    (0.721, .0455), (0.740, .0413), (0.759, .0377), (0.780, .0339), (0.800, .0305), (0.821, .0267), (0.840, .0233),
    (0.859, .0204), (0.881, .0172), (0.900, .0147), (0.919, .0118), (0.940, .0089), (0.959, .0063), (0.981, .0035)])
best = None
p = dict(M.DROP)
for cap in (2.0, 2.15, 2.3):
    for k1 in np.linspace(0.04, 0.30, 27):
        for c2 in np.linspace(0.0, 0.12, 25):
            for k2 in np.linspace(0.05, 0.50, 46):
                p.update(cap=cap, k1=k1, c2=c2, k2=k2)
                h = M.drop_halfwidth(p, meas[:, 0])
                err = float(np.sqrt(((h - meas[:, 1]) ** 2).mean()))
                if best is None or err < best[0]:
                    best = (err, cap, k1, c2, k2)
print("rms %.4f cap %.2f k1 %.3f c2 %.4f k2 %.3f" % best)
