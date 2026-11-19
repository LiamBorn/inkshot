"""Polish fix round 1: crane candidates that keep the look-at framing without its flip / twist, and the Super Jump
launch close (the gameplay yaw swinging toward the landing).  python3 -I frame.py [study]
Reuses ../../sim/cam.py (the CFrame-exact port of MapCamera)."""
import math
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'sim'))
import cam as C  # noqa: E402

STAGE = C.STAGES['Tidewater']
DOWN = np.array([0.0, 0.0, 1.0])
FIT = C.fit(STAGE, DOWN, 16 / 9)
SPOTS = {'own base': (0, 4, 150), 'middle': (0, 4, 0), 'side': (80, 4, 60)}
CURSORS = [(0.0, 0.0), (1.0, 0.0), (-0.8, -0.6)]
GAME_FOV = 70.0
ASPECT = 16 / 9
TAU = 2 * math.pi
BOX_CENTRE = np.array([(STAGE['MinX'] + STAGE['MaxX']) / 2, (STAGE['FloorY'] + STAGE['RoofY']) / 2, (STAGE['MinZ'] + STAGE['MaxZ']) / 2])


def corners():
    out = []
    for x in (STAGE['MinX'], STAGE['MaxX']):
        for z in (STAGE['MinZ'], STAGE['MaxZ']):
            for y in (STAGE['FloorY'], STAGE['RoofY']):
                out.append(np.array([x, y, z], float))
    return out


CORNERS = corners()


def euler_yxz(R):
    """CFrame:ToEulerAnglesYXZ -> (pitch x, yaw y, roll z) for R = Ry(y) Rx(x) Rz(z)."""
    x = math.asin(max(-1.0, min(1.0, -R[1, 2])))
    y = math.atan2(R[0, 2], R[2, 2])
    z = math.atan2(R[1, 0], R[1, 1])
    return x, y, z


def from_yxz(x, y, z):
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Ry @ Rx @ Rz


def wrap(a):
    return a - TAU * math.floor((a + math.pi) / TAU)


def crane_weight(e):
    k = C.uneased(min(1.0, max(0.0, e)))
    return k * k * (3 - 2 * k)


def gameplay_cf(spot, phi_deg, pitch_deg=-12.0, lift=0.0):
    phi = math.radians(phi_deg)
    fwd = np.array([-math.sin(phi), 0.0, -math.cos(phi)])
    p = math.radians(pitch_deg)
    look = fwd * math.cos(p) + np.array([0, 1.0, 0]) * math.sin(p)
    char = np.array(spot, float) + np.array([0, lift, 0])
    eye = char + np.array([0, 5.0, 0]) - fwd * 11
    return C.look_at(eye, eye + look * 10)


def crane_pos(g, s, t):
    up = t + C.RISE * t * (1 - t)
    a, b = g.p, s.p
    return np.array([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * up, a[2] + (b[2] - a[2]) * t])


def blend_turn(g, s, look, e, turn=None, **_):
    """live V2 (polish): Euler blend by craneWeight."""
    t = min(1.0, max(0.0, e))
    gp, gy, gr = euler_yxz(g.R)
    sp, sy, sr = euler_yxz(s.R)
    d = wrap(sy - gy)
    if t <= 0:
        return g, d
    if t >= 1:
        return s, d
    if turn is not None:
        d += TAU * round((turn - d) / TAU)
    w = crane_weight(t)
    R = from_yxz(gp + (sp - gp) * w, gy + d * w, gr + wrap(sr - gr) * w)
    return C.CF(R, crane_pos(g, s, t)), d


def blend_lookat(g, s, look, e, turn=None, **_):
    """pre-polish V2 look-at crane (roll x t, the 0.15 / 0.85 slerps)."""
    return C.blend_old(g, s, look, e), None


