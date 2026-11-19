# Placeholder SFX for the tester-build plan videos, synthesized from scratch (numpy + scipy; no audio tools on this Mac).
# These are MOCK-UPS of what each sound should feel like, not final game audio.
#   python3 tools/sfx.py bank [outdir]                 every sound as its own WAV (default sfx/bank)
#   python3 tools/sfx.py mix <cues.json> <out.wav>     mix a timeline: {"duration": s, "cues": [{"t": s, "name": n, "gain": g, "pan": -1..1}]}
#   python3 tools/sfx.py list                          names + one-line descriptions
# Announcer lines use macOS `say` (voice "Samantha"); names start with "vo_" (add more to VOICE from an extra bank).
# Extra sounds: put them in tools/sfx_<name>.py (`from sfx import *` then @sound("name", "desc") def _(): ...); never edit
# this file from a parallel session.
import json, os, subprocess, sys, tempfile, wave
import numpy as np
from scipy import signal

SR = 48000
rng = np.random.default_rng(7)

# ---------- primitives ----------
def t_(d): return np.arange(int(SR * d)) / SR
def env(n, a=0.003, d=0.2, curve=4.0):
    """attack (s) then exponential-ish decay over d (s); n samples"""
    t = np.arange(n) / SR
    e = np.where(t < a, t / max(a, 1e-6), np.exp(-curve * (t - a) / max(d, 1e-6)))
    return e
def adsr(n, a, d, s, r):
    t = np.arange(n) / SR; T = n / SR
    e = np.interp(t, [0, a, a + d, max(a + d, T - r), T], [0, 1, s, s, 0])
    return e
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def bp(x, lo, hi, order=2): b, a = signal.butter(order, [lo, hi], btype="band", fs=SR); return signal.lfilter(b, a, x)
def lp(x, f, order=2): b, a = signal.butter(order, f, btype="low", fs=SR); return signal.lfilter(b, a, x)
def hp(x, f, order=2): b, a = signal.butter(order, f, btype="high", fs=SR); return signal.lfilter(b, a, x)
def sweep(d, f0, f1, shape="exp", wave_="sine"):
    t = t_(d)
    f = f0 * (f1 / f0) ** (t / d) if shape == "exp" else f0 + (f1 - f0) * t / d
    ph = 2 * np.pi * np.cumsum(f) / SR
    if wave_ == "sine": return np.sin(ph)
    if wave_ == "tri": return signal.sawtooth(ph, 0.5)
    if wave_ == "square": return np.sign(np.sin(ph)) * 0.6
    return signal.sawtooth(ph)
def tone(d, f, wave_="sine"): return sweep(d, f, f * 1.0000001, "lin", wave_)
def bell(d, f, decay=3.0):
    t = t_(d); x = np.zeros_like(t)
    for k, amp in [(1, 1), (2.76, 0.5), (5.4, 0.25), (8.93, 0.12)]:
        x += amp * np.sin(2 * np.pi * f * k * t) * np.exp(-decay * k ** 0.6 * t)
    return x
def pad(x, d):
    n = int(SR * d)
    return np.pad(x, (0, max(0, n - len(x))))[:n]
def mix(*parts):
    n = max(len(p) for p in parts); out = np.zeros(n)
    for p in parts: out[: len(p)] += p
    return out
def at(x, delay): return np.concatenate([np.zeros(int(SR * delay)), x])
def put(out, b, st):
    i = int(st * SR); j = min(len(out), i + len(b))
    if i < len(out): out[i:j] += b[: j - i]
def norm(x, peak=0.9):
    m = np.max(np.abs(x)) or 1
    return x / m * peak
def bubbles(d, rate=18, f0=500, f1=1400, seed=1):
    r = np.random.default_rng(seed); out = np.zeros(int(SR * d))
    for _ in range(int(rate * d)):
        st = r.uniform(0, d - 0.06); f = r.uniform(f0, f1); L = r.uniform(0.025, 0.06)
        b = sweep(L, f, f * r.uniform(1.4, 2.0)) * env(int(SR * L), 0.002, L * 0.6)
        put(out, b * r.uniform(0.3, 1), st)
    return out
