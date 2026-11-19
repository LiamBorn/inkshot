# Extra placeholder sounds for the "abilities" mock-up video (preview/abilities). Loaded by tools/sfx.py.
# Every name starts with "abilities_".
from sfx import *  # noqa: F401,F403  (sound, VOICE, primitives)


@sound("abilities_jet", "Tidal Slam rise: ink jet gush pushing the slammer up (1.7 s)")
def _():
    d = 1.7
    gush = whoosh(d, 250, 2200, True) * 0.7
    rumble = lp(noise(d), 220) * adsr(int(SR * d), 0.25, 0.2, 0.7, 0.5) * 0.9
    fizz = bubbles(d, 26, 380, 1100, seed=21) * 0.35
    return mix(gush, rumble, fizz)


@sound("abilities_warn", "Danger zone appears: two soft low pulses (not an alarm)")
def _():
    out = np.zeros(int(SR * 0.7))
    for st, f in ((0.0, 330), (0.24, 262)):
        n = int(SR * 0.2)
        b = (tone(0.2, f, "tri") * 0.7 + tone(0.2, f * 2) * 0.15) * adsr(n, 0.01, 0.05, 0.6, 0.12)
        put(out, b, st)
    return out


@sound("abilities_cloud", "Ink Tempest cloud forming: low swell + soft air")
def _():
    d = 1.2
    swell = lp(noise(d), 260) * adsr(int(SR * d), 0.7, 0.1, 0.8, 0.35) * 1.2
    air = whoosh(d, 300, 1500, True) * 0.35
    return mix(swell, air)


@sound("abilities_rain", "Ink Tempest rain patter only (tail, 2.2 s, fades out)")
def _():
    d = 2.2
    out = np.zeros(int(SR * d)); r = np.random.default_rng(31)
    for _ in range(150):
        st = r.uniform(0.0, d - 0.05)
        b = bp(noise(0.025), 1200, 5500) * env(int(SR * 0.025), 0.0005, 0.007)
        put(out, b * r.uniform(0.15, 0.55), st)
    bed = lp(noise(d), 300) * 0.25
    return mix(out, bed) * adsr(int(SR * d), 0.05, 0.1, 1.0, 0.9)


@sound("abilities_cd_tick", "Cooldown finished: one small soft tick")
def _():
    n = int(SR * 0.07)
    click = bp(noise(0.012), 2500, 7000) * env(int(SR * 0.012), 0.0003, 0.003) * 0.6
    body = (tone(0.07, 1650) + tone(0.07, 3300) * 0.25) * env(n, 0.0008, 0.02)
    return mix(click, body * 0.7)


@sound("abilities_deny_tick", "Refused slide (C4): one soft, dull tick, lower and quieter than the cooldown tick")
def _():
    n = int(SR * 0.06)
    click = lp(noise(0.01), 2600) * env(int(SR * 0.01), 0.0003, 0.003) * 0.35
    body = (tone(0.06, 540, "tri") + tone(0.06, 1080) * 0.12) * env(n, 0.001, 0.016)
    return mix(click, body * 0.55)


def _hiss_grain(seed):
    d = 0.3
    n = np.random.default_rng(seed).uniform(-1, 1, int(SR * d))
    h = bp(n, 2200, 7500) * 0.8 + bp(n, 700, 1400) * 0.35
    whistle = tone(d, 1180) * 0.12
    win = np.hanning(int(SR * d))
    return (h + whistle) * win


@sound("abilities_hiss", "Rocket flight hiss (one 0.3 s grain; chain grains a/b/c with moving pan)")
def _(): return _hiss_grain(101)


@sound("abilities_hiss_b", "Rocket flight hiss, grain b (different noise so the chain does not flutter)")
def _(): return _hiss_grain(202)


@sound("abilities_hiss_c", "Rocket flight hiss, grain c")
def _(): return _hiss_grain(303)