def blend_frame(g, s, look, e, turn=None, ahead=48.0, b0=math.radians(110), b1=math.radians(160), roll_w='crane', param='e'):
    """candidate: the look-at crane's look direction (the look point sliding from `ahead` studs in front of the gameplay
    view to the stage's), with the heading taken round the camera (no pass over the vertical) and, for big turns
    (|turn| b0..b1), blended to the smooth craneWeight turn; roll by craneWeight; exact ends."""
    t = min(1.0, max(0.0, e))
    gp, gy, gr = euler_yxz(g.R)
    sp, sy, sr = euler_yxz(s.R)
    d = wrap(sy - gy)
    if t <= 0:
        return g, d, 0.0
    if t >= 1:
        return s, d, 1.0
    if turn is not None:
        d += TAU * round((turn - d) / TAU)
    if param == 'smooth':
        t = crane_weight(t)  # the whole crane on smoothstep of the open factor (peak 1.5 instead of the cubic's 3)
    a = g.look * ahead
    b = np.asarray(look, float) - s.p
    ma, mb = math.hypot(a[0], a[2]), math.hypot(b[0], b[2])
    D = min(abs(d), math.pi)
    w = crane_weight(t) if param != 'smooth' else t
    if D > 1e-9:
        theta = math.atan2(t * mb * math.sin(D), (1 - t) * ma + t * mb * math.cos(D))
        phiL = theta / D
    else:
        den = (1 - t) * ma + t * mb
        phiL = t * mb / den if den > 1e-12 else t
    beta = C.smooth(b0, b1, abs(d))
    phi = phiL + (w - phiL) * beta
    vlen = math.sqrt(max(0.0, ((1 - t) * ma) ** 2 + (t * mb) ** 2 + 2 * (1 - t) * t * ma * mb * math.cos(D)))
    r = vlen + ((1 - t) * ma + t * mb - vlen) * beta
    dy = (1 - t) * a[1] + t * b[1] - (s.p[1] - g.p[1]) * C.RISE * t * (1 - t)
    pitch = math.atan2(dy, r)
    heading = gy + d * phi
    rw = w if roll_w == 'crane' else t
    roll = gr + wrap(sr - gr) * rw
    return C.CF(from_yxz(pitch, heading, roll), crane_pos(g, s, t)), d, t


def project(cf, fov, aspect, p):
    loc = cf.R.T @ (np.asarray(p, float) - cf.p)
    depth = -loc[2]
    if depth <= 1e-3:
        return 0.0, 0.0, False
    th = math.tan(math.radians(fov) / 2)
    return loc[0] / depth / (th * aspect), loc[1] / depth / th, True


def settled_goal(cursor):
    room = (1.0, 1.0)
    return C.look_goal(FIT, cursor, room)


def open_frames(blend, g, cursor, fps, kw, hold=0.3, close=True, gameplay_at=None, seed=None):
    """MapController's order: stepOpen + craneDt, look springs, settle, lookPose, blend with the turn fed back.
    gameplay_at(time_since_close_start) -> CFrame overrides the gameplay camera during the close; seed(g, pose, look)
    -> turn seeds the first close frame."""
    dt = 1 / fps
    k, since, look, turn = 0.0, None, C.new_look(), None
    goal = settled_goal(cursor)
    n_open = int(math.ceil((C.OPEN_TIME + hold) * fps))
    n_close = int(math.ceil((C.CLOSE_TIME + 0.05) * fps)) if close else 0
    out = []
    tclose = 0.0
    for i in range(n_open + n_close):
        opening = i < n_open
        if opening:
            k = min(1.0, k + min(dt, C.CRANE['MaxDt']) / C.OPEN_TIME)
            gcf = g
        else:
            k = max(0.0, k - dt / C.CLOSE_TIME)
            tclose += dt
            gcf = gameplay_at(tclose) if gameplay_at is not None else g
        if k <= 0:
            out.append(dict(cf=gcf, e=0.0, k=0.0, fov=GAME_FOV, opening=opening))
            break
        look = C.step_look(look, goal, dt)
        if since is not None:
            since += min(dt, 0.1)
        elif k >= 1:
            since = 0.0
        pose, target = C.look_pose(FIT, look['P'], C.crane_orbit(k, since))
        if not opening and i == n_open and seed is not None:
            turn = seed(gcf, pose, look)
        e = C.ease(k)
        res = blend(gcf, pose, target, e, turn, **kw)
        cf, turn = res[0], res[1]
        tf = res[2] if len(res) > 2 else e
        out.append(dict(cf=cf, e=e, k=k, fov=GAME_FOV + (C.FOV - GAME_FOV) * tf, opening=opening, turn=turn))
    return out, dt


