"""clip-match: dynamic chase.  The cursor glides (minimum-jerk, 0.3 s) from the screen centre onto a marker and stops
where the marker will settle under it (the fixed point); how far does the marker run from the cursor after the stop,
and for how long?  Full 6-axis look (goal -> aim -> spring) at 60 fps, Tidewater / TestArena, 16:9 and 4:3, 1080p.
python3 chase_dyn.py > chase_dyn.txt"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import camv2 as C  # noqa: E402
import static as S  # noqa: E402
M = C.M
H = 1080


def minjerk(s):
    s = min(max(s, 0.0), 1.0)
    return s ** 3 * (10 - 15 * s + 6 * s * s)


def fixed_point(f, L, world, r):
    c = r
    for _ in range(60):
        c = S.settled_marker(f, L, world, c[0], c[1])
    return c


def run(f, st, L, world, rest, W, fps=60, glide=0.3, hold=1.2):
    target = fixed_point(f, L, world, rest)
    state = C.new_state()
    dist_stop, dist_max_after, settle_t = None, 0.0, None
    n = int((glide + hold) * fps)
    for i in range(n + 1):
        t = i / fps
        s = minjerk(t / glide)
        cx, cy = target[0] * s, target[1] * s
        g = C.flat_goal(C.look_goal(f, cx, cy, L))
        state = C.step_look(state, g, 1 / fps, L)
        rig, _ = C.look_pose(f, C.pose_from_state(state))
        mx, my, _ = C.project(rig, f['Fov'], f['Aspect'], world)
        ax, ay = S.px_of(cx, -cy, W); bx, by = S.px_of(mx, my, W)
        d = math.hypot(bx - ax, by - ay)
        tt = t + 1 / fps
        if tt >= glide - 1e-9:
            if dist_stop is None:
                dist_stop = d
            dist_max_after = max(dist_max_after, d)
            if d > 5:
                settle_t = tt - glide
    return dist_stop, dist_max_after, (settle_t or 0.0)


if __name__ == '__main__':
    v2 = dict(C.V2, SpringK=400.0, SpringC=40.0, Smooth=0.03)
    variants = [
        ('LIVE (11 yaw, 5 pitch, pan .17, zoom .04; k42 c12)', C.LIVE),
        ('LIVE numbers, new spring (k400 c40 tau.03)', dict(C.LIVE, SpringK=400.0, SpringC=40.0, Smooth=0.03)),
        ('V2 pitch 13, k256 c32 tau.03', dict(C.V2)),
        ('V2 pitch 13, k400 c40 tau.03', v2),
        ('V2 pitch 12, k400 c40 tau.03 *', dict(v2, Pitch=math.radians(12))),
        ('V2 pitch 12, old spring k42 c12', dict(v2, Pitch=math.radians(12), SpringK=42.0, SpringC=12.0, Smooth=0.0)),
    ]
    for an, W in [('16:9', 1920), ('4:3', 1440)]:
        for name in ('TidewaterPlaza', 'TestArena'):
            st = M.STAGES[name]
            f = M.fit(st, st['Down'], W / H)
            pts = S.stage_grid(f, st, n=7)
            print(f'== {name} {an}: {len(pts)} markers on a 7x7 floor grid; cursor glides 0.3 s onto each and stops')
            for vn, L in variants:
                worst_stop, worst_after, worst_t, at = 0.0, 0.0, 0.0, None
                for world, rx, ry in pts:
                    d0, dm, ts = run(f, st, L, world, (rx, ry), W)
                    if dm > worst_after:
                        worst_after, at = dm, (round(rx, 2), round(ry, 2))
                    worst_stop = max(worst_stop, d0); worst_t = max(worst_t, ts)
                print(f'   {vn:52s} marker from cursor at the stop <= {worst_stop:5.1f} px, after it <= {worst_after:5.1f} px '
                      f'(at {at}), back within 5 px after {worst_t:.2f} s')
