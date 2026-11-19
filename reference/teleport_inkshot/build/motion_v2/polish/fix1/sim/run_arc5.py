import sys
from frame import *
B = dict(b0=math.radians(60), b1=math.radians(180))
add_arc('arc a150 S', ahead=150.0, **B)
add_arc('arc a48 vE hS', ahead=48.0, pv='e', ph='smooth', **B)
add_arc('arc a96 vE hS', ahead=96.0, pv='e', ph='smooth', **B)
add_arc('arc a150 vE hS', ahead=150.0, pv='e', ph='smooth', **B)
add_arc('arc a150 vQ hS', ahead=150.0, pv='smoother', ph='smooth', **B)
add_arc('arc a96 vQ hS', ahead=96.0, pv='smoother', ph='smooth', **B)
names = [n for n in CANDS if n.startswith('arc')]
which = sys.argv[1] if len(sys.argv) > 1 else 'all'
if which in ('framing', 'all'):
    study_framing(names)
if which in ('motion', 'all'):
    study_motion(names, (60, 144))