def splat(d=0.35, bright=1.0):
    n = noise(d)
    body = lp(n, 1800 * bright) * env(len(n), 0.002, d * 0.5, 5)
    wet = bubbles(d * 0.8, 40, 300, 900, seed=3) * 0.35
    return mix(body, wet)
def thump(d=0.25, f0=120, f1=45):
    return sweep(d, f0, f1) * env(int(SR * d), 0.002, d * 0.5, 4)
def whoosh(d=0.5, lo=300, hi=3000, up=True):
    n = noise(d); e = adsr(len(n), d * (0.7 if up else 0.15), 0.05, 0.6, d * (0.25 if up else 0.7))
    cut = np.linspace(lo, hi, len(n)) if up else np.linspace(hi, lo, len(n))
    out = np.zeros_like(n); step = 1024
    for i in range(0, len(n), step):  # time-varying band
        c = cut[i]; seg = n[max(0, i - 2048): i + step]
        f = bp(seg, max(60, c * 0.6), min(SR / 2 - 100, c * 1.4))[-len(n[i:i + step]):]
        out[i:i + step] = f
    return out * e

# ---------- the bank ----------
BANK = {}
def sound(name, desc):
    def deco(fn): BANK[name] = (desc, fn); return fn
    return deco

@sound("shot_ak", "Ink AK: quick wet pop with a low thump; fires ~10/s")
def _():
    n = noise(0.12)
    return mix(bp(n, 900, 5000) * env(len(n), 0.001, 0.035, 6) * 0.8, thump(0.12, 160, 70) * 0.9,
               sweep(0.06, 1400, 500) * env(int(SR * 0.06), 0.001, 0.03) * 0.25)
@sound("shot_pistol", "Pistol: lighter, higher pop")
def _():
    n = noise(0.1)
    return mix(bp(n, 1500, 7000) * env(len(n), 0.001, 0.03, 6) * 0.7, thump(0.09, 220, 110) * 0.6)
@sound("shot_shotgun", "Shotgun / pellets: wide splashy blast")
def _():
    n = noise(0.35)
    return mix(lp(n, 3500) * env(len(n), 0.001, 0.12, 5), thump(0.3, 140, 40) * 1.2, splat(0.3) * 0.5)
@sound("shot_sniper", "Sniper: charged crack with a long ink tail")
def _():
    n = noise(0.8)
    return mix(hp(n, 2000) * env(len(n), 0.0005, 0.04, 6), thump(0.35, 200, 50),
               bp(noise(0.8), 400, 1600) * env(int(SR * 0.8), 0.01, 0.5, 3) * 0.35)
@sound("charge_sniper", "Sniper charge: rising hum while aiming")
def _(): return sweep(1.0, 180, 720, "exp", "tri") * adsr(SR, 0.05, 0.1, 0.8, 0.05) * 0.5
@sound("rpg_launch", "RPG launch: thump + rising rocket whoosh")
def _(): return mix(thump(0.3, 110, 45) * 1.2, whoosh(0.7, 400, 4000, True) * 0.7)
@sound("rpg_boom", "RPG / grenade explosion: deep boom with a big ink splash")
def _():
    n = noise(1.2)
    return mix(lp(n, 900) * env(len(n), 0.002, 0.45, 3) * 1.2, thump(0.6, 90, 30) * 1.4, at(splat(0.6, 0.8), 0.04) * 0.8)
