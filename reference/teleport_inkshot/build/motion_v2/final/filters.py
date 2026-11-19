"""Judge pass (motion v2 FINAL): compare look filters on the clip trace, a step, a mouse flick and the dynamic chase.
Reuses ../design_clip-match/{camv2,dyn,chase_dyn}.py.  python3 -I filters.py > filters.txt"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
CM = os.path.join(os.path.dirname(HERE), 'design_clip-match')
sys.path.insert(0, CM)
import numpy as np  # noqa: E402
import camv2 as C  # noqa: E402
import dyn as D  # noqa: E402
import chase_dyn as CD  # noqa: E402
import static as S  # noqa: E402
M = C.M

CANDS = [
    ('LIVE k42 c12', 42.0, 12.0, 0.0),
    ('safety-first w10', 100.0, 20.0, 0.0),
    ('feel-first-ish w9 t.045', 81.0, 18.0, 0.045),
    ('w14 t.04', 196.0, 28.0, 0.04),
    ('w16 t.035', 256.0, 32.0, 0.035),
    ('w16 t.04', 256.0, 32.0, 0.04),
    ('w18 t.035', 324.0, 36.0, 0.035),
    ('clip-match w20 t.03', 400.0, 40.0, 0.03),
]
BANK = 17.4


def flick(k, c, tau, fps=60, dur=0.12, amp_x=1.0):
    """Mouse flick: min-jerk 0 -> amp_x over `dur` s; bank angle (deg) trace."""
    goal_fn = lambda t: math.radians(BANK * C.curve(amp_x * CD.minjerk(t / dur), 0.7))  # noqa: E731
    t, p, v = D.run_scalar(goal_fn, k, c, tau, fps, 1.2)
    vd = np.degrees(v)
    acc = np.gradient(vd, 1 / fps)
    jerk = np.gradient(acc, 1 / fps)
    return float(np.abs(vd).max()), float(np.abs(acc).max()), float(np.abs(jerk[2:]).max())


if __name__ == '__main__':
    ideal = lambda tt: math.radians(BANK * C.curve(D.cur_clip(tt)[0], 0.7))  # noqa: E731
    print('filter: goal -> one-pole tau -> critically damped spring (k = w^2, c = 2w), 1/240 s sub-steps, 60 fps')
    print(f'{"candidate":26s} {"rmsClip":>7s} {"delay":>6s} | step0->0.8: {"t50":>5s} {"t90":>5s} {"t99":>5s} {"vpk":>5s} '
          f'{"apk":>6s} {"a1":>6s} | flick0->1 in 0.12s: {"vpk":>5s} {"apk":>6s} {"jpk":>8s} | fps30/144 diff')
    for name, k, c, tau in CANDS:
        t, p, _ = D.run_scalar(ideal, k, c, tau, 60, D.T1 + 0.3, D.T0)
        pd = np.degrees(p); idl = np.array([math.degrees(ideal(tt)) for tt in t]); msk = t <= D.T1
        rms = float(np.sqrt(np.mean((pd - idl)[msk] ** 2)))
        rd = D.best_delay(t[msk], pd[msk], lambda tt: math.degrees(ideal(tt)))
        sm = D.step_metrics(k, c, tau, math.radians(BANK * C.curve(0.8, 0.7)))
        fv, fa, fj = flick(k, c, tau)
        series = {}
        for fps in (30, 60, 144):
            tt, pp, _ = D.run_scalar(ideal, k, c, tau, fps, D.T1, D.T0)
            series[fps] = (tt, np.degrees(pp))
        grid = np.arange(D.T0 + 0.1, D.T1 - 0.05, 1 / 30)
        diffs = [np.abs(np.interp(grid, *series[a]) - np.interp(grid, *series[60])).max() for a in (30, 144)]
        print(f'{name:26s} {rms:7.2f} {rd[1]:6.3f} | {sm["t50"]:11.3f} {sm["t90"]:5.3f} {sm["t99"]:5.3f} {sm["vpeak"]:5.1f} '
              f'{sm["apeak"]:6.0f} {sm["a_first"]:6.0f} | {fv:19.1f} {fa:6.0f} {fj:8.0f} | {diffs[0]:.3f}/{diffs[1]:.3f}')
    print()
    print('dynamic chase (V2 look: bank 17.4, pitch 13, knee 0.7, pan 0.09): cursor glides 0.3 s onto each of 49 floor')
    print('markers (7x7) and stops; worst px between marker and cursor after the stop, and time back within 5 px')
    for name, k, c, tau in CANDS[3:]:
        L = dict(C.V2, SpringK=k, SpringC=c, Smooth=tau)
        row = []
        for an, W in [('16:9', 1920), ('4:3', 1440)]:
            for st_name in ('TidewaterPlaza', 'TestArena'):
                st = M.STAGES[st_name]
                f = M.fit(st, st['Down'], W / CD.H)
                worst, wt = 0.0, 0.0
                for world, rx, ry in S.stage_grid(f, st, n=7):
                    d0, dm, ts = CD.run(f, st, L, world, (rx, ry), W)
                    worst = max(worst, dm); wt = max(wt, ts)
                row.append(f'{st_name[:9]} {an} {worst:5.1f}px/{wt:.2f}s')
        print(f'  {name:22s} ' + ' | '.join(row))
