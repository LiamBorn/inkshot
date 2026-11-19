# Extra sounds for the "flow" mock-up video (preview/flow). Loaded by tools/sfx.py; every name starts with "flow_".
from sfx import *  # noqa: F401,F403  (sound, BANK, SR, lp, primitives)
import numpy as np


# The bed starts at GO! (19.56 s in the video). 2026-10-18 the 'YOUR INK' banner beat was folded into the splash, so the
# match after it plays SHIFT s earlier (flow.js CUT / SHIFT): splatted at 35.7 s, round over at 39.66 s.
SHIFT = 3.8


@sound("flow_music_bed", "flow video: music_loop tiled under the match (20.1 s), muffled + ducked while splatted, fades at round end")
def _():
    loop = np.asarray(BANK["music_loop"][1](), dtype=np.float64)
    D = 23.9 - SHIFT
    n = int(SR * D)
    x = np.tile(loop, int(np.ceil(n / len(loop))))[:n]
    t = np.arange(n) / SR
    duck = np.clip((t - (19.94 - SHIFT)) / 0.3, 0, 1)  # 0 -> 1 when the player is splatted (35.7 s in the video)
    x = x * (1 - duck) + lp(x, 700) * duck            # muffled while the death screen is up
    g = np.clip(t / 0.08, 0, 1) * (1 - 0.5 * duck) * np.clip((D - t) / 0.9, 0, 1)
    return x * g
