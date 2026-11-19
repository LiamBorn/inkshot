"""Python mirror of the existing 'turns once' spec (bounds), the e 0.85 / neighbour checks, the wobble test and the
launch spec on the chosen Arc crane."""
import specsim as S
from frame import *
KW = S.KW
STAGE = C.STAGES['Tidewater']
FIT = C.fit(STAGE, DOWN, 16 / 9)


def arc(g, p, l, e, turn=None):
    return blend_arc(g, p, l, e, turn, **KW)


def turns_once():
    spots = [(0, 4, 150), (0, 4, 0), (80, 4, 60)]
    cursors = [(0.0, 0.0), (1.0, 0.0), (-0.8, -0.6)]
    for fps in (30, 60, 144):
        dt = 1 / fps
        n_open = math.ceil((C.OPEN_TIME + 0.3) * fps)
        speed_all = away = acc_all = 0.0
        for spot in spots:
            for i in range(16):
                g = S.facing(spot, 22.5 * i)
                for cursor in cursors:
                    goal = C.look_goal(FIT, cursor)
                    k, since, turn, last, lastw = 0.0, None, None, None, None
                    sp = ac = 0.0
                    for frame in range(1, n_open + math.ceil((C.CLOSE_TIME + 0.05) * fps) + 1):
                        opening = frame <= n_open
                        k = min(1.0, k + min(dt, 0.05) / C.OPEN_TIME) if opening else max(0.0, k - dt / C.CLOSE_TIME)
                        if since is not None:
                            since += dt
                        elif k >= 1:
                            since = 0.0
                        pose, look = C.look_pose(FIT, goal, C.crane_orbit(k, since))
                        cf, turn, _ = arc(g, pose, look, C.ease(k), turn)
                        if last is not None:
                            w = C.rot_vec(last.R, cf.R) / dt
                            sp = max(sp, np.linalg.norm(w))
                            if lastw is not None:
                                ac = max(ac, np.linalg.norm(w - lastw) / dt)
                            lastw = w
                        last = cf
                        if k <= 0 and not opening:
                            break
                    speed_all = max(speed_all, sp)
                    acc_all = max(acc_all, ac)
                    if i == 0:
                        away = max(away, sp)
        print(f'turns-once {fps} fps: peak {math.degrees(speed_all):.0f} deg/s, facing the stage way {math.degrees(away):.0f}, accel {math.degrees(acc_all):.0f}')


def dense():
    pose, look = C.look_pose(FIT, C.look_goal(FIT, (1.0, 0.0)))
    for heading in (0, 45, 90, 135, 180):
        g = S.facing((0, 4, 0), heading)
        at = lambda k: arc(g, pose, look, C.ease(k))[0]
        d = 0.0025
        speeds = []
        for j in range(int(0.98 / d) + 1):
            k = 0.01 + j * d
            speeds.append(C.rot_angle(at(k).R, at(k + d).R) / d)
        peak = max(speeds)
        jump = max(abs(a - b) for a, b in zip(speeds, speeds[1:]))
        k85 = 1 - (2 * 0.15) ** (1 / 3) / 2
        below = C.rot_angle(at(k85 - 0.004).R, at(k85 - 0.002).R)
        above = C.rot_angle(at(k85 + 0.002).R, at(k85 + 0.004).R)
        print(f'dense heading {heading}: neighbour jump {jump / peak * 100:.2f}% of peak, e0.85 x{above / below:.3f}')


def wobble():
    for fps in (30, 60, 144):
        dt = 1 / fps
        res = []
        for feed in (True, False):
            g = C.look_at(np.array([0, 9.0, 100]), np.array([0, 7.0, 110]))
            k, turn, last, worst = 0.0, None, None, 0.0
            for frame in range(1, math.ceil(C.OPEN_TIME * fps) + 3):
                k = min(1.0, k + min(dt, 0.05) / C.OPEN_TIME)
                x = -0.6 + 1.2 * min(1.0, max(0.0, frame * dt / C.OPEN_TIME))
                pose, look = C.look_pose(FIT, C.look_goal(FIT, (x, 0.0)), C.crane_orbit(k, None))
                cf, taken, _ = arc(g, pose, look, C.ease(k), turn if feed else None)
                turn = taken
                if last is not None:
                    worst = max(worst, C.rot_angle(last.R, cf.R))
                last = cf
            res.append(math.degrees(worst))
        print(f'wobble {fps} fps: {res[0]:.1f} deg fed back (limit {900 * dt:.1f}), {res[1]:.1f} without (needs > 90)')


def launch():
    spot = np.array([0, 4.0, 0])
    YR, PR, PS = 3.5, 4.0, math.radians(-17.188734)
    for fps in (30, 60, 144):
        dt = 1 / fps
        worst_extra = 0.0
        longs = 0
        for i in range(24):
            fac = math.radians(15 * i)
            for j in range(12):
                land = math.radians(30 * j)
                to = spot + np.array([-math.sin(land), 0, -math.cos(land)]) * 120

                def gat(sec):
                    yaw = fac + wrap(land - fac) * (1 - math.exp(-YR * sec))
                    pitch = math.radians(-12) + (PS + math.radians(12)) * (1 - math.exp(-PR * sec))
                    flat = np.array([-math.sin(yaw), 0, -math.cos(yaw)])
                    eye = spot + np.array([0, 5 + 60 * sec, 0]) - flat * 11
                    return C.look_at(eye, eye + flat * math.cos(pitch) + np.array([0, math.sin(pitch), 0]))
                for seeded in ((True, False) if fps == 60 else (True,)):
                    for cursor in ((0.0, 0.0), (1.0, 0.0)):
                        goal = C.look_goal(FIT, cursor)
                        pose, look = C.look_pose(FIT, goal, 0.0)
                        _, turn, _ = arc(gat(0), pose, look, 1.0)
                        k, closing, first, hs = 1.0, 0.0, True, []
                        while k > 0:
                            closing += dt
                            k = max(0.0, k - dt / C.CLOSE_TIME)
                            g = gat(closing)
                            if first and seeded:
                                _, g0, _ = euler_yxz(g.R)
                                _, s0, _ = euler_yxz(pose.R)
                                dx, dz = to[0] - spot[0], to[2] - spot[2]
                                gt = wrap(math.atan2(-dx, -dz) - g0) * (1 - math.exp(-YR * k * C.CLOSE_TIME))
                                short = wrap(s0 - g0)
                                turn = short + TAU * round((gt - short) / TAU)
                            first = False
                            cf, turn, _ = arc(g, pose, look, C.ease(k), turn)
                            lv = cf.look
                            hs.append(math.atan2(-lv[0], -lv[2]))
                        path = sum(abs(wrap(b - a)) for a, b in zip(hs, hs[1:]))
                        direct = abs(wrap(hs[-1] - hs[0]))
                        extra = math.degrees(path - direct)
                        if seeded:
                            worst_extra = max(worst_extra, extra)
                        elif extra > 120:
                            longs += 1
        print(f'launch {fps} fps: seeded worst extra {worst_extra:.1f} deg (limit 60)' + (f', unseeded long-way {longs}' if fps == 60 else ''))


if __name__ == '__main__':
    turns_once()
    dense()
    wobble()
    launch()
