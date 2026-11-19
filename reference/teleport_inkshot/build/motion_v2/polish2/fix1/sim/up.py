"""Polish 2 fix round 1: the "Framed" crane's look-up handling (Crane.UpFrom / UpTo).  python3 -I up.py <study>
Spec-faithful replays of MapDiorama.spec's crane framing test and turns-once test, on the Python port of framedBlend
(polish2/sim/p2c.blend_fr = framedBlend, checked to the digit in polish 2), with variants of the pitch handling."""
import math
import os
import sys
from multiprocessing import Pool

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.normpath(os.path.join(HERE, '..', '..', 'sim')))  # polish2/sim (cam.py, frame_fix1.py)
import cam as C  # noqa: E402
import frame_fix1 as F  # noqa: E402
from frame_fix1 import euler_yxz, from_yxz, wrap, crane_weight, crane_pos  # noqa: E402

R = math.radians
TAU = 2 * math.pi
OPEN_TIME, CLOSE_TIME = 0.42, 0.34
STAGES = {
    'Tidewater': dict(MinX=-100, MaxX=100, MinZ=-176, MaxZ=176, FloorY=0.0, RoofY=20.0),
    'TestArena': dict(MinX=-68, MaxX=68, MinZ=-100, MaxZ=100, FloorY=2.0, RoofY=24.0),
}
FITS = {name: C.fit(st, np.array([0.0, 0.0, 1.0]), 16 / 9) for name, st in STAGES.items()}


def step_open(k, held, dt):
    if held:
        return min(1.0, k + dt / OPEN_TIME)
    return max(0.0, k - dt / CLOSE_TIME)


def crane_dt(dt, opening):
    return min(dt, 1 / 20) if opening else dt


def gameplay_facing(spot, heading_deg, pitch_deg=-12.0):
    h = R(heading_deg)
    p = R(pitch_deg)
    flat = np.array([-math.sin(h), 0.0, -math.cos(h)])
    eye = np.asarray(spot, float) + np.array([0, 5.0, 0]) - flat * 11
    return C.look_at(eye, eye + flat * math.cos(p) + np.array([0, math.sin(p), 0]))


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ the crane
def blend(g, s, look, e, turn=None, mode='even', up0=R(-15), up1=R(30), lead_max=4.0, big0=R(90), big1=R(135),
          ahead=48.0, cap=0.0, kd=0.3, kl=0.5, span=None, ha=None, hb=None, **_):
    """framedBlend (live = mode 'even', up0 -15, up1 30) with variants of the look-up handling."""
    t = min(1.0, max(0.0, e))
    gp, gy, gr = euler_yxz(g.R)
    sp, sy, sr = euler_yxz(s.R)
    heading = wrap(sy - gy)
    if t <= 0:
        return g, heading
    if t >= 1:
        return s, heading
    if turn is not None:
        heading += TAU * round((turn - heading) / TAU)
    a3 = g.look * ahead
    if mode == 'ramp' and gp > cap:
        # the look-ahead point rotates down to `cap` above the horizon over the crane's first k_d of open factor
        pe = gp - (gp - cap) * smooth(0.0, kd, C.uneased(t))
        a3 = ahead * np.array([-math.sin(gy) * math.cos(pe), math.sin(pe), -math.cos(gy) * math.cos(pe)])
    b3 = np.asarray(look, float) - s.p
    near, wide = math.hypot(a3[0], a3[2]), math.hypot(b3[0], b3[2])
    size = min(abs(heading), math.pi)
    w = crane_weight(t)
    big = smooth(big0, big1, abs(heading))
    lead = max(near, wide / lead_max)
    if size > 1e-6:
        along = min(1.0, math.atan2(t * wide * math.sin(size), (1 - t) * lead + t * wide * math.cos(size)) / size)
    else:
        along = t * wide / max((1 - t) * lead + t * wide, 1e-9)
    along = along + (w - along) * big
    chord = math.sqrt(max(0.0, ((1 - t) * near) ** 2 + (t * wide) ** 2 + 2 * (1 - t) * t * near * wide * math.cos(size)))
    flat = chord + ((1 - t) * near + t * wide - chord) * big
    D = s.p[1] - g.p[1]
    rise = (1 - t) * a3[1] + t * b3[1] - D * C.RISE * t * (1 - t)
    pitch = math.atan2(rise, flat)
    even = gp + (sp - gp) * w
    if mode == 'even':
        up = smooth(up0, up1, gp)
        if up > 0:
            pitch = pitch + (even - pitch) * up
    elif mode in ('none', 'ramp'):
        pass
    elif mode == 'lead':
        # a gameplay view looking up tips toward the stage pose's pitch by kL of open factor (smoothstep), blended in by
        # smooth(up0, up1, gameplay pitch)
        up = smooth(up0, up1, gp)
        if up > 0:
            klv = kl * max(1.0, abs(sp - gp) / span) if span else kl
            kk = C.uneased(t)
            tip = gp + (sp - gp) * smooth(0.0, klv, kk)
            if ha is not None:
                up = up * (1 - smooth(ha * klv, hb * klv, kk))  # hand back to the look-at pitch
            pitch = pitch + (tip - pitch) * up
    elif mode == 'min':
        # never look higher than the even tip once the gameplay view looks up (a softened min)
        up = smooth(up0, up1, gp)
        if up > 0:
            pitch = pitch + (min(pitch, even) - pitch) * up
    else:
        raise ValueError(mode)
    roll = gr + wrap(sr - gr) * w
    return C.CF(from_yxz(pitch, gy + heading * along, roll), crane_pos(g, s, t)), heading


