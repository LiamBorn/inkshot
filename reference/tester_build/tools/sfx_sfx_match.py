# Extra placeholder sounds for the "sfx_match" mock-up video (preview/sfx_match: match, movement and UI sounds).
# Loaded by tools/sfx.py; every name here starts with "sfx_match_". Never edit sfx.py from here.
from sfx import *  # noqa: F401,F403  (sound, BANK, VOICE, SR, primitives)
import numpy as np


def _stretch(x, k):
    """play x k times slower (pitch drops with it)"""
    n = int(len(x) * k)
    return np.interp(np.arange(n) / k, np.arange(len(x)), x)


def _fade(x, a=0.01, r=0.05):
    n = len(x); e = np.ones(n); ia = max(1, int(a * SR)); ir = max(1, int(r * SR))
    e[:ia] = np.linspace(0, 1, ia); e[n - ir:] *= np.linspace(1, 0, ir)
    return x * e


def _sat(x, drive=2.0):
    """soft clip so music sits louder at the same peak"""
    m = np.max(np.abs(x)) or 1
    return np.tanh(x / m * drive) / np.tanh(drive)


def _comp(x, amount=0.5, drive=2.0):
    """slow compressor + soft clip: evens out a music loop so it reads at a low bed gain"""
    e = np.sqrt(np.maximum(lp(x ** 2, 6, 1), 1e-9)); e = e / e.max()
    y = x * (e + 0.02) ** (-amount)
    m = np.max(np.abs(y)) or 1
    return np.tanh(y / m * drive) / np.tanh(drive)


def _limit(x, thr=0.4):
    """smooth peak limiter: holds drum / key attacks down so the loop's body plays louder at the same peak"""
    from scipy.ndimage import maximum_filter1d, uniform_filter1d
    a = np.abs(x); m = a.max() or 1; w = int(SR * 0.012)
    e = np.maximum(uniform_filter1d(maximum_filter1d(a, size=2 * w + 1), size=w), 1e-6)  # >= |x| everywhere, smooth
    return x * np.minimum(1.0, thr * m / e)


def _r(seed):
    return np.random.default_rng(seed)


def _noise(d, seed):
    return _r(seed).uniform(-1, 1, int(SR * d))


# ---------------- movement ----------------
@sound("sfx_match_step_low", "S16 today: the own-ink footstep played lower (what enemy ink sounds like now)")
def _():
    x = lp(_noise(0.08, 501), 1200) * env(int(SR * 0.08), 0.002, 0.03) * 0.6
    return _stretch(x, 1.7)


@sound("sfx_match_swim", "Own-ink swim: soft wet swishes + bubbles (1 s, fades out)")
def _():
    d = 1.0
    out = np.zeros(int(SR * d))
    for i, st in enumerate((0.0, 0.3, 0.6)):
        w = lp(_noise(0.28, 510 + i), 700) * adsr(int(SR * 0.28), 0.09, 0.05, 0.6, 0.13)
        put(out, w * 0.8, st)
    return _fade(mix(out, bubbles(d, 10, 300, 750, seed=512) * 0.25), 0.01, 0.25)


# ---------------- feedback ----------------
@sound("sfx_match_heartbeat", "S13 low-HP heartbeat: lub-dub twice, with a click so small speakers hear it")
def _():
    def thud(k, seed):
        return mix(sweep(0.15, 115, 55) * env(int(SR * 0.15), 0.002, 0.07, 4),
                   bp(_noise(0.05, seed), 150, 1000) * env(int(SR * 0.05), 0.001, 0.015) * 0.55) * k
    return mix(thud(1.0, 521), at(thud(0.7, 522), 0.22), at(thud(1.0, 523), 0.78), at(thud(0.7, 524), 1.0))


@sound("sfx_match_grenade_ready", "S10 grenade ready: a little metal clink + wet bloop up (not the special's chime)")
def _():
    clink = mix(bell(0.25, 2349, 9) * 0.45, at(bell(0.25, 3136, 10) * 0.3, 0.05))
    bloop = sweep(0.12, 420, 980) * env(int(SR * 0.12), 0.003, 0.07) * 0.6
    return mix(bloop, at(clink, 0.07))


# ---------------- kills + flags ----------------
@sound("sfx_match_double", "S4 Double Splat stinger: bright two-chord stab + sparkle")
def _():
    c1 = mix(*[tone(0.14, f, "saw") * adsr(int(SR * 0.14), 0.004, 0.05, 0.6, 0.05) * 0.18 for f in (587, 740, 880)])
    c2 = mix(*[tone(0.6, f, "saw") * adsr(int(SR * 0.6), 0.004, 0.1, 0.6, 0.38) * 0.18 for f in (784, 988, 1175)])
    sp = mix(*[at(bell(0.45, f, 6) * 0.22, i * 0.05) for i, f in enumerate([2349, 2794])])
    return mix(lp(c1, 5000), at(lp(c2, 5000), 0.12), at(sp, 0.16))