def motion_metrics(frames, dt):
    worst, wv, wa = 0.0, 0.0, 0.0
    prev = None
    for fa, fb in zip(frames, frames[1:]):
        w = C.rot_vec(fa['cf'].R, fb['cf'].R) / dt
        worst = max(worst, np.linalg.norm(w) * dt)
        wv = max(wv, np.linalg.norm(w))
        if prev is not None:
            wa = max(wa, np.linalg.norm(w - prev) / dt)
        prev = w
    return math.degrees(worst), math.degrees(wv), math.degrees(wa)


def framing(frames, kmin=0.25, only_open=True):
    """share of frames (k >= kmin) with the whole box / the box centre on screen, and the lowest centre y."""
    n = box = centre = 0
    low = 9.0
    for f in frames:
        if only_open and not f['opening']:
            continue
        if f['k'] < kmin or f['k'] >= 1:
            continue
        n += 1
        ok = True
        for p in CORNERS:
            x, y, front = project(f['cf'], f['fov'], ASPECT, p)
            if not front or abs(x) > 1 or abs(y) > 1:
                ok = False
                break
        box += ok
        x, y, front = project(f['cf'], f['fov'], ASPECT, BOX_CENTRE)
        if front and abs(x) <= 1 and abs(y) <= 1:
            centre += 1
        if front:
            low = min(low, y)
        else:
            low = min(low, -9.0)
    return box / max(1, n), centre / max(1, n), low


CANDS = {
    'lookat (pre-polish)': (blend_lookat, {}),
    'turn (live)': (blend_turn, {}),
}


def add_frame(name, **kw):
    CANDS[name] = (blend_frame, kw)


def study_framing(names):
    groups = {'stage way (0, +-22.5)': (0, 22.5, -22.5), 'sideways (+-90)': (90, -90), 'own base (180, +-157.5)': (180, 157.5, -157.5)}
    print('== framing during the open (60 fps, frames with k >= 0.25; whole box share / centre share / lowest centre y), cursor (0,0)')
    for name in names:
        fn, kw = CANDS[name]
        parts = []
        for gname, phis in groups.items():
            b = c = 0.0
            low = 9.0
            n = 0
            kmin_c = 1.0
            for spot in SPOTS.values():
                for phi in phis:
                    fr, dt = open_frames(fn, gameplay_cf(spot, phi), (0.0, 0.0), 60, kw, close=False)
                    bb, cc, ll = framing(fr)
                    b += bb
                    c += cc
                    low = min(low, ll)
                    n += 1
                    # centre on screen for every frame k >= 0.4?
                    _, c4, _ = framing(fr, kmin=0.4)
                    kmin_c = min(kmin_c, c4)
            parts.append(f'{gname}: box {b / n * 100:5.1f}% centre {c / n * 100:5.1f}% (k>=0.4 worst {kmin_c * 100:5.1f}%) low {low:6.2f}')
        print(f'  {name:34s} ' + ' | '.join(parts))


def study_motion(names, fpss=(30, 60, 144)):
    phis = [i * 22.5 for i in range(16)]
    print('== motion over 16 facings x 3 spots x 3 cursors, open + 0.3 s hold + close (worst frame deg / peak deg/s / peak deg/s^2)')
    for name in names:
        fn, kw = CANDS[name]
        line = []
        for fps in fpss:
            wf = wv = wa = 0.0
            away = side = base = 0.0
            for spot in SPOTS.values():
                for cursor in CURSORS:
                    for phi in phis:
                        fr, dt = open_frames(fn, gameplay_cf(spot, phi), cursor, fps, kw)
                        f, v, a = motion_metrics(fr, dt)
                        wf, wv, wa = max(wf, f), max(wv, v), max(wa, a)
                        if phi in (0.0, 22.5, 337.5):
                            away = max(away, v)
                        elif phi in (90.0, 270.0):
                            side = max(side, v)
                        elif phi in (157.5, 180.0, 202.5):
                            base = max(base, v)
            line.append(f'{fps}fps {wf:5.1f} / {wv:5.0f} / {wa:6.0f} (way {away:4.0f} side {side:4.0f} base {base:4.0f})')
        print(f'  {name:34s} ' + ' | '.join(line))