@sound("grenade_throw", "Grenade throw: short swish")
def _(): return whoosh(0.28, 600, 3500, False) * 0.8
@sound("grenade_bounce", "Grenade bounce: rubbery bonk")
def _(): return mix(sweep(0.12, 520, 300) * env(int(SR * 0.12), 0.001, 0.05), bp(noise(0.05), 800, 3000) * env(int(SR * 0.05), 0.001, 0.01) * 0.4)
@sound("grenade_fuse", "Grenade fuse: fast ticking before it pops")
def _():
    out = np.zeros(int(SR * 0.9))
    for k, st in enumerate(np.cumsum([0.0, 0.22, 0.18, 0.14, 0.11, 0.09, 0.07, 0.06])):
        b = tone(0.035, 1800 + k * 80) * env(int(SR * 0.035), 0.001, 0.015); put(out, b * 0.6, st)
    return out
@sound("dry_fire", "Out of ink: dry click + empty glug (also the cue to recharge)")
def _(): return mix(bp(noise(0.03), 2000, 6000) * env(int(SR * 0.03), 0.0005, 0.008) * 0.8, at(sweep(0.18, 300, 160) * env(int(SR * 0.18), 0.01, 0.1) * 0.5, 0.03))
@sound("recharge_loop", "Ink recharging: soft bubbling while the tank fills")
def _(): return bubbles(1.6, 22, 450, 1200) * 0.45
@sound("tank_full", "Tank full: rising two-note bloop")
def _(): return mix(sweep(0.12, 500, 900) * env(int(SR * 0.12), 0.003, 0.08), at(sweep(0.14, 750, 1350) * env(int(SR * 0.14), 0.003, 0.1), 0.09))
@sound("ads_in", "Aim zoom in: soft mechanical swish")
def _(): return mix(whoosh(0.18, 1500, 5000, True) * 0.4, at(bp(noise(0.02), 3000, 8000) * env(int(SR * 0.02), 0.0005, 0.006) * 0.4, 0.15))
@sound("hitmarker", "Hit marker: crisp high tick on every hit you land")
def _(): return mix(tone(0.05, 2600) * env(int(SR * 0.05), 0.0005, 0.018) * 0.6, hp(noise(0.02), 4000) * env(int(SR * 0.02), 0.0005, 0.005) * 0.4)
@sound("headshot", "Headshot / critical: bright ding")
def _(): return mix(bell(0.6, 1760, 5.0) * 0.6, tone(0.04, 3000) * env(int(SR * 0.04), 0.0005, 0.01) * 0.3)
@sound("kill_confirm", "Splat confirmed: two-note pop + wet burst")
def _(): return mix(tone(0.09, 880, "tri") * env(int(SR * 0.09), 0.002, 0.06) * 0.6, at(tone(0.16, 1320, "tri") * env(int(SR * 0.16), 0.002, 0.1) * 0.6, 0.07), at(splat(0.3) * 0.5, 0.02))
@sound("multi_kill", "Double / triple splat: kill confirm + rising sparkle")
def _():
    sparkle = mix(*[at(bell(0.4, f, 6) * 0.3, i * 0.06) for i, f in enumerate([1320, 1760, 2349])])
    return mix(BANK["kill_confirm"][1](), at(sparkle, 0.15))
@sound("hurt", "Taking damage: muffled thud + wet hit (directional)")
def _(): return mix(thump(0.18, 150, 60) * 0.9, lp(noise(0.15), 900) * env(int(SR * 0.15), 0.001, 0.05) * 0.6)
@sound("low_hp_heartbeat", "Low health: heartbeat loop under 25 % HP")
def _():
    one = lambda: thump(0.16, 70, 40) * 1.2
    return mix(one(), at(one() * 0.7, 0.22), at(one(), 0.9), at(one() * 0.7, 1.12))