@sound("sfx_match_triple", "S4 Triple Splat stinger: three chords climbing, cymbal swell, sub hit")
def _():
    chords = [(587, 740, 880), (659, 831, 988), (880, 1109, 1319, 1760)]
    parts = []
    for i, ch in enumerate(chords):
        d = 0.12 if i < 2 else 0.8
        c = mix(*[tone(d, f, "saw") * adsr(int(SR * d), 0.004, 0.06, 0.65, d * 0.45) * 0.17 for f in ch])
        parts.append(at(lp(c, 6000), i * 0.1))
    cym = hp(_noise(1.0, 531), 5000) * adsr(int(SR * 1.0), 0.02, 0.1, 0.5, 0.75) * 0.2
    sp = mix(*[at(bell(0.5, f, 5) * 0.22, i * 0.05) for i, f in enumerate([2349, 2794, 3520])])
    return mix(*parts, at(cym, 0.2), at(sp, 0.24), at(thump(0.4, 95, 38) * 0.9, 0.2))


@sound("sfx_match_alert", "S5 today: the one 'Alert' both teams hear (two flat beeps + cymbal)")
def _():
    beep = lambda: tone(0.12, 700, "square") * adsr(int(SR * 0.12), 0.004, 0.02, 0.7, 0.04) * 0.3
    cym = hp(_noise(0.6, 541), 4000) * env(int(SR * 0.6), 0.002, 0.3, 3) * 0.35
    return mix(beep(), at(beep(), 0.18), at(cym, 0.18))


@sound("sfx_match_flag_ours", "S5 good news: we grabbed their flag, bright rising chime")
def _():
    notes = [1319, 1568, 2093, 2637]
    ch = mix(*[at(bell(0.6, f, 4.5) * 0.3, i * 0.065) for i, f in enumerate(notes)])
    shimmer = hp(_noise(0.6, 551), 6000) * adsr(int(SR * 0.6), 0.05, 0.1, 0.4, 0.4) * 0.08
    body = mix(*[tone(0.5, f, "tri") * adsr(int(SR * 0.5), 0.01, 0.1, 0.5, 0.3) * 0.12 for f in (523, 659, 784)])
    return mix(at(body, 0.2), ch, at(shimmer, 0.15))


# ---------------- match flow ----------------
@sound("sfx_match_30s", "S8 '30 seconds left': quicker, higher three-stab call-out than the 1-minute one")
def _():
    def stab(d, fs, k=0.2):
        return lp(mix(*[tone(d, f, "saw") * adsr(int(SR * d), 0.004, 0.04, 0.6, d * 0.4) * k for f in fs]), 4500)
    tick = lambda: bp(_noise(0.03, 561), 2500, 7000) * env(int(SR * 0.03), 0.0005, 0.008) * 0.6
    return mix(tick(), at(tick(), 0.1), at(stab(0.1, (523, 659, 784)), 0.2), at(stab(0.1, (587, 740, 880)), 0.32),
               at(stab(0.5, (659, 831, 988, 1319)), 0.44))


# ---------------- music (S6) ----------------
def _kick(k=0.9): return thump(0.2, 120, 45) * k
def _snare(seed, k=0.35): return bp(_noise(0.15, seed), 1200, 6000) * env(int(SR * 0.15), 0.001, 0.05) * k
def _hat(seed, k=0.2, d=0.04): return hp(_noise(d, seed), 7000) * env(int(SR * d), 0.0005, 0.01) * k


@sound("sfx_match_lobby", "S6 lobby loop: calm 100 bpm keys + round bass + soft shaker, 2 bars Cmaj7 -> Am7 (4.8 s)")
def _():
    beat = 0.6; bar = 4 * beat; d = 2 * bar; out = np.zeros(int(SR * d))
    chords = [(261.63, 329.63, 392.0, 493.88), (220.0, 261.63, 329.63, 392.0)]  # Cmaj7 -> Am7, one per bar
    for ci, ch in enumerate(chords):
        st = ci * bar
        for k in range(2):  # two soft key hits per chord, on beats 1 and 3
            for f in ch:
                n = int(SR * 1.4)
                x = (tone(1.4, f, "tri") * 0.5 + tone(1.4, f * 2) * 0.15) * env(n, 0.006, 1.0, 2.5)
                put(out, lp(x, 2200) * 0.17, st + k * 2 * beat)
        put(out, tone(0.5, ch[0] / 2) * env(int(SR * 0.5), 0.01, 0.3) * 0.45, st)
        put(out, tone(0.4, ch[0] / 2 * 1.5) * env(int(SR * 0.4), 0.01, 0.25) * 0.3, st + 1.5 * beat)
        put(out, tone(0.5, ch[0] / 2) * env(int(SR * 0.5), 0.01, 0.3) * 0.38, st + 2 * beat)
    for i in range(int(d / (beat / 2))):
        put(out, _hat(570 + i, 0.08 if i % 2 else 0.05, 0.05), i * beat / 2)
    for i in (1, 3, 5, 7):
        put(out, bp(_noise(0.03, 580 + i), 1500, 4000) * env(int(SR * 0.03), 0.0005, 0.01) * 0.18, i * beat)
    return _fade(_limit(_comp(out, 0.5, 2.0), 0.45), 0.08, 0.35)