# ------------------------------------------------------------------ spec replays
def turn_between(Ra, Rb):
    return C.rot_angle(Ra, Rb)


def turns_run(kw, stage, spot, heading, pitch, cursor, fps):
    """MapDiorama.spec 'the crane turns once': open, hold 0.3 s, close; settled goal; turn fed back."""
    f = FITS[stage]
    dt = 1 / fps
    goal = C.look_goal(f, cursor)
    g = gameplay_facing(spot, heading, pitch)
    open_frames = math.ceil((OPEN_TIME + 0.3) * fps)
    k, since, turn = 0.0, None, None
    last = None
    last_spin = None
    speed = accel = 0.0
    for frame in range(1, open_frames + math.ceil((CLOSE_TIME + 0.05) * fps) + 1):
        opening = frame <= open_frames
        k = step_open(k, opening, crane_dt(dt, opening))
        if since is not None:
            since += dt
        elif k >= 1:
            since = 0.0
        pose, look = C.look_pose(f, goal, C.crane_orbit(k, since))
        cf, turn = blend(g, pose, look, C.ease(k), turn, **kw)
        if last is not None:
            spin = C.rot_vec(last.R, cf.R) / dt
            speed = max(speed, turn_between(last.R, cf.R) / dt)
            if last_spin is not None:
                accel = max(accel, np.linalg.norm(spin - last_spin) / dt)
            last_spin = spin
        last = cf
        if k <= 0 and not opening:
            break
    return math.degrees(speed), math.degrees(accel)


def spec_spots(stage):
    st = STAGES[stage]
    return [np.array([0, st['FloorY'] + 4, st['MaxZ'] - 26.0]),
            np.array([0, st['FloorY'] + 4, (st['MinZ'] + st['MaxZ']) / 2]),
            np.array([st['MaxX'] * 0.8, st['FloorY'] + 4, st['MaxZ'] * 0.34])]


def corners(st):
    return [np.array([x, y, z], float) for x in (st['MinX'], st['MaxX']) for z in (st['MinZ'], st['MaxZ'])
            for y in (st['FloorY'], st['RoofY'])]


def framing_run(kw, stage, spot, heading, pitch, cursor, fps=60):
    """MapDiorama.spec 'keeps the stage in frame': the open only, k >= 0.25 box share, centre on screen from k 0.4."""
    st = STAGES[stage]
    f = FITS[stage]
    dt = 1 / fps
    cs = corners(st)
    centre = np.array([(st['MinX'] + st['MaxX']) / 2, (st['FloorY'] + st['RoofY']) / 2, (st['MinZ'] + st['MaxZ']) / 2])
    goal = C.look_goal(f, cursor)
    g = gameplay_facing(spot, heading, pitch)
    k = 0.0
    boxed = counted = off = 0
    lowest = 9.0
    rows = []
    while True:
        k = step_open(k, True, crane_dt(dt, True))
        if k >= 1:
            break
        pose, look = C.look_pose(f, goal, C.crane_orbit(k, None))
        e = C.ease(k)
        cf, _ = blend(g, pose, look, e, None, **kw)
        fov = 70 + (C.FOV - 70) * e
        if k >= 0.25:
            counted += 1
            ok = True
            for p in cs:
                x, y, front = F.project(cf, fov, 16 / 9, p)
                if not front or abs(x) > 1 or abs(y) > 1:
                    ok = False
                    break
            boxed += ok
        x, y, front = F.project(cf, fov, 16 / 9, centre)
        if k >= 0.4:
            if not front or abs(x) > 1 or abs(y) > 1:
                off += 1
            lowest = min(lowest, y if front else -9)
        rows.append((k, x, y, front))
    return boxed, counted, off, lowest


GROUPS = {'way': (0, 22.5, -22.5, 45, -45), 'side': (90, -90)}


def framing_job(args):
    kw, stage, pitch, group = args
    boxed = counted = off = 0
    low = 9.0
    for spot in spec_spots(stage):
        for heading in GROUPS[group]:
            for cursor in ((0.0, 0.0), (1.0, 0.0)):
                b, c, o, lw = framing_run(kw, stage, spot, heading, pitch, cursor)
                boxed += b
                counted += c
                off += o
                low = min(low, lw)
    return stage, pitch, group, boxed / counted, off, low


SPOTS3 = [np.array([0, 4, 150.0]), np.array([0, 4, 0.0]), np.array([80, 4, 60.0])]
CURSORS3 = [(0.0, 0.0), (1.0, 0.0), (-0.8, -0.6)]


