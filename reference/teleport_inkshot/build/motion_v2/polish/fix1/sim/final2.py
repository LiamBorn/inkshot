import sys
import frame as F
from frame import *
base = dict(ahead=150.0, pv='smoother', ph='mixQS', b1=math.radians(180))
variants = {
    'ARC a120 l96 m4 b60': dict(base, ahead=120.0, b0=math.radians(60), rho_max=4.0, lead_ahead=96.0),
    'ARC a130 l96 m4 b60': dict(base, ahead=130.0, b0=math.radians(60), rho_max=4.0, lead_ahead=96.0),
}
for n, kw in variants.items():
    add_arc(n, **kw)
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
    print(f'##### {name}')
    study_framing(list(variants))
    study_motion(list(variants), (60,))