@sound("sfx_match_battle", "S6 battle loop: the music_loop placeholder, 3 bars at 120 bpm (exactly 6.0 s; the riser rides its last 3 beats)")
def _():
    x = np.asarray(BANK["music_loop"][1](), dtype=np.float64)[: int(SR * 6.0)]
    return _fade(_limit(_comp(x, 0.55, 2.2), 0.4), 0.005, 0.02)


@sound("sfx_match_riser", "S6 riser: 1.5 s (3 beats) noise + pitch sweep and a snare roll that lands on the next bar")
def _():
    d = 1.5
    air = whoosh(d, 300, 7000, True) * np.linspace(0.2, 1, int(SR * d)) * 0.7
    pitch = lp(sweep(d, 220, 880, "exp", "saw"), 3000) * np.linspace(0, 1, int(SR * d)) ** 2 * 0.25
    roll = np.zeros(int(SR * d)); st = 0.0; i = 0
    while st < d - 0.03:
        gap = 0.25 if st < 0.75 else (0.125 if st < 1.125 else 0.0625)
        put(roll, _snare(590 + i, 0.12 + 0.25 * st / d), st); st += gap; i += 1
    out = mix(air, pitch, roll)
    out[-int(SR * 0.004):] *= np.linspace(1, 0, int(SR * 0.004))
    return out


@sound("sfx_match_final", "S6 final-minute loop: same tempo, driving four-on-the-floor + 16th hats + lead, crash on 1 (4.7 s)")
def _():
    d = 4.7; out = np.zeros(int(SR * d)); beat = 0.5
    roots = [123.47, 98.0, 123.47]  # B -> G -> B
    for b in range(3):
        for k in range(8):
            st = b * 2.0 + k * 0.25
            if st >= d: break
            f = roots[b] * (2 if k % 2 else 1)
            n = tone(0.2, f, "saw"); put(out, lp(n, 1100) * env(len(n), 0.004, 0.12) * 0.38, st)
        for k in range(4):
            st = b * 2.0 + k * beat
            if st < d: put(out, _kick(0.95), st)
            if k % 2 and st < d: put(out, _snare(600 + b * 4 + k, 0.42), st)
        for k in range(16):
            st = b * 2.0 + k * 0.125
            if st < d: put(out, _hat(610 + b * 16 + k, 0.2 if k % 2 else 0.12), st)
        arp = [roots[b] * 4 * m for m in (1, 1.26, 1.5, 2, 1.5, 1.26, 1, 1.26)]
        for k, f in enumerate(arp):
            st = b * 2.0 + k * 0.25
            if st < d: put(out, lp(tone(0.16, f, "square"), 3500) * env(int(SR * 0.16), 0.003, 0.08) * 0.13, st)
    put(out, hp(_noise(1.2, 640), 4500) * env(int(SR * 1.2), 0.002, 0.6, 3) * 0.3, 0.0)
    return _fade(_limit(_comp(out, 0.55, 2.2), 0.4), 0.002, 0.4)


@sound("sfx_match_results", "S6 results bed: warm slow chords C F G C + bell melody under the end show (4.8 s)")
def _():
    d = 4.8; out = np.zeros(int(SR * d))
    chords = [(261.63, 329.63, 392.0), (174.61, 220.0, 261.63), (196.0, 246.94, 293.66), (261.63, 329.63, 392.0)]  # C, F, G, C
    for ci, ch in enumerate(chords):
        st = ci * 1.13; n = int(SR * 1.5)
        for f in ch:
            x = (tone(1.5, f, "tri") * 0.5 + tone(1.5, f * 2) * 0.1) * adsr(n, 0.12, 0.3, 0.7, 0.5)
            put(out, lp(x, 1800) * 0.2, st)
        put(out, lp(tone(1.3, ch[0] / 2, "tri"), 400) * adsr(int(SR * 1.3), 0.05, 0.3, 0.6, 0.4) * 0.3, st)
    mel = [1047, 1319, 1568, 1319, 1397, 1760, 1568, 1175, 1568, 2093, 1976, 2093, 1568, 1319]
    for i, f in enumerate(mel):
        put(out, bell(0.7, f, 4.5) * 0.12, 0.1 + i * 0.31)
    return _fade(_comp(out, 0.4, 1.6), 0.25, 0.45)


