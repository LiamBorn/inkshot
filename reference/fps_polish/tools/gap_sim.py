#!/usr/bin/env python3
"""fps_polish: the squid's eye over a RECORDED sequence of camera profiles, before and after this build.

usage: gap_sim.py "<timeline>" [seconds]
  timeline = what tools/live2/G2_ink_line.lua prints as "profile timeline": space-separated <seconds><Su|Sq|Ki>
  entries, each the moment the camera profile changed to Submerged / Squid / Kid.

Both paths end in the eye's own vertical spring (FirstPerson.stepEye, VerticalOmega 26). Before: the profile's height
goes into it straight. Now: FirstPerson.stepHeight first (surface hold 0.1 s, rise 7 rad/s, dive 18 rad/s zeta 0.65;
no hold for a squid that starts out of the ink: the 2026-11-12 fix). 60 steps a second. Prints the eye's range and
biggest frame step after the first 0.7 s, for both.
"""
import math
import re
import sys

WET, DRY, KID = 1.0, 1.7, 3.45
VERT = 26.0
HOLD, RISE, DIVE, ZETA = 0.1, 7.0, 18.0, 0.65
SUB = 0.12
DT = 1 / 60


def step(x, v, goal, om, dt):
    off = x - goal
    dec = math.exp(-om * dt)
    k = (v + off * om) * dt
    return goal + (off + k) * dec, (v - k * om) * dec


def step_damped(x, v, goal, om, z, dt):
    steps = max(1, math.ceil(om * dt / SUB))
    h = dt / steps
    for _ in range(steps):
        v += ((goal - x) * om * om - v * 2 * z * om) * h
        x += v * h
    return x, v


def height_of(profile):
    return {"Su": WET, "Sq": DRY}.get(profile, KID)


def run(timeline, seconds, through):
    changes = [(float(m.group(1)), m.group(2)) for m in re.finditer(r"([0-9.]+)(Su|Sq|Ki)", timeline)]
    if not changes:
        raise SystemExit("no timeline entries")
    profile = changes[0][1]
    idx = 0
    # stepHeight's state
    H, HV, surf, last = None, 0.0, 0.0, None
    # the eye
    y, vy = None, 0.0
    lo, hi, big, prev = math.inf, -math.inf, 0.0, None
    t = 0.0
    while t < seconds:
        t += DT
        while idx + 1 < len(changes) and changes[idx + 1][0] <= t:
            idx += 1
            profile = changes[idx][1]
        target = height_of(profile)
        squid, was = profile in ("Su", "Sq"), last in ("Su", "Sq")
        if not through:
            h = target
        elif H is None or not squid or not was:
            H, HV, surf = target, 0.0, (0.0 if profile == "Su" else math.inf)
            h = target
        elif profile == "Su":
            surf = 0.0
            H, HV = step_damped(H, HV, target, DIVE, ZETA, DT)
            h = H
        else:
            surf += DT
            if surf < HOLD:
                H, HV = step_damped(H, HV, WET, DIVE, ZETA, DT)
            else:
                H, HV = step(H, HV, target, RISE, DT)
            h = H
        last = profile
        if y is None:
            y = h
        else:
            y, vy = step(y, vy, h, VERT, DT)
        if t > 0.7 and squid:
            lo, hi = min(lo, y), max(hi, y)
            if prev is not None:
                big = max(big, abs(y - prev))
            prev = y
        else:
            prev = None
    return lo, hi, big, len(changes) - 1


if __name__ == "__main__":
    tl = sys.argv[1]
    secs = float(sys.argv[2]) if len(sys.argv) > 2 else max(float(m) for m in re.findall(r"([0-9.]+)(?:Su|Sq|Ki)", tl)) + 1.0
    for name, through in (("before", False), ("now   ", True)):
        lo, hi, big, n = run(tl, secs, through)
        print(f"{name}: {n} profile changes | squid eye {lo:.3f} .. {hi:.3f} (moves {hi - lo:.3f} studs), biggest frame step {big:.4f}")
