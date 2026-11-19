# Extra sounds for the "fixes" mock-up video (Fixes testers would hit: today -> after the fix).
# Loaded by tools/sfx.py; every name here starts with "fixes_".
from sfx import *  # noqa: F401,F403  (sound, primitives, np, SR)


@sound("fixes_bed", "Fixes video: light music bed, 8 s loop (Am F C G soft pads + quiet pluck on the beat)")
def _():
    d = 8.0
    out = np.zeros(int(SR * d))
    chords = [(220.0, 261.63, 329.63), (174.61, 220.0, 261.63), (261.63, 329.63, 392.0), (196.0, 246.94, 293.66)]
    for i, ch in enumerate(chords):
        st = i * 2.0
        n = int(SR * 2.1)
        for f in ch:
            x = (tone(2.1, f, "tri") * 0.5 + tone(2.1, f * 2.0) * 0.1) * adsr(n, 0.3, 0.4, 0.6, 0.6)
            put(out, lp(x, 1400) * 0.2, st)
        for k in range(4):  # a quiet pluck on each beat, offbeat lift on the last one
            f = ch[(k + i) % 3] * 2
            p = tone(0.28, f) * env(int(SR * 0.28), 0.002, 0.1) * (0.08 if k < 3 else 0.06)
            put(out, p, st + k * 0.5)
        put(out, lp(tone(1.9, ch[0] / 2, "tri"), 380) * adsr(int(SR * 1.9), 0.05, 0.3, 0.5, 0.4) * 0.2, st)
    return out


@sound("fixes_wipe", "Fixes video: soft swish for the TODAY -> AFTER wipe")
def _():
    return whoosh(0.3, 500, 2600, True) * 0.5


@sound("fixes_bed_end", "Fixes video: last pass of the bed; ends on a soft Am chord that fades out in 1.3 s")
def _():
    d = 7.3
    out = np.zeros(int(SR * d))
    chords = [(220.0, 261.63, 329.63), (174.61, 220.0, 261.63), (261.63, 329.63, 392.0), (220.0, 261.63, 329.63)]
    for i, ch in enumerate(chords):
        st = i * 2.0
        last = i == 3
        L = 1.3 if last else 2.1
        n = int(SR * L)
        for f in ch:
            e = adsr(n, 0.2, 0.3, 0.6, 1.0) if last else adsr(n, 0.3, 0.4, 0.6, 0.6)
            x = (tone(L, f, "tri") * 0.5 + tone(L, f * 2.0) * 0.1) * e
            put(out, lp(x, 1400) * 0.2, st)
        if not last:
            for k in range(4):
                f = ch[(k + i) % 3] * 2
                p = tone(0.28, f) * env(int(SR * 0.28), 0.002, 0.1) * (0.08 if k < 3 else 0.06)
                put(out, p, st + k * 0.5)
        put(out, lp(tone(L - 0.2, ch[0] / 2, "tri"), 380) * adsr(int(SR * (L - 0.2)), 0.05, 0.3, 0.5, 0.4 if not last else 0.8) * 0.2, st)
    return out
