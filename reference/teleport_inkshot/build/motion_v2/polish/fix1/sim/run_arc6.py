import sys
from frame import *
add_arc('arc a150 S b60', ahead=150.0, b0=math.radians(60), b1=math.radians(180))
for ah in (96.0, 120.0, 150.0):
    for b0 in (60, 90):
        add_arc(f'arc a{ah:.0f} vQ hQS b{b0}', ahead=ah, pv='smoother', ph='mixQS', b0=math.radians(b0), b1=math.radians(180))
names = [n for n in CANDS if n.startswith('arc')]
which = sys.argv[1] if len(sys.argv) > 1 else 'all'
if which in ('framing', 'all'):
    study_framing(names)
if which in ('motion', 'all'):
    study_motion(names, (60, 144))