@sound("death_splat", "You got splatted: goo burst + pop")
def _(): return mix(sweep(0.08, 600, 1500) * env(int(SR * 0.08), 0.001, 0.05) * 0.5, at(splat(0.8, 0.7) * 1.1, 0.06), at(thump(0.4, 100, 35), 0.06))
@sound("squid_dive", "Squid dive into own ink: wet bloop down")
def _(): return mix(sweep(0.2, 900, 250) * env(int(SR * 0.2), 0.002, 0.12) * 0.7, splat(0.3) * 0.6)
@sound("squid_out", "Squid pops out: bloop up")
def _(): return mix(sweep(0.16, 260, 900) * env(int(SR * 0.16), 0.002, 0.1) * 0.7, splat(0.2, 1.3) * 0.35)
@sound("swim_loop", "Swimming in ink: low wet swishes (loop)")
def _():
    out = np.zeros(int(SR * 1.6))
    for i, st in enumerate(np.arange(0, 1.5, 0.27)):
        w = lp(noise(0.25), 700) * adsr(int(SR * 0.25), 0.08, 0.05, 0.6, 0.12); put(out, w * 0.7, st)
    return mix(out, bubbles(1.6, 8, 300, 700, seed=5) * 0.2)
@sound("enemy_ink_step", "Stepping in enemy ink: sticky squelch + low warning buzz")
def _(): return mix(lp(noise(0.25), 600) * env(int(SR * 0.25), 0.01, 0.12) * 0.7, at(tone(0.3, 110, "square") * adsr(int(SR * 0.3), 0.02, 0.05, 0.5, 0.1) * 0.25, 0.05))
@sound("footstep_ink", "Footstep on ink: small wet squish")
def _(): return lp(noise(0.08), 1200) * env(int(SR * 0.08), 0.002, 0.03) * 0.6
@sound("jump", "Jump: soft whoosh up")
def _(): return whoosh(0.22, 500, 2200, True) * 0.5
@sound("land", "Land: thud + small splat")
def _(): return mix(thump(0.15, 130, 60) * 0.8, splat(0.15) * 0.4)
@sound("jump_pad", "Jump pad: spring boing + rush of air")
def _():
    d = 0.6; t = t_(d); f = 220 + 160 * np.sin(2 * np.pi * 9 * t) * np.exp(-5 * t)
    boing = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(t), 0.002, 0.3)
    return mix(boing * 0.7, whoosh(0.8, 400, 3000, True) * 0.5)
@sound("superjump_launch", "Super Jump launch: charge-up then big rising whoosh")
def _(): return mix(sweep(0.6, 150, 600, "exp", "tri") * adsr(int(SR * 0.6), 0.05, 0.05, 0.7, 0.05) * 0.4, at(whoosh(1.0, 300, 5000, True) * 0.8, 0.5))
@sound("superjump_land", "Super Jump landing: whoosh down into a heavy splash")
def _(): return mix(whoosh(0.5, 4000, 300, False) * 0.6, at(thump(0.4, 110, 35) * 1.2, 0.45), at(splat(0.5) * 0.8, 0.45))
@sound("respawn", "Respawn arrival: bubbly rise + splash on the spawn pad")
def _(): return mix(bubbles(0.6, 30, 400, 1500) * 0.4, at(sweep(0.3, 300, 1200) * env(int(SR * 0.3), 0.01, 0.2) * 0.5, 0.35), at(splat(0.3) * 0.5, 0.6))
@sound("melee_swing", "Melee swing: fast swish")
def _(): return whoosh(0.2, 800, 5000, False) * 0.8
@sound("melee_hit", "Melee hit: bonk + splat")
def _(): return mix(thump(0.15, 260, 90), bp(noise(0.06), 600, 3000) * env(int(SR * 0.06), 0.001, 0.02) * 0.6, splat(0.2) * 0.4)
@sound("slide", "Slide: friction swish along the ground")
def _(): return bp(noise(0.5), 700, 2600) * adsr(int(SR * 0.5), 0.03, 0.05, 0.7, 0.25) * 0.6
@sound("ability_ready", "Ability ready: sparkle chime")
def _(): return mix(*[at(bell(0.5, f, 5) * 0.35, i * 0.05) for i, f in enumerate([1047, 1319, 1568])])
@sound("ability_denied", "Ability not ready / no ink: short low buzz")
def _(): return tone(0.15, 140, "square") * env(int(SR * 0.15), 0.003, 0.08) * 0.4
@sound("special_tidal", "Tidal Slam: wind-up, slam, wave rush")
def _(): return mix(sweep(0.5, 200, 800, "exp", "tri") * adsr(int(SR * 0.5), 0.02, 0.05, 0.7, 0.05) * 0.4, at(thump(0.6, 90, 28) * 1.4, 0.5), at(whoosh(1.0, 2000, 300, False) * 0.8, 0.52), at(splat(0.8, 0.8), 0.52))
@sound("special_tempest", "Ink Tempest: storm cloud rumble + ink rain patter")
def _():
    d = 2.0; rumble = lp(noise(d), 200) * adsr(int(SR * d), 0.3, 0.2, 0.8, 0.5) * 1.2
    patter = np.zeros(int(SR * d)); r = np.random.default_rng(11)
    for _ in range(120):
        st = r.uniform(0.3, d - 0.05); b = bp(noise(0.02), 1500, 6000) * env(int(SR * 0.02), 0.0005, 0.006); put(patter, b * r.uniform(0.1, 0.5), st)
    return mix(rumble, patter)
