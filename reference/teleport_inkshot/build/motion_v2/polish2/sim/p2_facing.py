import sys, math
import p2
from p2 import *
names = sys.argv[1].split(',')
pitches = [float(x) for x in sys.argv[2].split(',')] if len(sys.argv) > 2 else [-12.0]
fps = int(sys.argv[3]) if len(sys.argv) > 3 else 60
for name in names:
    fn, kw = F.CANDS[name]
    for pitch in pitches:
        row = []
        worst = (0, None)
        for i in range(16):
            phi = 22.5 * i
            wf = 0.0
            for spot in SPOTS.values():
                for cursor in CURSORS:
                    fr, dt = open_frames(fn, gameplay_cf(spot, phi, pitch), cursor, fps, kw)
                    f, v, a = motion_metrics(fr, dt)
                    wf = max(wf, f)
            row.append(f'{wf:4.1f}')
            if wf > worst[0]:
                worst = (wf, phi)
        print(f'{name:12s} pitch {pitch:+5.0f} {fps}fps worst {worst[0]:5.1f} at {worst[1]:5.1f} | ' + ' '.join(row))
