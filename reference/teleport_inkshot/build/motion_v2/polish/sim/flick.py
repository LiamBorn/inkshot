"""Look aim: mouse flick slew limit and the pad's lighter spring.  python3 flick.py > flick.txt"""
import math
import os
import sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cam as C  # noqa: E402

STAGE = C.STAGES['Tidewater']
FIT = C.fit(STAGE, np.array([0.0, 0.0, 1.0]), 16 / 9)
BANK = math.degrees(C.V2['Bank'])


def minjerk(u):
    u = min(1.0, max(0.0, u))
    return u * u * u * (10 - 15 * u + 6 * u * u)


def slew(aim, target, dt, rate):
    if rate is None:
        return target
    d = target - aim
    m = np.linalg.norm(d)
    lim = rate * dt
    return target if m <= lim else aim + d * (lim / m)


def simulate(cursor_fn, fps, seconds, rate=None, k=256.0, c=32.0, tau=0.04, start=(0.0, 0.0)):
    dt = 1 / fps
    look = C.new_look()
    aim = np.array(start, float)
    g0 = C.look_goal(FIT, tuple(aim))
    for _ in range(600):  # settled at the start
        look = C.step_look(look, g0, 1 / 120, k, c, tau)
    ts, banks, Rs, aims = [], [], [], []
    prev = C.look_pose(FIT, look['P'])[0].R
    for i in range(int(round(seconds * fps))):
        t = (i + 1) * dt
        target = np.array(cursor_fn(t), float)
        aim = slew(aim, target, dt, rate)
        look = C.step_look(look, C.look_goal(FIT, tuple(aim)), dt, k, c, tau)
        R = C.look_pose(FIT, look['P'])[0].R
        ts.append(t)
        banks.append(math.degrees(look['P']['Bank']))
        Rs.append(R)
        aims.append(aim.copy())
    return np.array(ts), np.array(banks), [prev] + Rs, np.array(aims)


def rates(Rs, dt):
    w = [C.rot_vec(a, b) / dt for a, b in zip(Rs, Rs[1:])]
    sp = np.degrees([np.linalg.norm(x) for x in w])
    ac = np.degrees([np.linalg.norm(b - a) / dt for a, b in zip(w, w[1:])])
    return sp, ac


def flick_metrics(rate, fps, dur=0.1, k=256.0, c=32.0, tau=0.04):
    fn = lambda t: (-1 + 2 * minjerk(t / dur), 0.0)  # noqa: E731
    ts, banks, Rs, _ = simulate(fn, fps, 1.6, rate, k, c, tau, start=(-1.0, 0.0))
    sp, ac = rates(Rs, 1 / fps)
    b0, b1 = -BANK * 0.85, BANK * 0.85
    frac = (banks - b0) / (b1 - b0)
    t90 = ts[np.argmax(frac >= 0.9)]
    t99 = ts[np.argmax(frac >= 0.99)]
    return sp.max(), ac.max(), t90, t99, banks, ts


def move_metrics(rate, fps, amp, dur):
    fn = lambda t: (amp * minjerk(t / dur), 0.0)  # noqa: E731
    ts, banks, _, _ = simulate(fn, fps, 1.2, rate)
    goal = BANK * C.curve(amp)
    t90 = ts[np.argmax(banks >= 0.9 * goal)]
    return t90


def pad_metrics(k, c, tau, fps, push=0.6, speed=1.5):
    """Stick full right from x 0 for `push` s (the ring moves `speed` units/s, then stops dead)."""
    fn = lambda t: (min(t, push) * speed, 0.0)  # noqa: E731
    ts, banks, Rs, _ = simulate(fn, fps, push + 1.0, None, k, c, tau)
    ring = np.array([BANK * C.curve(min(t, push) * speed) for t in ts])
    trail = np.abs(ring - banks)
    moving = ts <= push
    final = ring[-1]
    after = ts > push
    off = np.abs(banks - final)
    # frames after the stop until within 0.1 deg of the ring (and staying)
    idx = np.where(after)[0]
    settle = None
    for j in idx:
        if np.all(off[j:] <= 0.1):
            settle = j - idx[0] + 1
            break
    glide = (banks[idx[-1]] - banks[idx[0] - 1])  # deg still travelled after the stick stopped
    sp, ac = rates(Rs, 1 / fps)
    return trail[moving].max(), settle, abs(final - banks[idx[0] - 1]), ac.max()


if __name__ == '__main__':
    print('== mouse flick edge to edge (x -1 -> +1 min-jerk in 0.1 s), Tidewater 16:9; rendered stage pose rotation')
    print(f'{"slew (units/s)":>15s} {"fps":>4s} {"peak deg/s":>10s} {"peak deg/s^2":>12s} {"t90 s":>6s} {"t99 s":>6s}')
    for rate in (None, 2.0, 2.2, 2.4, 2.6, 3.0):
        for fps in (30, 60, 144):
            v, a, t90, t99, _, _ = flick_metrics(rate, fps)
            print(f'{str(rate):>15s} {fps:4d} {v:10.1f} {a:12.0f} {t90:6.3f} {t99:6.3f}')
    print()
    print('== flick 30 vs 144 fps bank difference (deg, worst over 1.6 s, on a 1/240 grid)')
    for rate in (None, 2.4):
        _, _, _, _, b30, t30 = flick_metrics(rate, 30)
        _, _, _, _, b144, t144 = flick_metrics(rate, 144)
        grid = np.arange(0.05, 1.5, 1 / 240)
        print(f'  slew {rate}: {np.abs(np.interp(grid, t30, b30) - np.interp(grid, t144, b144)).max():.3f}')
    print()
    print('== normal moves (min-jerk) at 60 fps: time to 90 % of the bank goal, no slew vs slew')
    for amp, dur in ((0.3, 0.3), (0.5, 0.4), (0.5, 0.25), (0.7, 0.35), (0.4, 0.15)):
        base = move_metrics(None, 60, amp, dur)
        row = [f'{amp} in {dur} s (peak {amp / dur * 1.875:.2f} u/s): none {base:.3f}']
        for rate in (2.0, 2.4, 3.0):
            row.append(f'{rate}: {move_metrics(rate, 60, amp, dur):.3f} (+{move_metrics(rate, 60, amp, dur) - base:.3f})')
        print('  ' + ' | '.join(row))
    print()
    print('== pad: stick full right 0.6 s (ring 1.5 units/s, 0 -> 0.9), then released; 60 fps unless noted')
    print(f'{"filter":24s} {"fps":>4s} {"trail deg":>9s} {"settle frames":>13s} {"glide deg":>9s} {"peak deg/s^2":>12s}')
    for name, k, c, tau in (('mouse w16 t.04', 256, 32, 0.04), ('w24 t0', 576, 48, 0), ('w28 t0', 784, 56, 0),
                            ('w32 t0', 1024, 64, 0), ('w40 t0', 1600, 80, 0), ('w32 t.01', 1024, 64, 0.01)):
        for fps in (30, 60, 144):
            tr, st, gl, ac = pad_metrics(k, c, tau, fps)
            print(f'{name:24s} {fps:4d} {tr:9.2f} {str(st):>13s} {gl:9.2f} {ac:12.0f}')