# ---------------------------------------------------------------- Super Jump launch close
YAW_RATE = 3.5
PITCH_RATE = 4.0
PITCH_START = math.radians(-17.188734)
RISE_SPEED = 60.0


def flight_gameplay(spot, phi0_deg, landing_deg, pitch0_deg=-12.0):
    """the gameplay camera from the launch: yaw damped toward the landing heading at YawRate (short way), pitch toward
    PitchStart at PitchRate, the body rising RISE_SPEED studs/s.  Returns f(time)."""
    def at(time):
        g0 = math.radians(phi0_deg)
        L = math.radians(landing_deg)
        yaw = g0 + wrap(L - g0) * (1 - math.exp(-YAW_RATE * time))
        p0 = math.radians(pitch0_deg)
        pitch = p0 + (PITCH_START - p0) * (1 - math.exp(-PITCH_RATE * time))
        return gameplay_cf(spot, math.degrees(yaw), math.degrees(pitch), lift=RISE_SPEED * time)
    return at


def seed_for(landing_deg):
    """the fix: the crane's way round that ends where the flight camera will be at the end of the close."""
    def seed(g, pose, look):
        _, g0, _ = euler_yxz(g.R)
        _, s, _ = euler_yxz(pose.R)
        L = math.radians(landing_deg)
        g_end = wrap(L - g0) * (1 - math.exp(-YAW_RATE * C.CLOSE_TIME))
        short = wrap(s - g0)
        return short + TAU * round((g_end - short) / TAU)
    return seed


def heading_path(frames):
    """the rendered heading's travelled path over the close, and the direct (short) turn from the first close frame."""
    close = [f for f in frames if not f['opening']]
    hs = []
    for f in close:
        look = f['cf'].look
        hs.append(math.atan2(-look[0], -look[2]))
    path = sum(abs(wrap(b - a)) for a, b in zip(hs, hs[1:]))
    direct = abs(wrap(hs[-1] - hs[0])) if hs else 0.0
    return math.degrees(path), math.degrees(direct)


def study_launch(names, fpss=(30, 60, 144), seeded=True, n_facing=48, cursors=None):
    print(f'== Super Jump launch close (48 facings x 12 landings x 3 cursors), seeded={seeded}: long-way closes (path > direct + 120), '
          'worst extra path, worst frame')
    for name in names:
        fn, kw = CANDS[name]
        parts = []
        for fps in fpss:
            longs = 0
            worst_extra = 0.0
            worst_frame = 0.0
            total = 0
            for i in range(n_facing):
                phi = 360.0 / n_facing * i
                for j in range(12):
                    land = 30.0 * j
                    for cursor in (cursors or CURSORS):
                        fr, dt = open_frames(fn, gameplay_cf(SPOTS['middle'], phi), cursor, fps, kw,
                                             gameplay_at=flight_gameplay(SPOTS['middle'], phi, land),
                                             seed=seed_for(land) if seeded else None)
                        path, direct = heading_path(fr)
                        total += 1
                        if path > direct + 120:
                            longs += 1
                        worst_extra = max(worst_extra, path - direct)
                        f, _, _ = motion_metrics([x for x in fr if not x['opening']], dt)
                        worst_frame = max(worst_frame, f)
            parts.append(f'{fps}fps long {longs}/{total} extra {worst_extra:5.1f} frame {worst_frame:5.1f}')
        print(f'  {name:34s} ' + ' | '.join(parts))