@sound("countdown_beep", "Countdown 3-2-1: short beep")
def _(): return tone(0.12, 880) * adsr(int(SR * 0.12), 0.003, 0.02, 0.8, 0.05) * 0.6
@sound("go_horn", "GO!: bright horn chord")
def _(): return mix(*[tone(0.7, f, "saw") * adsr(int(SR * 0.7), 0.01, 0.1, 0.6, 0.3) * 0.2 for f in (523, 659, 784, 1047)]) * 1.0
@sound("time_stinger", "60 s / 30 s left: rising two-chord stinger")
def _():
    c1 = mix(*[tone(0.35, f, "tri") * adsr(int(SR * 0.35), 0.01, 0.05, 0.7, 0.15) * 0.25 for f in (392, 494, 587)])
    c2 = mix(*[tone(0.6, f, "tri") * adsr(int(SR * 0.6), 0.01, 0.1, 0.7, 0.3) * 0.25 for f in (440, 554, 659, 880)])
    return mix(c1, at(c2, 0.3))
@sound("last10_tick", "Last 10 s: clock tick each second")
def _(): return mix(bp(noise(0.03), 2500, 7000) * env(int(SR * 0.03), 0.0005, 0.008) * 0.7, tone(0.06, 1200) * env(int(SR * 0.06), 0.001, 0.02) * 0.3)
@sound("win_jingle", "Victory jingle: major arpeggio up")
def _(): return mix(*[at(tone(0.5 if i < 3 else 1.0, f, "tri") * adsr(int(SR * (0.5 if i < 3 else 1.0)), 0.01, 0.1, 0.6, 0.3) * 0.35, i * 0.13) for i, f in enumerate((523, 659, 784, 1047))])
@sound("lose_jingle", "Defeat jingle: minor steps down")
def _(): return mix(*[at(tone(0.5 if i < 3 else 1.0, f, "tri") * adsr(int(SR * (0.5 if i < 3 else 1.0)), 0.01, 0.1, 0.6, 0.3) * 0.35, i * 0.18) for i, f in enumerate((523, 466, 415, 349))])
@sound("score_pop", "Team scores a point: bubbly pop")
def _(): return mix(sweep(0.1, 400, 1100) * env(int(SR * 0.1), 0.002, 0.06) * 0.6, bubbles(0.2, 40, 900, 1800) * 0.2)
@sound("lead_change", "Your team takes the lead: rising swell")
def _(): return mix(*[tone(0.8, f, "saw") * adsr(int(SR * 0.8), 0.3, 0.1, 0.6, 0.3) * 0.12 for f in (330, 415, 494)])
@sound("flag_taken", "Flag taken (CTF): alarm two-tone")
def _(): return mix(*[at(tone(0.18, f, "square") * adsr(int(SR * 0.18), 0.005, 0.02, 0.7, 0.05) * 0.3, i * 0.2) for i, f in enumerate((988, 740, 988, 740))])
@sound("flag_captured", "Flag captured: fanfare burst")
def _(): return mix(BANK["go_horn"][1](), at(BANK["win_jingle"][1]() * 0.6, 0.2))
@sound("coin", "Coin pickup: bright clink")
def _(): return mix(bell(0.35, 2093, 7) * 0.5, at(bell(0.35, 2637, 7) * 0.4, 0.05))
@sound("ui_hover", "UI hover: soft tick")
def _(): return tone(0.03, 1800) * env(int(SR * 0.03), 0.001, 0.01) * 0.35
@sound("ui_click", "UI click: round pop")
def _(): return sweep(0.06, 700, 1100) * env(int(SR * 0.06), 0.001, 0.03) * 0.6
@sound("ui_confirm", "UI confirm / equip: two-note up")
def _(): return mix(tone(0.08, 784, "tri") * env(int(SR * 0.08), 0.002, 0.05) * 0.5, at(tone(0.14, 1175, "tri") * env(int(SR * 0.14), 0.002, 0.08) * 0.5, 0.07))
@sound("ui_back", "UI back / close: two-note down")
def _(): return mix(tone(0.08, 1047, "tri") * env(int(SR * 0.08), 0.002, 0.05) * 0.45, at(tone(0.12, 698, "tri") * env(int(SR * 0.12), 0.002, 0.08) * 0.45, 0.07))
@sound("ui_error", "UI error / locked: dull buzz")
def _(): return tone(0.2, 120, "square") * adsr(int(SR * 0.2), 0.005, 0.05, 0.6, 0.08) * 0.35
@sound("ui_panel_open", "Panel open: ink whoosh + plop")
def _(): return mix(whoosh(0.25, 600, 2500, True) * 0.45, at(sweep(0.1, 300, 700) * env(int(SR * 0.1), 0.002, 0.06) * 0.5, 0.2))
@sound("ui_notify", "Notification / tutorial tip: gentle chime")
def _(): return mix(bell(0.6, 1319, 4) * 0.35, at(bell(0.6, 1976, 4) * 0.25, 0.08))
@sound("ui_type", "Report box typing: tiny clicks")
def _():
    out = np.zeros(int(SR * 0.6))
    for st in (0, 0.09, 0.2, 0.27, 0.38, 0.5):
        b = bp(noise(0.015), 2500, 8000) * env(int(SR * 0.015), 0.0003, 0.004); put(out, b * 0.4, st)
    return out