# ---------------- emotes (S14) ----------------
@sound("sfx_match_wheel_open", "S14 emote wheel opens: soft swish up + pop")
def _():
    return mix(whoosh(0.16, 800, 3200, True) * 0.4, at(sweep(0.07, 520, 980) * env(int(SR * 0.07), 0.002, 0.04) * 0.55, 0.12))


@sound("sfx_match_wheel_tick", "S14 emote wheel: soft woody tick as the pointer crosses a slot")
def _():
    return mix(tone(0.03, 1250, "tri") * env(int(SR * 0.03), 0.0008, 0.01) * 0.55,
               bp(_noise(0.012, 650), 2000, 6000) * env(int(SR * 0.012), 0.0003, 0.003) * 0.3)


@sound("sfx_match_emote_cheer", "S14 'Cheer' emote: party horn toot + confetti crackle")
def _():
    d = 0.5; t = t_(d)
    f = (420 + 120 * np.clip(t / 0.08, 0, 1)) * (1 + 0.02 * np.sin(2 * np.pi * 17 * t))
    horn = lp(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.5 + signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * 0.5, 2800)
    horn = horn * adsr(len(t), 0.02, 0.05, 0.8, 0.12) * 0.45
    crack = np.zeros(int(SR * 1.0)); r = _r(660)
    for _ in range(26):
        st = r.uniform(0.35, 0.95); b = hp(_noise(0.008, int(r.integers(1, 9999))), 3000) * env(int(SR * 0.008), 0.0002, 0.002)
        put(crack, b * r.uniform(0.2, 0.6), st)
    spark = mix(*[at(bell(0.4, fr, 7) * 0.14, 0.4 + i * 0.06) for i, fr in enumerate((2093, 2637, 3136))])
    return mix(horn, crack, spark)


@sound("sfx_match_emote_dance", "S14 'Dance' emote: four bouncy bloops, C E G C")
def _():
    out = np.zeros(int(SR * 0.85))
    for i, f in enumerate((262, 330, 392, 523)):
        b = sweep(0.14, f * 0.7, f) * env(int(SR * 0.14), 0.003, 0.08) * 0.6
        put(out, b, i * 0.16)
        put(out, _hat(670 + i, 0.12, 0.03), i * 0.16 + 0.08)
    return out


# ---------------- ambience (S12) ----------------
@sound("sfx_match_harbour", "S12 Tidewater ambience: harbour wind + lapping water + two distant gulls (3 s)")
def _():
    d = 3.0; n = int(SR * d); t = np.arange(n) / SR
    wind = lp(_noise(d, 680), 520) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.35 * t + 1.0)) * 0.9
    gust = bp(_noise(d, 681), 700, 1900) * np.clip(np.sin(np.pi * np.clip((t - 0.9) / 1.6, 0, 1)), 0, 1) ** 2 * 0.35
    lap = np.zeros(n); r = _r(682)
    for st in (0.15, 0.85, 1.5, 2.2, 2.7):
        L = r.uniform(0.35, 0.5)
        put(lap, lp(_noise(L, int(r.integers(1, 9999))), 380) * adsr(int(SR * L), 0.12, 0.05, 0.6, 0.25) * 0.9, st)

    def gull(fs, dist, seed):
        dd = 0.42; tt = t_(dd)
        f = np.interp(tt, [0, 0.07, 0.2, dd], [fs[0], fs[1], fs[2], fs[2] * 0.85])
        f = f * (1 + 0.012 * np.sin(2 * np.pi * 26 * tt))
        ph = 2 * np.pi * np.cumsum(f) / SR
        x = np.sin(ph) * 0.6 + np.sin(2 * ph) * 0.3 + np.sin(3 * ph) * 0.15
        x = x * adsr(len(tt), 0.02, 0.08, 0.7, 0.18)
        return lp(x, 4200 - 1600 * dist) * (0.45 - 0.2 * dist)

    gulls = mix(at(gull((1500, 2500, 1500), 0.2, 1), 0.55), at(gull((1400, 2300, 1350), 0.2, 2), 1.02),
                at(gull((1300, 2100, 1250), 0.7, 3), 2.05))
    return _fade(_comp(mix(wind, gust, lap, gulls), 0.35, 1.4), 0.45, 0.7)
