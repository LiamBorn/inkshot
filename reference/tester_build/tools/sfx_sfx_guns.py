# Extra sounds for the "sfx_guns" mock-up video (preview/sfx_guns: S1 per-gun shots, S18 reloads, S17 zoom / top-up,
# S2 hit combo, S9 grenade). Every name starts with "sfx_guns_". Loaded by tools/sfx.py (never edit sfx.py from here).
# Synthesized placeholders that show the intent of each sound, not final audio.
# Nothing here renders at import time (the shared noise generator must stay untouched until a mix asks for a sound).
from sfx import *  # noqa: F401,F403  (sound, BANK, primitives, np)

# Timings the page draws in sync with (preview/sfx_guns/sfx_guns.js has the same numbers).
TOPUP_STEPS = [0.05, 0.25, 0.45, 0.65, 0.85]                  # one soft tick per round going back in
FUSE = [0.0, 0.26, 0.48, 0.66, 0.81, 0.93, 1.03, 1.11, 1.18]   # fuse ticks speed up toward the blast


# ---------- small parts ----------
def _click(lo=2000, hi=7000, d=0.02, g=0.8):
    """dry mechanical click"""
    return bp(noise(d), lo, hi) * env(int(SR * d), 0.0003, d * 0.3) * g


def _clack(f0=900, d=0.06, g=0.8):
    """metal on metal: a click plus a short two-partial ring"""
    ring = mix(tone(d, f0) * 0.3, tone(d, f0 * 1.53) * 0.2) * env(int(SR * d), 0.0005, d * 0.4)
    return mix(_click(1500, 6000, 0.025, g), ring * g)


def _slide(d=0.12, lo=1200, hi=4000, g=0.4):
    """a part sliding along metal"""
    return bp(noise(d), lo, hi) * adsr(int(SR * d), d * 0.3, 0.02, 0.6, d * 0.4) * g


def _glug(d=0.18, f0=300, f1=160, g=0.4):
    """the wet ink layer: a falling bloop with a few bubbles"""
    return mix(sweep(d, f0, f1) * env(int(SR * d), 0.01, d * 0.5) * g, bubbles(d, 25, 300, 800, seed=4) * g * 0.4)


def _far(x):
    """heard a few metres away: duller, with a little room"""
    y = lp(x, 2200, 2)
    return mix(y, at(y * 0.22, 0.06), at(y * 0.1, 0.13))


# ---------- S1: equip + the guns the base bank has no sound for ----------
@sound("sfx_guns_equip", "S1 equip (light guns): cloth swish, a click, a small ink slosh")
def _():
    return mix(whoosh(0.2, 800, 3500, True) * 0.35, at(_clack(1100, 0.05, 0.7), 0.17), at(_glug(0.15, 420, 250, 0.25), 0.19))


@sound("sfx_guns_equip_heavy", "S1 equip (heavy guns): deeper swish, a heavy clack, an ink slosh")
def _():
    return mix(whoosh(0.26, 500, 2500, True) * 0.4, at(_clack(700, 0.08, 0.9), 0.22), at(thump(0.12, 150, 70) * 0.6, 0.22),
               at(_glug(0.2, 320, 180, 0.3), 0.25))


def _burst_round(k):
    crack = hp(noise(0.09), 3000) * env(int(SR * 0.09), 0.0003, 0.012, 5) * 0.9
    body = bp(noise(0.08), 700, 3500) * env(int(SR * 0.08), 0.0005, 0.025, 5) * 0.6
    ring = tone(0.08, 3300 + 120 * k) * env(int(SR * 0.08), 0.0005, 0.03) * 0.12
    return mix(crack, body, thump(0.09, 210, 90) * 0.7, ring)


@sound("sfx_guns_burst", "S1 Burst Rifle: three tight, bright cracks 0.07 s apart, then a short wet tail")
def _():
    return mix(_burst_round(0), at(_burst_round(1) * 0.92, 0.07), at(_burst_round(2) * 0.85, 0.14), at(splat(0.25, 1.2) * 0.3, 0.16))


@sound("sfx_guns_pump", "S1 / S18 Shotgun pump: rack back and forward, two chunky clacks")
def _():
    return mix(_slide(0.08, 800, 3000, 0.35), at(_clack(600, 0.07, 0.9), 0.06), at(thump(0.08, 170, 90) * 0.5, 0.06),
               at(_slide(0.06, 900, 3200, 0.3), 0.15), at(_clack(750, 0.07, 1.0), 0.2), at(thump(0.08, 190, 100) * 0.5, 0.2))


@sound("sfx_guns_rocket_hiss", "S1 RPG flight: a fizzing hiss that flutters and falls away as the rocket flies off")
def _():
    d = 1.25; t = t_(d)
    fizz = bp(noise(d), 2500, 7000) * 0.5 * (0.75 + 0.25 * np.sin(2 * np.pi * 23 * t))
    e = adsr(int(SR * d), 0.04, 0.1, 0.85, 0.45) * np.exp(-1.1 * t)
    rumble = lp(noise(d), 180) * e * 0.45
    return mix(fizz * e, whoosh(d, 1500, 6000, False) * 0.6, rumble)


# ---------- S18: reload start / end per gun class, plus a teammate's reload ----------
@sound("sfx_guns_rl_rifle_start", "S18 Rifle reload start: mag release click, mag slides out, ink slosh")
def _():
    return mix(_click(2500, 8000, 0.015, 0.7), at(_slide(0.12, 900, 3000, 0.35), 0.03), at(_glug(0.2, 330, 170, 0.35), 0.1))