@sound("music_loop", "Match music placeholder: 120 bpm bass + hats + chord stabs (4 bars)")
def _():
    bpm = 120; beat = 60 / bpm; bars = 4; d = bars * 4 * beat; out = np.zeros(int(SR * d))
    roots = [110, 87.31, 130.81, 98]  # A F C G
    for b in range(bars):
        for k in range(8):
            st = (b * 4 + k * 0.5) * beat; f = roots[b] * (2 if k % 2 else 1)
            n = tone(0.22, f, "saw"); n = lp(n, 900) * env(len(n), 0.005, 0.15) * 0.35; put(out, n, st)
        for k in range(8):
            st = (b * 4 + k * 0.5 + 0.25) * beat; h = hp(noise(0.04), 7000) * env(int(SR * 0.04), 0.0005, 0.01) * 0.25; put(out, h, st)
        for k in (0, 2):
            st = (b * 4 + k) * beat; kk = thump(0.2, 120, 45) * 0.8; put(out, kk, st)
        for k in (1, 3):
            st = (b * 4 + k) * beat; sn = bp(noise(0.15), 1200, 6000) * env(int(SR * 0.15), 0.001, 0.05) * 0.4; put(out, sn, st)
        ch = mix(*[tone(0.25, roots[b] * m * 4, "tri") * env(int(SR * 0.25), 0.003, 0.15) * 0.12 for m in (1, 1.26, 1.5)])
        for k in (0.5, 2.5):
            st = (b * 4 + k) * beat; put(out, ch, st)
    return out

