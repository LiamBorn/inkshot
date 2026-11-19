# Replays a recorded jump (rows from H2_land_sway.lua) through a Python port of ViewFeel's inertia layer
# (Spring.stepDamped, the lag / tilt targets, the landing kick) WITHOUT the breathing drift, and prints what is left.
import math, re, sys
OMEGA, ZETA = 11.0, 0.5
SCALE_Y, MAX_Y = 0.0028, 0.13
RISE, MAXP = 0.1, 5.0
LAND_FROM, LAND, LAND_MAX, LAND_PITCH = 20.0, 0.07, 2.0, 0.35

def step_damped(x, v, target, omega, zeta, dt):
    if not dt > 0: return x, v
    steps = max(1, math.ceil(omega * dt / 0.12))
    h = dt / steps
    k, c = omega * omega, 2 * zeta * omega
    for _ in range(steps):
        v += ((target - x) * k - v * c) * h
        x += v * h
    return x, v

def rows_of(path, name):
    parts = []
    for line in open(path, errors="replace"):
        if line.startswith(name) and " rows " in line:
            parts.append(line.split(": ", 1)[1].strip())
    out = []
    for item in "".join(parts).split(";"):
        if item:
            out.append([float(x) for x in item.split(",")])
    return out

def replay(rows, shift):
    lag = lagv = tilt = tiltv = 0.0
    air, fall = False, 0.0
    ys, ps, kickAt, kick = [], [], None, 0.0
    for i, r in enumerate(rows):
        dt, vy = min(r[0] / 1e4, 0.1), r[1] / 10.0
        g = rows[max(0, i - shift)][2] > 0.5
        lag_t = max(-MAX_Y, min(MAX_Y, -vy * SCALE_Y))
        tilt_t = math.radians(max(-MAXP, min(MAXP, -vy * RISE)))
        if not g:
            air = True
            fall = max(fall, -vy)
        elif air:
            air = False
            kick = min(max(fall - LAND_FROM, 0) * LAND, LAND_MAX)
            lagv -= kick
            tiltv -= kick * LAND_PITCH
            kickAt = i
            fall = 0.0
        lag, lagv = step_damped(lag, lagv, lag_t, OMEGA, ZETA, dt)
        tilt, tiltv = step_damped(tilt, tiltv, tilt_t, OMEGA, ZETA, dt)
        ys.append(lag)
        ps.append(math.degrees(tilt))
    return ys, ps, kickAt, kick

path, name = sys.argv[1], sys.argv[2]
rows = rows_of(path, name)
print(f"{name}: {len(rows)} rows, {sum(r[0] for r in rows)/1e4:.2f}s, mean dt {sum(r[0] for r in rows)/1e4/len(rows)*1000:.1f} ms")
first_air = next(i for i, r in enumerate(rows) if r[2] < 0.5)
land = next(i for i in range(first_air, len(rows)) if rows[i][2] > 0.5)
best = None
for n in range(0, 15):
    ys, ps, kickAt, kick = replay(rows, n)
    ep = [rows[i][5] / 100 - ps[i] for i in range(first_air, len(rows))]
    rms = math.sqrt(sum(e * e for e in ep) / len(ep))
    if best is None or rms < best[0]: best = (rms, n, ys, ps, kickAt, kick)
rms, n, ys, ps, kickAt, kick = best
t = [0.0]
for r in rows[1:]: t.append(t[-1] + r[0] / 1e4)
print(f"best ground-flag delay: {n} frames = {(t[land + n] - t[land]) * 1000:.0f} ms after the mover's flag; kick {kick:.2f} studs/s (fall read {kick / LAND + LAND_FROM:.1f}); pitch rms error {rms:.3f} deg, largest {max(abs(rows[i][5] / 100 - ps[i]) for i in range(len(rows))):.3f} deg")
res = [rows[i][3] / 1e4 - ys[i] for i in range(len(rows))]
print(f"height: measured minus module (no breath): min {min(res):+.4f}, max {max(res):+.4f} studs; at start {res[0]:+.4f}, at the mover's touchdown {res[land]:+.4f}, at the end {res[-1]:+.4f}")
# what is left, sampled every ~0.1 s
line, nxt = [], 0.0
for i in range(len(rows)):
    if t[i] >= nxt:
        line.append(f"{t[i]:.1f}s:{res[i]*1000:+.1f}")
        nxt += 0.15
print("left over (milli-studs): " + " ".join(line))
iy = min(range(land, len(rows)), key=lambda i: rows[i][3])
ip = min(range(land, len(rows)), key=lambda i: rows[i][5])
my = min(range(land, len(rows)), key=lambda i: ys[i])
print(f"touchdown (mover) at {t[land]:.3f}s; measured: float just before {max(r[3] for r in rows[first_air:land + 4]) / 1e4:+.4f}, lowest {rows[iy][3] / 1e4:+.4f} studs {1000 * (t[iy] - t[land]):.0f} ms after touchdown, muzzle lowest {rows[ip][5] / 100:+.2f} deg at {1000 * (t[ip] - t[land]):.0f} ms; module lowest {ys[my]:+.4f} at {1000 * (t[my] - t[land]):.0f} ms")
back = next((i for i in range(iy, len(rows)) if abs(rows[i][3] / 1e4) < 0.005), None)
print(f"back within 0.005 studs of the hip {1000 * (t[back] - t[land]):.0f} ms after touchdown" if back else "not back within 0.005")
up = [r[1] / 10 for r in rows[first_air:land + 3]]
print(f"velocity read: up max {max(up):.1f}, down max {-min(up):.1f}; in the air {1000 * (t[land] - t[first_air]):.0f} ms; last readings around touchdown: " + ", ".join(f"{rows[i][1] / 10:.1f}{'g' if rows[i][2] > 0.5 else ''}" for i in range(land - 3, land + 4)))