@sound("sfx_guns_rl_rifle_end", "S18 Rifle reload end: the mag seats with a clack, the charging handle racks")
def _():
    return mix(_clack(800, 0.07, 1.0), thump(0.08, 160, 80) * 0.5, at(_slide(0.06, 1500, 4500, 0.3), 0.14), at(_clack(1250, 0.05, 0.8), 0.2))


@sound("sfx_guns_rl_pistol_start", "S18 Pistol reload start: a light click and the mag drops")
def _():
    return mix(_click(3000, 9000, 0.012, 0.6), at(_slide(0.07, 1500, 5000, 0.25), 0.02), at(_glug(0.12, 450, 260, 0.25), 0.06))


@sound("sfx_guns_rl_pistol_end", "S18 Pistol reload end: the mag snaps in, the slide releases")
def _():
    return mix(_clack(1300, 0.045, 0.85), at(_clack(1700, 0.04, 0.7), 0.11))


@sound("sfx_guns_rl_shell", "S18 Shotgun shell in: a small click and a wet plop")
def _():
    return mix(_click(1500, 5000, 0.015, 0.6), at(sweep(0.07, 380, 640) * env(int(SR * 0.07), 0.002, 0.035) * 0.45, 0.01))


@sound("sfx_guns_rl_bolt_open", "S18 Sniper reload start: the bolt goes up and back (metal scrape)")
def _():
    return mix(_clack(900, 0.05, 0.7), at(_slide(0.14, 700, 2600, 0.45), 0.05), at(_glug(0.18, 280, 150, 0.25), 0.12))


@sound("sfx_guns_rl_bolt_close", "S18 Sniper reload end: the bolt goes forward and locks down (heavy clack)")
def _():
    return mix(_slide(0.1, 800, 2800, 0.35), at(_clack(650, 0.09, 1.0), 0.09), at(thump(0.1, 140, 70) * 0.6, 0.09))


@sound("sfx_guns_rl_far_start", "S18 a teammate's rifle reload start, heard a few metres away (duller, a little room)")
def _():
    return _far(BANK["sfx_guns_rl_rifle_start"][1]())


@sound("sfx_guns_rl_far_end", "S18 a teammate's rifle reload end, heard a few metres away")
def _():
    return _far(BANK["sfx_guns_rl_rifle_end"][1]())


# ---------- S17: zoom out + top-up ----------
@sound("sfx_guns_ads_out", "S17 Aim zoom out: a soft click, then a falling swish")
def _():
    return mix(bp(noise(0.02), 3000, 8000) * env(int(SR * 0.02), 0.0005, 0.006) * 0.4, at(whoosh(0.18, 1200, 4500, False) * 0.4, 0.01))


@sound("sfx_guns_topup", "S17 Top-up: a short ink trickle with one soft tick per round going back in")
def _():
    d = 1.0
    trickle = bubbles(d, 26, 500, 1300, seed=12) * adsr(int(SR * d), 0.05, 0.1, 0.8, 0.25) * 0.35
    ticks = np.zeros(int(SR * d))
    for k, st in enumerate(TOPUP_STEPS):
        b = mix(sweep(0.05, 600 + 90 * k, 900 + 120 * k) * env(int(SR * 0.05), 0.002, 0.025) * 0.45, _click(2500, 7000, 0.012, 0.25))
        put(ticks, b, st)
    return mix(trickle, ticks)


# ---------- S2: the hit tick that climbs 1.5 semitones per quick hit ----------
def _tick(semi):
    f = 2400 * 2 ** (semi / 12)
    return mix(tone(0.07, f) * env(int(SR * 0.07), 0.0005, 0.025) * 0.6, tone(0.05, f * 2) * env(int(SR * 0.05), 0.0005, 0.01) * 0.12,
               hp(noise(0.02), 4000) * env(int(SR * 0.02), 0.0005, 0.005) * 0.35)


def _add_ticks():
    for k in range(5):
        def make(k=k):
            @sound(f"sfx_guns_tick{k}", f"S2 hit tick, quick hit {k + 1} of a chain: +{1.5 * k:g} semitones")
            def _():
                return _tick(1.5 * k)
        make()


_add_ticks()


# ---------- S9: grenade fuse + blast ----------
@sound("sfx_guns_fuse", "S9 Grenade fuse: a soft wet tick that speeds up toward the blast (no harsh beep)")
def _():
    out = np.zeros(int(SR * 1.3))
    for k, st in enumerate(FUSE):
        f = 700 + 45 * k
        b = mix(sweep(0.045, f, f * 1.5) * env(int(SR * 0.045), 0.002, 0.02) * 0.6, lp(noise(0.03), 1500) * env(int(SR * 0.03), 0.001, 0.01) * 0.3)
        put(out, b * (0.6 + 0.05 * k), st)
    return out


@sound("sfx_guns_gren_blast", "S9 Grenade blast: a punchy pop and a big wet ink splash (smaller than the rocket)")
def _():
    return mix(thump(0.4, 150, 40) * 1.2, lp(noise(0.6), 1500) * env(int(SR * 0.6), 0.002, 0.25, 4) * 0.9,
               at(splat(0.6, 1.0) * 0.9, 0.02), at(bubbles(0.5, 30, 300, 900, seed=21) * 0.3, 0.15))
