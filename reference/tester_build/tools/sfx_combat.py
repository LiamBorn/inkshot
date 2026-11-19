# Extra sounds for the "combat" mock-up video (preview/combat: V3, S2, V4+S4, V10, V11, V13+S13).
# Every name starts with "combat_". Loaded by tools/sfx.py (never edit sfx.py from here).
from sfx import *  # noqa: F401,F403  (sound, BANK, primitives, np)

# The music bed timeline. These numbers MUST match preview/combat/combat.js (BED_START, MUFFLE_AT, MUFFLE_END, DUR).
BED_START, MUFFLE_AT, MUFFLE_END, END = 0.3, 40.55, 44.4, 46.4


def _stretch(x, k):
    """play x k times slower (pitch drops with it, like a slowed tape)"""
    n = int(len(x) * k)
    return np.interp(np.arange(n) / k, np.arange(len(x)), x)


def _tick(semi):
    """the bank's hitmarker tick, a touch longer so the pitch reads, shifted by `semi` semitones"""
    f = 2600 * 2 ** (semi / 12)
    return mix(tone(0.075, f) * env(int(SR * 0.075), 0.0005, 0.026) * 0.6,
               tone(0.05, f * 2) * env(int(SR * 0.05), 0.0005, 0.01) * 0.12,
               hp(noise(0.02), 4000) * env(int(SR * 0.02), 0.0005, 0.005) * 0.35)


def _add_ticks():
    for k in range(5):
        def make(k=k):
            @sound(f"combat_tick{k}", f"S2 hit tick, hit {k + 1} of a quick chain: +{1.5 * k:g} semitones")
            def _():
                return _tick(1.5 * k)
        make()


_add_ticks()


@sound("combat_stinger2", "S4 double-splat stinger: bright two-chord stab + sparkle")
def _():
    c1 = mix(*[tone(0.15, f, "saw") * adsr(int(SR * 0.15), 0.005, 0.05, 0.6, 0.06) * 0.18 for f in (587, 740, 880)])
    c2 = mix(*[tone(0.55, f, "saw") * adsr(int(SR * 0.55), 0.005, 0.1, 0.6, 0.35) * 0.18 for f in (784, 988, 1175)])
    sp = mix(*[at(bell(0.45, f, 6) * 0.22, i * 0.05) for i, f in enumerate([2349, 2794])])
    return mix(lp(c1, 5000), at(lp(c2, 5000), 0.12), at(sp, 0.15))


@sound("combat_stinger3", "S4 triple-splat stinger: bigger three-chord rise, cymbal swell, sparkle, sub hit")
def _():
    chords = [(587, 740, 880), (659, 831, 988), (880, 1109, 1319, 1760)]
    parts = []
    for i, ch in enumerate(chords):
        d = 0.13 if i < 2 else 0.85
        c = mix(*[tone(d, f, "saw") * adsr(int(SR * d), 0.005, 0.06, 0.65, d * 0.45) * 0.17 for f in ch])
        parts.append(at(lp(c, 6000), i * 0.11))
    cym = hp(noise(1.1), 5000) * adsr(int(SR * 1.1), 0.02, 0.1, 0.5, 0.8) * 0.22
    sp = mix(*[at(bell(0.55, f, 5) * 0.22, i * 0.05) for i, f in enumerate([2349, 2794, 3520])])
    sub = thump(0.45, 95, 38) * 0.9
    return mix(*parts, at(cym, 0.22), at(sp, 0.26), at(sub, 0.22))


@sound("combat_nearmiss", "V10 near miss: sharp supersonic crack, then a whizz that falls past the camera")
def _():
    crack = hp(noise(0.014), 2500) * env(int(SR * 0.014), 0.0002, 0.004, 3) * 1.1
    snap = bp(noise(0.05), 1200, 6000) * env(int(SR * 0.05), 0.0005, 0.012) * 0.45
    whizz = whoosh(0.34, 800, 4800, False) * 0.85
    zip_ = sweep(0.26, 2600, 650) * env(int(SR * 0.26), 0.01, 0.12) * 0.18
    return mix(crack, snap, at(whizz, 0.006), at(zip_, 0.01))


