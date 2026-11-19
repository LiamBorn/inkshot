import sys
from frame import *
add_frame('frame S ahead150 b110-160', ahead=150.0, param='smooth')
for ah in (96.0, 150.0, 250.0):
    for b0, b1 in ((90, 180), (60, 180)):
        add_arc(f'arc a{ah:.0f} b{b0}-{b1}', ahead=ah, b0=math.radians(b0), b1=math.radians(b1))
names = [n for n in CANDS]
which = sys.argv[1] if len(sys.argv) > 1 else 'all'
if which in ('framing', 'all'):
    study_framing(names)
if which in ('motion', 'all'):
    study_motion(names, (60,))
