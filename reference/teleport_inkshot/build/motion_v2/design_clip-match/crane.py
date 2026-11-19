"""clip-match: the crane (MapCamera.blend) with a banked stage pose.  The live blend uses CFrame.lookAt(position, look)
(world-up, no roll) in the middle and only lerps to the stage rotation for e > 0.85, so a 15 deg bank would roll in
over the last ~0.14 s of the 0.42 s crane.  Proposed: lookAt(position, look, Y:Lerp(stagePose.UpVector, e)).
python3 crane.py > crane.txt"""
import math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import camv2 as C  # noqa: E402
M = C.M

RISE, LOOK_AHEAD = 0.35, 48.0


def ease(k):
    x = min(max(k, 0.0), 1.0)
    if x < 0.5:
        return 4 * x ** 3
    u = -2 * x + 2
    return 1 - u ** 3 / 2


def look_at(pos, target, up=(0.0, 1.0, 0.0)):
    f = np.array(target, float) - np.array(pos, float); f /= np.linalg.norm(f)
    r = np.cross(f, up); r /= np.linalg.norm(r)
    u = np.cross(r, f)
    return np.column_stack([r, u, -f])  # columns: Right, Up, Back (Roblox CFrame rotation)


def quat(R):
    t = np.trace(R)
    if t > 0:
        s = math.sqrt(t + 1) * 2
        return np.array([0.25 * s, (R[2, 1] - R[1, 2]) / s, (R[0, 2] - R[2, 0]) / s, (R[1, 0] - R[0, 1]) / s])
    i = int(np.argmax(np.diag(R)))
    if i == 0:
        s = math.sqrt(1 + R[0, 0] - R[1, 1] - R[2, 2]) * 2
        return np.array([(R[2, 1] - R[1, 2]) / s, 0.25 * s, (R[0, 1] + R[1, 0]) / s, (R[0, 2] + R[2, 0]) / s])
    if i == 1:
        s = math.sqrt(1 + R[1, 1] - R[0, 0] - R[2, 2]) * 2
        return np.array([(R[0, 2] - R[2, 0]) / s, (R[0, 1] + R[1, 0]) / s, 0.25 * s, (R[1, 2] + R[2, 1]) / s])
    s = math.sqrt(1 + R[2, 2] - R[0, 0] - R[1, 1]) * 2
    return np.array([(R[1, 0] - R[0, 1]) / s, (R[0, 2] + R[2, 0]) / s, (R[1, 2] + R[2, 1]) / s, 0.25 * s])


def mat(q):
    w, x, y, z = q / np.linalg.norm(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def slerp(Ra, Rb, t):
    a, b = quat(Ra), quat(Rb)
    if np.dot(a, b) < 0:
        b = -b
    d = min(1.0, float(np.dot(a, b)))
    th = math.acos(d)
    if th < 1e-6:
        return Ra
    q = (math.sin((1 - t) * th) * a + math.sin(t * th) * b) / math.sin(th)
    return mat(q)


def rig_matrix(rig):
    return np.column_stack([rig.right, rig.up, [-v for v in rig.look]])


def blend(gp_pos, gp_R, st_pos, st_R, st_look, e, up_blend):
    t = min(max(e, 0.0), 1.0)
    if t <= 0:
        return gp_pos, gp_R
    if t >= 0.999:
        return np.array(st_pos), st_R
    up = t + RISE * t * (1 - t)
    pos = np.array([gp_pos[0] + (st_pos[0] - gp_pos[0]) * t, gp_pos[1] + (st_pos[1] - gp_pos[1]) * up,
                    gp_pos[2] + (st_pos[2] - gp_pos[2]) * t])
    ahead = np.array(gp_pos) + (-gp_R[:, 2]) * LOOK_AHEAD
    look = ahead + (np.array(st_look) - ahead) * t
    upv = np.array([0.0, 1.0, 0.0])
    if up_blend:
        upv = upv + (st_R[:, 1] - upv) * t
    R = look_at(pos, look, upv)
    if t < 0.15:
        R = slerp(gp_R, R, t / 0.15)
    if t > 0.85:
        R = slerp(R, st_R, (t - 0.85) / 0.15)
    return pos, R


def roll_of(R):
    """Roll (deg) of a rotation about its own look axis, relative to a world-up lookAt with the same look."""
    look = -R[:, 2]
    ref = look_at(np.zeros(3), look)
    c = float(np.clip(np.dot(ref[:, 1], R[:, 1]), -1, 1))
    return math.degrees(math.acos(c))


if __name__ == '__main__':
    st = M.STAGES['TidewaterPlaza']
    f = M.fit(st, st['Down'], 16 / 9)
    L = dict(C.V2, SpringK=400.0, SpringC=40.0)
    d = np.array(st['Down'], float)
    base = np.array([0.0, 0.0, 0.0]) + d * 150
    gp_pos = base + np.array([0, 12.0, 0]) + d * 14
    gp_R = look_at(gp_pos, base + np.array([0, 6.0, 0]) - d * 30)
    print('crane up over 0.42 s at 60 fps, cursor parked at (1, 0) (bank 14.8 deg, settled), Tidewater 16:9')
    for up_blend in (False, True):
        g = C.look_goal(f, 1.0, 0.0, L)
        rig, target = C.look_pose(f, g)
        st_R = rig_matrix(rig)
        prev, peak, peak_roll_rate, prev_roll = None, 0.0, 0.0, None
        rows = []
        n = int(round(0.42 * 60))
        for i in range(n + 3):
            k = min(1.0, i / n)
            pos, R = blend(gp_pos, gp_R, rig.pos, st_R, target, ease(k), up_blend)
            roll = roll_of(R)
            if prev is not None:
                rel = prev.T @ R
                ang = math.degrees(math.acos(max(-1.0, min(1.0, (np.trace(rel) - 1) / 2))))
                peak = max(peak, ang * 60)
                peak_roll_rate = max(peak_roll_rate, abs(roll - prev_roll) * 60)
            rows.append((round(k, 3), round(roll, 2)))
            prev, prev_roll = R, roll
        print(f'  up blend {str(up_blend):5s}: peak turn rate {peak:6.1f} deg/s, peak roll rate {peak_roll_rate:6.1f} deg/s; '
              f'roll (k, deg) {rows[::3]}')
