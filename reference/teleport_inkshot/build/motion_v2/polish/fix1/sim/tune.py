import sys
import specsim as S
from frame import *
variants = {
    'm4 b60 tip5': dict(rho_max=4.0, b0=math.radians(60), tip_max=5.0),
    'm4 b60 tip4': dict(rho_max=4.0, b0=math.radians(60), tip_max=4.0),
    'm4 b60 tip3.5': dict(rho_max=4.0, b0=math.radians(60), tip_max=3.5),
    'm4 b45 tip4 a120': dict(rho_max=4.0, b0=math.radians(45), tip_max=4.0, ahead=120.0),
}
base = dict(S.KW)
for name, extra in variants.items():
    KW = dict(base, **extra)
    parts = []
    for pitch in (30.0, -12.0, -50.0):
        wf = wv = wa = 0
        for spot in SPOTS.values():
            for i in range(16):
                for cursor in CURSORS:
                    fr, dt = open_frames(blend_arc, gameplay_cf(spot, 22.5 * i, pitch), cursor, 60, KW)
                    f, v, a = motion_metrics(fr, dt)
                    wf, wv, wa = max(wf, f), max(wv, v), max(wa, a)
        parts.append(f'p{pitch:+.0f}: {wv:.0f}/{wa:.0f}')
    S.KW = KW
    import io, contextlib
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        S.framing_spec()
    fr_txt = ' '.join(l.split(':')[1].split('centre')[0].strip() for l in buf.getvalue().strip().splitlines())
    S.KW = base
    print(f'{name}: ' + ' | '.join(parts) + ' || framing ' + fr_txt, flush=True)
