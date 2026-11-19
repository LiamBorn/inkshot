"""Fix round 1: replay MapController's real step order (throttledWhileClosed -> openFactor -> stepCamera) for the
crane factor, before and after the fix, and count the strobe (a crane frame drawn after a gameplay-only frame once
the UI closed). OPEN 0.42 / CLOSE 0.34, MaxDt 1/20."""
OPEN, CLOSE, MAXDT = 0.42, 0.34, 1 / 20

def ease(k):
    x = min(max(k, 0), 1)
    return 4 * x ** 3 if x < 0.5 else 1 - (-2 * x + 2) ** 3 / 2

def step_open(k, held, dt):
    return min(1, k + dt / OPEN) if held else max(0, k - dt / CLOSE)

def sim(dts, held_frames, variant, interval):
    """variant: 'uncapped' (V1 / before), 'capped-both' (the build), 'fixed' (open-only cap + cameraK guard)."""
    of = k = 0.0
    now, last = 0.0, -1e9
    worst_gap = 0.0          # max k - of over all frames
    k_at_close = None
    strobes = 0
    prev_drawn = "game"
    max_open_step = 0.0
    i = 0
    while i < 20000:
        dt = dts(i); held = i < held_frames; now += dt; i += 1
        guard = variant == "fixed" and k > 0
        throttled = not (of > 0 or guard or now - last >= interval) and not held
        if throttled:
            drawn = "game"
        else:
            last = now
            of = step_open(of, held, dt)
            crane_open = of > 0 and held
            if variant == "uncapped":
                cdt = dt
            elif variant == "capped-both":
                cdt = min(dt, MAXDT)
            else:
                cdt = min(dt, MAXDT) if crane_open else dt
            k0 = k
            k = step_open(k, crane_open, cdt)
            if crane_open:
                max_open_step = max(max_open_step, k - k0)
            drawn = "crane" if k > 0 else "game"
        worst_gap = max(worst_gap, k - of)
        if not held and of <= 0 and k_at_close is None:
            k_at_close = k
        if k_at_close is not None and drawn == "crane" and prev_drawn == "game":
            strobes += 1
        prev_drawn = drawn
        if not held and of <= 0 and k <= 0 and i > held_frames + 2:
            break
    return k_at_close, strobes, worst_gap, max_open_step

def hitch(base, h, at):
    return lambda i: h if i == at else base

HOLD = 60  # frames held (1 s at 60 fps: fully open), then released
cases = [
    ("60 fps steady", lambda i: 1 / 60, HOLD),
    ("60 fps, 0.10 s hitch in the close", hitch(1 / 60, 0.10, HOLD + 3), HOLD),
    ("60 fps, 0.20 s hitch in the close", hitch(1 / 60, 0.20, HOLD + 3), HOLD),
    ("60 fps, 0.30 s hitch in the close", hitch(1 / 60, 0.30, HOLD + 3), HOLD),
    ("60 fps, 0.30 s hitch in the open", hitch(1 / 60, 0.30, 5), HOLD),
    ("60 fps, 0.30 s hitch, release mid-open", hitch(1 / 60, 0.30, 5), 12),
    ("30 fps, 0.15 s hitch in the close", hitch(1 / 30, 0.15, 32), 32),
    ("15 fps steady", lambda i: 1 / 15, 16),
    ("12 fps steady", lambda i: 1 / 12, 13),
    ("10 fps steady", lambda i: 0.1, 11),
]
print(f"{'case':42s} {'interval':9s} {'variant':12s} k@UI-closed  strobes  max(k-open)  max open step")
for name, d, held in cases:
    for label, interval in [("1/20", 1 / 20), ("1/6", 1 / 6)]:
        for variant in ["uncapped", "capped-both", "fixed"]:
            kc, st, gap, mos = sim(d, held, variant, interval)
            print(f"{name:42s} {label:9s} {variant:12s} {kc:11.3f}  {st:7d}  {gap:11.4f}  {mos:13.4f}")