if __name__ == '__main__':
    study = sys.argv[1] if len(sys.argv) > 1 else 'all'
    add_frame('frame ahead48 b110-160', ahead=48.0)
    for a in (48.0, 96.0, 150.0, 250.0):
        add_frame(f'frame S ahead{a:.0f} b110-160', ahead=a, param='smooth')
    names = list(CANDS)
    if study in ('framing', 'all'):
        study_framing(names)
    if study in ('motion', 'all'):
        study_motion(names, (60,))
    if study in ('launch', 'all'):
        study_launch(['turn (live)', 'frame ahead48 b110-160'], (60,), seeded=False)
        study_launch(['turn (live)', 'frame ahead48 b110-160'], (60,), seeded=True)


def lead(s, rho):
    """the look point's heading progress along the crane: s rho / ((1 - s) + s rho) (the look-at crane's own heading
    progress for a small turn: rho = the stage look's flat length over the gameplay look-ahead's)."""
    den = (1 - s) + s * rho
    return s * rho / den if den > 1e-12 else s


def prof_of(t, prof):
    k = C.uneased(t)
    if prof == 'smooth':
        return k * k * (3 - 2 * k)
    if prof == 'smoother':
        return k * k * k * (k * (6 * k - 15) + 10)
    return t


def blend_arc(g, s_, look, e, turn=None, ahead=150.0, b0=math.radians(90), b1=math.radians(180), rho_max=6.0, rho_min=1.0, lead_ahead=None, prof='smooth', pv=None, ph=None, roll_q=True, tip_max=None, v_big=False, **_):
    """candidate 'arc': the look point slides from `ahead` studs in front of the gameplay view to the stage's look point
    taken ROUND the camera (heading gy + turn x lead(uh, rho), flat distance lerped, height as the look-at crane's), so it
    never passes over the lens (no flip); a big turn leads less (rho -> 1 as |turn| -> b1); exact ends.
    pv: the profile of the lens / the look's height and distance / the field of view; ph: the heading and roll's."""
    s = s_
    t = min(1.0, max(0.0, e))
    gp, gy, gr = euler_yxz(g.R)
    sp, sy, sr = euler_yxz(s.R)
    d = wrap(sy - gy)
    if t <= 0:
        return g, d, 0.0
    if t >= 1:
        return s, d, 1.0
    if turn is not None:
        d += TAU * round((turn - d) / TAU)
    u = prof_of(t, pv or prof)
    uh = prof_of(t, ph or prof)
    b = np.asarray(look, float) - s.p
    mb = math.hypot(b[0], b[2])
    if tip_max is not None:
        lf = math.hypot(g.look[0], g.look[2])
        tip = abs((b[1] - (s.p[1] - g.p[1]) * C.RISE) * lf - mb * g.look[1])
        ahead = max(ahead, tip / tip_max)
    a = g.look * ahead
    ma = math.hypot(a[0], a[2])
    la = ma if lead_ahead is None else lead_ahead * math.hypot(g.look[0], g.look[2])
    rho = min(rho_max, max(rho_min, mb / max(la, 1e-6)))
    beta = C.smooth(b0, b1, abs(d))
    rho_eff = rho + (1 - rho) * beta
    if v_big:
        u = u + (prof_of(t, 'smooth') - u) * beta
    if ph == 'mixQS':
        q, us = prof_of(t, 'smoother'), prof_of(t, 'smooth')
        phi = lead(q, rho) * (1 - beta) + us * beta
        uh = q if roll_q else us
    else:
        phi = lead(uh, rho_eff)
    r = (1 - u) * ma + u * mb
    dy = (1 - u) * a[1] + u * b[1] - (s.p[1] - g.p[1]) * C.RISE * u * (1 - u)
    pitch = math.atan2(dy, r)
    heading = gy + d * phi
    roll = gr + wrap(sr - gr) * uh
    return C.CF(from_yxz(pitch, heading, roll), crane_pos(g, s, u)), d, u


def add_arc(name, **kw):
    CANDS[name] = (blend_arc, kw)