@sound("combat_lens_splat", "V11 today: goo slapping onto the camera, close and wet")
def _():
    return mix(lp(noise(0.25), 1400) * env(int(SR * 0.25), 0.001, 0.08, 5) * 1.0, thump(0.18, 180, 60) * 0.7,
               at(bubbles(0.4, 30, 250, 700, seed=9) * 0.35, 0.05),
               at(lp(noise(0.6), 500) * adsr(int(SR * 0.6), 0.05, 0.1, 0.4, 0.3) * 0.25, 0.1))


@sound("combat_slowhit", "V10 replay: the melee hit slowed down (deep bonk + low tail)")
def _():
    y = _stretch(BANK["melee_hit"][1](), 3.0)
    return mix(y, lp(noise(1.2), 300) * env(int(SR * 1.2), 0.01, 0.6, 3) * 0.3)


@sound("combat_slowswing", "V10 replay: the melee swing slowed down")
def _():
    return _stretch(BANK["melee_swing"][1](), 3.0) * 0.8


@sound("combat_replay", "V10 replay cut: quick tape-rewind zip")
def _():
    d = 0.32
    x = sweep(d, 1800, 300, "exp", "saw") * 0.25
    trem = 0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 28 * t_(d)))
    return mix(x * trem * adsr(int(SR * d), 0.01, 0.05, 0.8, 0.08),
               bp(noise(d), 1500, 6000) * adsr(int(SR * d), 0.02, 0.05, 0.5, 0.1) * 0.3)


@sound("combat_shot_muffled", "S13 an AK shot heard through the low-HP muffle (low-passed)")
def _():
    return lp(BANK["shot_ak"][1](), 450, 4)


@sound("combat_heartbeat", "S13 low HP heartbeat (lub-dub, twice), with enough click to hear on small speakers")
def _():
    def thud(k):
        return mix(sweep(0.15, 110, 55) * env(int(SR * 0.15), 0.002, 0.07, 4),
                   bp(noise(0.05), 150, 900) * env(int(SR * 0.05), 0.001, 0.015) * 0.5) * k
    return mix(thud(1.0), at(thud(0.7), 0.22), at(thud(1.0), 0.9), at(thud(0.7), 1.12))


# ---- music bed: one continuous loop, with a low-passed copy for the low-HP muffle ----
_cache = {}


def _bed_track():
    if "x" not in _cache:
        one = BANK["music_loop"][1]()
        n = int((END - BED_START + 0.5) * SR)
        _cache["x"] = np.tile(one, n // len(one) + 1)[:n]
    return _cache["x"]


def _ramp(n, pts):
    """gain envelope through (seconds, value) points"""
    t = np.arange(n) / SR
    xs, ys = zip(*pts)
    return np.interp(t, xs, ys)


@sound("combat_bed", "Music bed (match loop) for the whole video; dips out while the S13 muffle plays")
def _():
    x = _bed_track()[: int((END - BED_START) * SR)]
    a, b, e = MUFFLE_AT - BED_START, MUFFLE_END - BED_START, END - BED_START
    g = _ramp(len(x), [(0, 0), (1.0, 1), (a, 1), (a + 0.08, 0), (b, 0), (b + 0.15, 1), (e - 1.4, 1), (e, 0)])
    return x * g


@sound("combat_bed_muffled", "Music bed through the S13 low-HP muffle (low-passed, a little quieter)")
def _():
    x = _bed_track()
    i0, i1 = int((MUFFLE_AT - BED_START) * SR), int((MUFFLE_END - BED_START + 0.15) * SR)
    y = lp(x[i0 - int(0.3 * SR): i1], 380, 4)[int(0.3 * SR):]  # filter with a lead-in so it starts settled
    d = len(y) / SR
    return y * _ramp(len(y), [(0, 0), (0.08, 1), (d - 0.15, 1), (d, 0)])