def turns_job(args):
    kw, pitch, i, fps = args
    sp = ac = 0.0
    for spot in SPOTS3:
        for cursor in CURSORS3:
            s, a = turns_run(kw, 'Tidewater', spot, 22.5 * i, pitch, cursor, fps)
            sp, ac = max(sp, s), max(ac, a)
    return pitch, i, fps, sp, ac


def framing_table(kw, pool, pitches, stages=('Tidewater', 'TestArena')):
    jobs = [(kw, st, p, gname) for st in stages for p in pitches for gname in GROUPS]
    out = pool.map(framing_job, jobs)
    lines = []
    for st in stages:
        cells = []
        for p in pitches:
            way = [r for r in out if r[0] == st and r[1] == p and r[2] == 'way'][0]
            side = [r for r in out if r[0] == st and r[1] == p and r[2] == 'side'][0]
            cells.append(f'{p:+5.1f}: {way[3] * 100:4.1f}/{side[3] * 100:4.1f}% off {way[4]}/{side[4]}')
        lines.append(f'  {st:9s} ' + ' | '.join(cells))
    return out, lines


def turns_table(kw, pool, pitches, fpss=(30, 60, 144)):
    jobs = [(kw, p, i, fps) for fps in fpss for p in pitches for i in range(16)]
    out = pool.map(turns_job, jobs)
    lines = []
    for fps in fpss:
        cells = []
        for p in pitches:
            rows = [r for r in out if r[0] == p and r[2] == fps]
            sp = max(r[3] for r in rows)
            ac = max(r[4] for r in rows)
            way = max(r[3] for r in rows if r[1] == 0)
            cells.append(f'{p:+4.0f}: {sp:5.0f} ({sp / fps:4.1f}deg) a{ac / 1000:4.1f}k w{way:4.0f}')
        lines.append(f'  {fps:3d}fps ' + ' | '.join(cells))
    return out, lines


CANDS = {
    'leadh .45 90 .7-1.2': dict(mode='lead', kl=0.45, span=R(90), ha=0.7, hb=1.2, up0=R(-15), up1=R(30)),
    'leadh .45 90 .8-1.4': dict(mode='lead', kl=0.45, span=R(90), ha=0.8, hb=1.4, up0=R(-15), up1=R(30)),
    'leadh .45 90 1-1.6': dict(mode='lead', kl=0.45, span=R(90), ha=1.0, hb=1.6, up0=R(-15), up1=R(30)),
    'leadv .4 90': dict(mode='lead', kl=0.4, span=R(90), up0=R(-15), up1=R(30)),
    'leadv .45 80': dict(mode='lead', kl=0.45, span=R(80), up0=R(-15), up1=R(30)),
    'leadv .5 90': dict(mode='lead', kl=0.5, span=R(90), up0=R(-15), up1=R(30)),
    'leadv .5 100': dict(mode='lead', kl=0.5, span=R(100), up0=R(-15), up1=R(30)),
    'leadv .45 90': dict(mode='lead', kl=0.45, span=R(90), up0=R(-15), up1=R(30)),
    'lead .5 -15/30': dict(mode='lead', kl=0.5, up0=R(-15), up1=R(30)),
    'lead .45 -15/30': dict(mode='lead', kl=0.45, up0=R(-15), up1=R(30)),
    'lead .6 -15/30': dict(mode='lead', kl=0.6, up0=R(-15), up1=R(30)),
    'lead .5 0/30': dict(mode='lead', kl=0.5, up0=R(0), up1=R(30)),
    'lead .5 -5/20': dict(mode='lead', kl=0.5, up0=R(-5), up1=R(20)),
    'ramp0 .2': dict(mode='ramp', cap=0.0, kd=0.2),
    'ramp0 .25': dict(mode='ramp', cap=0.0, kd=0.25),
    'ramp0 .3': dict(mode='ramp', cap=0.0, kd=0.3),
    'ramp0 .35': dict(mode='ramp', cap=0.0, kd=0.35),
    'ramp5 .3': dict(mode='ramp', cap=R(5), kd=0.3),
    'ramp-5 .3': dict(mode='ramp', cap=R(-5), kd=0.3),
    'live -15/30': dict(mode='even', up0=R(-15), up1=R(30)),
    'none': dict(mode='none'),
    'even 15/60': dict(mode='even', up0=R(15), up1=R(60)),
    'even 10/45': dict(mode='even', up0=R(10), up1=R(45)),
    'even 20/70': dict(mode='even', up0=R(20), up1=R(70)),
}

if __name__ == '__main__':
    study = sys.argv[1] if len(sys.argv) > 1 else 'framing'
    names = sys.argv[2].split(',') if len(sys.argv) > 2 else list(CANDS)
    with Pool(8) as pool:
        for name in names:
            kw = CANDS[name]
            print(f'== {name} {kw}', flush=True)
            if study in ('framing', 'both'):
                _, lines = framing_table(kw, pool, (-12.0, -6.9, 0.0, 10.0, 20.0, 30.0, 45.0, 66.0))
                print('\n'.join(lines), flush=True)
            if study in ('turns', 'both'):
                _, lines = turns_table(kw, pool, (-60.0, -12.0, 0.0, 10.0, 20.0, 30.0, 45.0, 66.0))
                print('\n'.join(lines), flush=True)