VOICE = {
    "vo_ready": "Ready? Ink it up!",
    "vo_321go": "Three. Two. One. Go!",
    "vo_60s": "One minute left!",
    "vo_30s": "Thirty seconds left!",
    "vo_double": "Double splat!",
    "vo_triple": "Triple splat!",
    "vo_lead": "Your team took the lead!",
    "vo_behind": "You're falling behind!",
    "vo_flag_taken": "Your flag was taken!",
    "vo_flag_captured": "Flag captured!",
    "vo_victory": "Victory!",
    "vo_defeat": "Defeat.",
    "vo_tip_squid": "Hold shift to swim in your ink and refill faster.",
    "vo_thanks": "Thanks for testing! Tell us what you think.",
}

# extra banks: tools/sfx_<anything>.py files add sounds with `from sfx import sound, ...` + @sound(...)
def _load_extras():
    import importlib.util, glob
    here = os.path.dirname(os.path.abspath(__file__))
    if here not in sys.path: sys.path.insert(0, here)
    sys.modules.setdefault("sfx", sys.modules[__name__])
    for f in sorted(glob.glob(os.path.join(here, "sfx_*.py"))):
        spec = importlib.util.spec_from_file_location(os.path.basename(f)[:-3], f); mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)

def render(name):
    if name in VOICE:
        with tempfile.TemporaryDirectory() as d:
            aiff = os.path.join(d, "v.aiff"); wav = os.path.join(d, "v.wav")
            subprocess.run(["say", "-v", "Samantha", "-r", "185", "-o", aiff, VOICE[name]], check=True)
            subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@48000", "-c", "1", aiff, wav], check=True)
            with wave.open(wav) as w: x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64) / 32768
            # light "arena" colour: a bit of slap-back
            x = mix(x, at(x * 0.18, 0.07))
            return norm(x, 0.8)
    desc, fn = BANK[name]
    return norm(np.asarray(fn(), dtype=np.float64), 0.85)

def write_wav(path, stereo):
    stereo = np.clip(stereo, -1, 1)
    data = (stereo * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())

def panned(x, pan):
    pan = max(-1, min(1, pan)); l = np.cos((pan + 1) * np.pi / 4); r = np.sin((pan + 1) * np.pi / 4)
    return np.stack([x * l, x * r], axis=1)

def main():
    _load_extras()
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "list":
        for k, (d, _) in BANK.items(): print(f"{k:20s} {d}")
        for k, v in VOICE.items(): print(f"{k:20s} announcer: \"{v}\"")
    elif cmd == "bank":
        out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "../sfx/bank")
        os.makedirs(out, exist_ok=True)
        for k in list(BANK) + list(VOICE):
            write_wav(os.path.join(out, k + ".wav"), panned(render(k), 0)); print("wrote", k)
    elif cmd == "mix":
        spec = json.load(open(sys.argv[2])); D = float(spec["duration"]); out = np.zeros((int(SR * D), 2)); cache = {}
        for c in spec["cues"]:
            n = c["name"]; cache.setdefault(n, render(n))
            x = panned(cache[n] * float(c.get("gain", 1.0)), float(c.get("pan", 0)))
            i = int(float(c["t"]) * SR); j = min(len(out), i + len(x))
            if i < len(out): out[i:j] += x[: j - i]
        peak = np.max(np.abs(out)) or 1
        if peak > 0.95: out *= 0.95 / peak
        write_wav(sys.argv[3], out); print("mixed", len(spec["cues"]), "cues ->", sys.argv[3])
    else:
        print(__doc__)

if __name__ == "__main__":
    main()
