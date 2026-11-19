"""Python port numbers for the chosen Arc crane (cross-check for the Studio measurements). python3 final_python.py > final_python.txt"""
import specsim as S
import frame as F
from frame import *
F.CANDS['ARC'] = (blend_arc, dict(S.KW))
print('Arc crane: Ahead 150, TipMax 4, LeadFrom 96, LeadMax 4, BigTurn 60, FullTurn 180; lens / look / roll / fov on craneEase (quintic), big-turn heading on craneWeight')
print()
study_framing(['lookat (pre-polish)', 'turn (live)', 'ARC'])
study_motion(['lookat (pre-polish)', 'turn (live)', 'ARC'], (30, 60, 144))
print()
for pitch in (30.0, -50.0):
    for name in ('turn (live)', 'ARC'):
        fn, kw = F.CANDS[name]
        wf = wv = wa = 0
        for spot in SPOTS.values():
            for i in range(16):
                for cursor in CURSORS:
                    fr, dt = open_frames(fn, gameplay_cf(spot, 22.5 * i, pitch), cursor, 60, kw)
                    f, v, a = motion_metrics(fr, dt)
                    wf, wv, wa = max(wf, f), max(wv, v), max(wa, a)
        print(f'gameplay pitch {pitch:+.0f}, {name}: worst frame {wf:.1f} deg, peak {wv:.0f} deg/s, {wa:.0f} deg/s^2 (60 fps)')
