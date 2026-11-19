import sys
from frame import *
add_arc('arc a150', ahead=150.0, b0=math.radians(60), b1=math.radians(180))
add_arc('arc a150 quintic', ahead=150.0, b0=math.radians(60), b1=math.radians(180), prof='smoother')
add_arc('arc a120 quintic', ahead=120.0, b0=math.radians(60), b1=math.radians(180), prof='smoother')
add_arc('arc a200 lead120', ahead=200.0, lead_ahead=120.0, b0=math.radians(60), b1=math.radians(180))
add_arc('arc a250 lead120', ahead=250.0, lead_ahead=120.0, b0=math.radians(60), b1=math.radians(180))
add_arc('arc a250 lead150', ahead=250.0, lead_ahead=150.0, b0=math.radians(60), b1=math.radians(180))
names = [n for n in CANDS if n.startswith('arc')]
which = sys.argv[1] if len(sys.argv) > 1 else 'all'
if which in ('framing', 'all'):
    study_framing(names)
if which in ('motion', 'all'):
    study_motion(names, (60, 144))
