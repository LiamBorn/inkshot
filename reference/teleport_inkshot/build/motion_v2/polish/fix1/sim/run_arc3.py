import sys
from frame import *
for ah in (96.0, 120.0, 150.0):
    add_arc(f'arc a{ah:.0f} b60-180', ahead=ah, b0=math.radians(60), b1=math.radians(180))
names = [n for n in CANDS if n.startswith('arc') or n == 'turn (live)']
which = sys.argv[1] if len(sys.argv) > 1 else 'all'
if which in ('framing', 'all'):
    study_framing(names)
if which in ('motion', 'all'):
    study_motion(names, (30, 60, 144))
if which in ('launch', 'all'):
    study_launch(['turn (live)', 'arc a150 b60-180'], (60,), seeded=False, n_facing=24, cursors=[(0.0, 0.0)])
    study_launch(['turn (live)', 'arc a150 b60-180'], (60,), seeded=True, n_facing=24, cursors=[(0.0, 0.0)])
