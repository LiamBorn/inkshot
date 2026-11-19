# Extra placeholder sounds for the "world" mock-up video (preview/world: ink and the world). Loaded by tools/sfx.py.
# Every name starts with "world_".
from sfx import *  # noqa: F401,F403  (sound, VOICE, primitives, np, signal)


@sound("world_hiss", "V2 standing in enemy ink: steam hiss + fizzing bubble pops (4.2 s loop)")
def _():
    d = 4.2
    tt = t_(d)
    n = noise(d)
    hiss = bp(n, 3500, 11000) * 0.5 + bp(n, 1800, 3500) * 0.15
    mod = 0.75 + 0.25 * np.sin(2 * np.pi * 1.3 * tt) * np.sin(2 * np.pi * 0.37 * tt + 1.0)
    fizz = bubbles(d, 26, 700, 2200, seed=11) * 0.45
    pops = np.zeros(int(SR * d)); r = np.random.default_rng(5)
    for _ in range(40):
        st = r.uniform(0, d - 0.03)
        b = bp(noise(0.012), 2000, 8000) * env(int(SR * 0.012), 0.0003, 0.003)
        put(pops, b * r.uniform(0.2, 0.6), st)
    sizzle = lp(noise(d), 500) * 0.12
    out = mix(hiss * mod, fizz, pops, sizzle)
    return out * adsr(len(out), 0.15, 0.1, 1.0, 0.7)


@sound("world_glint", "V8 fresh-ink glint: tiny bright sparkle ting (soft)")
def _():
    d = 0.7
    a = bell(d, 2349, 7.0) * 0.5
    b = at(bell(d - 0.06, 3520, 9.0) * 0.35, 0.06)
    sh = hp(noise(0.25), 6000) * env(int(SR * 0.25), 0.002, 0.08) * 0.12
    return mix(a, b, sh)


@sound("world_splash", "V7 falling into the sea: plunge + white-water splash + droplet patter + gurgle")
def _():
    d = 1.6
    plunge = thump(0.35, 140, 50) * 0.9
    body = lp(noise(0.9), 4500) * env(int(SR * 0.9), 0.004, 0.28, 4) * 0.9
    hiss = bp(noise(1.0), 2500, 9000) * env(int(SR * 1.0), 0.01, 0.35, 3) * 0.35
    patter = np.zeros(int(SR * d)); r = np.random.default_rng(9)
    for _ in range(70):
        st = r.uniform(0.25, 1.45); L = 0.02
        b = bp(noise(L), 1500, 7000) * env(int(SR * L), 0.0005, 0.006)
        put(patter, b * r.uniform(0.1, 0.45) * (1.3 - st / 1.6), st)
    gurgle = at(bubbles(0.8, 22, 180, 520, seed=4) * 0.5, 0.15)
    return mix(plunge, body, hiss, patter, gurgle)


@sound("world_ripple", "V6 a shot dies on a base field panel: soft energy 'bwom' + shimmer")
def _():
    d = 0.55
    tt = t_(d)
    b = sweep(d, 520, 180) * (0.6 + 0.4 * np.sin(2 * np.pi * 28 * tt)) * env(int(SR * d), 0.004, 0.22) * 0.8
    sh = bp(noise(d), 3000, 8000) * env(int(SR * d), 0.002, 0.12) * 0.18
    tick = bp(noise(0.02), 1500, 5000) * env(int(SR * 0.02), 0.0005, 0.005) * 0.4
    return mix(b, sh, tick)


@sound("world_zap", "V6/S19 an enemy bumps a base field: electric zap crackle + buzz")
def _():
    d = 0.8
    tt = t_(d)
    buzz = signal.sawtooth(2 * np.pi * 95 * tt) * 0.5 + np.sign(np.sin(2 * np.pi * 190 * tt)) * 0.2
    buzz = bp(buzz, 150, 3000) * env(len(tt), 0.002, 0.3, 3)
    cr = np.zeros(len(tt)); r = np.random.default_rng(13)
    for _ in range(60):
        st = r.uniform(0, 0.5) ** 1.5; L = r.uniform(0.003, 0.012)
        b = hp(noise(L), 2500) * env(int(SR * L), 0.0002, L * 0.3)
        put(cr, b * r.uniform(0.3, 1.0), st)
    snap = hp(noise(0.03), 1500) * env(int(SR * 0.03), 0.0003, 0.01)
    return mix(buzz, cr * 0.8, snap)


@sound("world_pad_idle", "V5 jump pad idle: soft airy shimmer hum (1.8 s)")
def _():
    d = 1.8
    tt = t_(d)
    hum = (np.sin(2 * np.pi * 392 * tt) + 0.5 * np.sin(2 * np.pi * 588 * tt) + 0.25 * np.sin(2 * np.pi * 784 * tt)) * (0.7 + 0.3 * np.sin(2 * np.pi * 5 * tt))
    air = bp(noise(d), 1500, 6000) * 0.25
    return mix(hum * 0.4, air) * adsr(len(tt), 0.35, 0.1, 0.8, 0.6)


@sound("world_bed", "world video: soft music bed for the whole video (45 s, C Am F G pads + pluck), fades in and out")
def _():
    d = 45.0
    out = np.zeros(int(SR * d))
    chords = [(261.63, 329.63, 392.0), (220.0, 261.63, 329.63), (174.61, 220.0, 261.63), (196.0, 246.94, 293.66)]
    bar = 2.0
    for i in range(int(d / bar) + 1):
        st = i * bar; ch = chords[i % 4]; L = bar + 0.6
        p = mix(*[tone(L, f, "tri") * 0.18 + tone(L, f * 0.5) * 0.12 for f in ch])
        p = lp(p, 1400) * adsr(int(SR * L), 0.4, 0.2, 0.75, 0.6)
        put(out, p, st)
        for k in range(4):
            f = ch[k % 3] * 2
            put(out, tone(0.3, f, "tri") * env(int(SR * 0.3), 0.003, 0.12) * 0.12, st + k * 0.5)
        bs = tone(bar * 0.9, ch[0] / 2) * adsr(int(SR * bar * 0.9), 0.02, 0.2, 0.6, 0.3) * 0.25
        put(out, bs, st)
    return out * adsr(len(out), 1.0, 0.1, 1.0, 2.0)
