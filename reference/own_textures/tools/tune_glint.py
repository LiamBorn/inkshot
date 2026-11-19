# Tune the glint's lighting so frame 1 (the only frame the game shows) has the old speck's mean grey (0.926)
# with a soft top-left to bottom-right gradient.
import sys, os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
import numpy as np
import make_textures as M
p = dict(M.GLINT)
best = None
for amb in np.linspace(0.30, 0.60, 13):
    for dif in np.linspace(0.30, 0.70, 9):
        for spec in (0.25, 0.35, 0.45):
            p.update(ambient=amb, diffuse=dif, spec=spec, ss=2)
            l, a = M.glint_frame(p, 0.0)
            m = a > 0.5
            mean = float((l * a).sum() / a.sum())
            n = l.shape[0]
            tl = float(l[: n // 2, : n // 2][m[: n // 2, : n // 2]].mean())
            br = float(l[n // 2:, n // 2:][m[n // 2:, n // 2:]].mean())
            score = abs(mean - 0.926) + 0.5 * abs((tl - br) - 0.12)
            if best is None or score < best[0]:
                best = (score, amb, dif, spec, mean, tl, br)
print("ambient %.3f diffuse %.3f spec %.2f -> mean %.3f top-left %.3f bottom-right %.3f" % best[1:])
