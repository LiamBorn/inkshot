#!/usr/bin/env python3
"""Third-person polish: replay a live squid sample (captures/live3/sample_X.txt) through the swim-hold logic.

A sample is one line per frame: the animator's state (S = SquidSwimming, D = SquidDry, E = SquidEnemyInk), whether the
swim mound was drawn (M) and the ghost (G), and the server record's state; plus the frame times in ms. The replay runs
PuppetAnimator.visualSquid's hold (round 3: ExitHold 0.06, EnemyHold 0.1, EnterHold 0.09) and the round 2 hold
(ExitHold only) over the same states and frame times, checks the round 3 replay against the mound as it was drawn,
and counts the mound switches of each.

    python3 tools/replay_squid_sample.py captures/live3/sample_D.txt
"""
import sys


def load(path):
    text = open(path).read()
    seq = text.split("\nSEQ ", 1)[1].split("\nDT ", 1)[0].split()
    dts = [int(x) / 1000 for x in text.split("\nDT ", 1)[1].split()]
    frames = []
    for tok in seq:
        code = tok[0] if tok[0] in "SDE" and tok[1] in "M-" else "K"
        mound = (tok[1] == "M") if code != "K" else False
        frames.append((code, mound))
    return frames, dts


def replay(frames, dts, exit_hold, enemy_hold, enter_hold):
    longest = max(exit_hold, enemy_hold)
    hold, swim_for, vis = 0.0, 0.0, None
    out = []
    for (code, _), dt in zip(frames, dts):
        drawn = False
        if code == "S":
            swim_for += dt
            if enter_hold > 0 and swim_for < enter_hold and hold <= 0 and vis in ("D", "E"):
                drawn = False
            else:
                hold, vis, drawn = longest, "S", True
        else:
            swim_for = 0.0
            if hold > 0:
                hold -= dt
                allowed = enemy_hold if code == "E" else exit_hold if code == "D" else 0.0
                if hold > 0 and longest - hold < allowed:
                    drawn = True
                else:
                    hold = 0.0
            if hold <= 0:
                vis = None if code == "K" else code
        out.append(drawn)
    return out


def flips(flags):
    return sum(1 for a, b in zip(flags, flags[1:]) if a != b)


def runs(values):
    out, start = [], 0
    for i in range(1, len(values) + 1):
        if i == len(values) or values[i] != values[start]:
            out.append((values[start], start, i - start))
            start = i
    return out


def main():
    path = sys.argv[1]
    frames, dts = load(path)
    n = len(frames)
    actual = [m for _, m in frames]
    print(f"{path}: {n} frames, {sum(dts):.2f} s, {n / sum(dts):.0f} fps; frame time median {sorted(dts)[n // 2] * 1000:.0f} ms, longest {max(dts) * 1000:.0f} ms")
    # which frame time did the animator see? (the sampler ran on Heartbeat, the animator on the render step)
    best = None
    for shift in (0, 1, -1):
        for clamp in (None, 0.1, 0.05):
            d = [dts[min(max(i - shift, 0), n - 1)] for i in range(n)]
            if clamp:
                d = [min(x, clamp) for x in d]
            model = replay(frames, d, 0.06, 0.10, 0.09)
            wrong = sum(1 for a, b in zip(model, actual) if a != b)
            if best is None or wrong < best[0]:
                best = (wrong, shift, clamp, d)
            print(f"  round 3 replay, frame time of frame i-{shift}, clamp {clamp}: {wrong} of {n} frames differ from the mound as drawn")
    wrong, shift, clamp, d = best
    after = replay(frames, d, 0.06, 0.10, 0.09)
    before = replay(frames, d, 0.06, 0.0, 0.0)
    none = [code == "S" for code, _ in frames]
    print(f"best fit: frame time of frame i-{shift}, clamp {clamp}: {wrong} frames differ")
    print(f"mound switches: as drawn {flips(actual)} | round 3 replay {flips(after)} | round 2 replay (ExitHold only) {flips(before)} | no hold at all {flips(none)}")
    states = [code for code, _ in frames]
    state_runs = runs(states)
    t = 0.0
    short = []
    for code, start, length in state_runs:
        dur = sum(d[start:start + length])
        if code in "SDE" and dur <= 0.1 and start > 0 and start + length < n:
            short.append((code, start, length, dur))
    print(f"state runs: {len(state_runs)} ({len(short)} squid runs of 0.1 s or less, not at the ends)")
    for code, start, length, dur in short:
        a = "".join("M" if x else "-" for x in actual[max(start - 2, 0):start + length + 2])
        b = "".join("M" if x else "-" for x in before[max(start - 2, 0):start + length + 2])
        ctx = "".join(states[max(start - 2, 0):start + length + 2])
        print(f"  frame {start:3d}: {code} x{length} ({dur * 1000:.0f} ms) in {ctx:>10} | drawn {a:>10} | round 2 {b:>10}")
    # how long the mound stayed in one state between two switches
    for label, flags in (("as drawn", actual), ("round 2 replay", before)):
        rr = runs(flags)[1:-1]
        durs = sorted(sum(d[s:s + l]) for _, s, l in rr)
        blips = sum(1 for x in durs if x <= 0.1)
        print(f"{label}: {len(rr)} stretches between switches; {blips} of 0.1 s or less; shortest {durs[0] * 1000:.0f} ms, median {durs[len(durs) // 2] * 1000:.0f} ms" if durs else f"{label}: no switches")
    gaps = [(code, sum(d[s:s + l])) for code, s, l in state_runs if code in "DE" and s > 0 and s + l < n]
    if gaps:
        dd = sorted(x for _, x in gaps)
        print(f"not-swimming stretches (bare ground or enemy ink): {len(gaps)}; shortest {dd[0] * 1000:.0f} ms, median {dd[len(dd) // 2] * 1000:.0f} ms, longest {dd[-1] * 1000:.0f} ms; {sum(1 for x in dd if x <= 0.06)} of 60 ms or less, {sum(1 for x in dd if x <= 0.1)} of 100 ms or less, {sum(1 for x in dd if x <= 0.2)} of 200 ms or less")
    swims = sorted(sum(d[s:s + l]) for code, s, l in state_runs if code == "S" and s > 0 and s + l < n)
    if swims:
        print(f"swimming stretches: {len(swims)}; shortest {swims[0] * 1000:.0f} ms, median {swims[len(swims) // 2] * 1000:.0f} ms; {sum(1 for x in swims if x <= 0.09)} of 90 ms or less")


if __name__ == "__main__":
    main()
