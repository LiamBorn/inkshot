# Extra sounds for the "tools" mock-up video (Tester tools: report a bug, build line, BOT tags, admin playtest page).
# Loaded by tools/sfx.py; every name here starts with "tools_".
from sfx import *  # noqa: F401,F403  (sound, primitives, np, SR)


@sound("tools_bed", "Tester tools video: soft UI music bed, 8 s loop (C Am F G pads + light pluck)")
def _():
    d = 8.0
    out = np.zeros(int(SR * d))
    chords = [(261.63, 329.63, 392.0), (220.0, 261.63, 329.63), (174.61, 220.0, 261.63), (196.0, 246.94, 293.66)]
    for i, ch in enumerate(chords):
        st = i * 2.0
        n = int(SR * 2.1)
        for f in ch:
            x = (tone(2.1, f, "tri") * 0.5 + tone(2.1, f * 2.0) * 0.12) * adsr(n, 0.25, 0.4, 0.6, 0.6)
            put(out, lp(x, 1600) * 0.2, st)
        for k in range(4):  # a quiet pluck on each beat
            f = ch[k % 3] * 2
            p = tone(0.3, f) * env(int(SR * 0.3), 0.002, 0.12) * 0.1
            put(out, p, st + k * 0.5)
        put(out, lp(tone(1.9, ch[0] / 2, "tri"), 400) * adsr(int(SR * 1.9), 0.05, 0.3, 0.5, 0.4) * 0.22, st)
    return out


@sound("tools_hold", "Tester tools: hold-to-open fill (rising soft tone with ticks)")
def _():
    d = 0.55
    x = sweep(d, 420, 980) * adsr(int(SR * d), 0.03, 0.1, 0.8, 0.08) * 0.4
    ticks = np.zeros(int(SR * d))
    for st in np.arange(0, d - 0.03, 0.09):
        put(ticks, tone(0.02, 1600) * env(int(SR * 0.02), 0.001, 0.006) * 0.3, st)
    return mix(x, ticks)
