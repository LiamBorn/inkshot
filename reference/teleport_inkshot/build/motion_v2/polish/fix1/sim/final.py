"""the chosen Arc crane (a150, quintic lens/look/roll, quintic lead + smoothstep big turns from 60 deg, LeadMax 4) over
3 stages, gameplay pitches -12 / +30 / -50, framing + motion.  python3 final.py"""
import sys
import frame as F
from frame import *
KW = dict(ahead=150.0, pv='smoother', ph='mixQS', b0=math.radians(60), b1=math.radians(180), rho_max=4.0)
add_arc('ARC', **KW)
stages = {
    'Tidewater': dict(MinX=-100, MaxX=100, MinZ=-176, MaxZ=176, FloorY=0.0, RoofY=20.0),
    'TestArena': dict(MinX=-68, MaxX=68, MinZ=-100, MaxZ=100, FloorY=2.0, RoofY=24.0),
    'Wide': dict(MinX=-220, MaxX=220, MinZ=-60, MaxZ=60, FloorY=-4.0, RoofY=30.0),
}
for name, st in stages.items():
    F.STAGE = st
    F.FIT = C.fit(st, F.DOWN, 16 / 9)
    F.CORNERS = F.corners()
    F.BOX_CENTRE = np.array([(st['MinX'] + st['MaxX']) / 2, (st['FloorY'] + st['RoofY']) / 2, (st['MinZ'] + st['MaxZ']) / 2])
    zc = (st['MinZ'] + st['MaxZ']) / 2
    F.SPOTS = {'own base': (0, st['FloorY'] + 4, st['MaxZ'] - 26), 'middle': (0, st['FloorY'] + 4, zc), 'side': (st['MaxX'] * 0.8, st['FloorY'] + 4, st['MaxZ'] * 0.34)}
    rho = F.FIT['Distance'] * math.cos(math.radians(55)) / (150 * math.cos(math.radians(12)))
    print(f'##### {name}: fit distance {F.FIT["Distance"]:.0f}, raw lead {rho:.2f}')
    study_framing(['turn (live)', 'ARC'])
    study_motion(['turn (live)', 'ARC'], (60, 144))
