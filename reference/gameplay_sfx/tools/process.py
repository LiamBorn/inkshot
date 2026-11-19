"""
Checks and cleans every raw take, then picks the defaults.

  python3 tools/process.py            (plain python3: needs numpy)

For each sounds/raw/<Id>__t<k>.mp3:
  * decode to mono 44.1 kHz (afconvert), measure: length, peak, RMS peak (20 ms windows / 10 ms hop, like the
    Studio AudioAnalyzer measurement of AudioConfig), onset, clipping, spectral centroid, longest inner gap;
  * one-shots: trim the lead-in to 3 ms before the onset and the tail below -55 dB, 2 ms fade in / 25 ms fade out;
    loops: untouched apart from the level (the API made them seamless), with the seam jump measured;
  * peak-normalise to 0.95 and work out AudioConfig's sample Volume (one-shots to a 0.25 RMS peak, loops 0.1);
  * write sounds/final/<Id>__t<k>.wav (mono 16-bit) and .m4a (AAC, for the plan page and videos).
picks.json: per cue the default takes (the first `variants` takes that pass the checks) and the alternates; a
"swap" list in picks_override.json (cue -> take numbers) wins over the automatic choice.
"""

import json
import os
import subprocess
import wave

import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(HERE, "sounds", "raw")
FINAL = os.path.join(HERE, "sounds", "final")
TMP = os.path.join(HERE, "sounds", "tmp")
SR = 44100


def decode(path):
    os.makedirs(TMP, exist_ok=True)
    out = os.path.join(TMP, os.path.basename(path) + ".wav")
    subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@44100", "-c", "1", path, out], check=True)
    with wave.open(out) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64) / 32768.0
    os.remove(out)
    return x


def write_wav(path, x):
    y = np.clip(np.round(x * 32767.0), -32768, 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(y.tobytes())


def rms_curve(x, win=0.02, hop=0.01):
    n, h = int(SR * win), int(SR * hop)
    if len(x) < n:
        return np.array([np.sqrt(np.mean(x ** 2))]) if len(x) else np.array([0.0])
    idx = np.arange(0, len(x) - n + 1, h)
    sq = np.concatenate([[0.0], np.cumsum(x ** 2)])
    return np.sqrt((sq[idx + n] - sq[idx]) / n)


def metrics(x):
    peak = float(np.max(np.abs(x))) if len(x) else 0.0
    curve = rms_curve(x)
    rms_peak = float(curve.max())
    thr = max(peak * 0.1, 1e-4)
    above = np.nonzero(np.abs(x) > thr)[0]
    onset = float(above[0] / SR) if len(above) else 0.0
    spec = np.abs(np.fft.rfft(x * np.hanning(len(x)))) if len(x) > 32 else np.zeros(2)
    freqs = np.fft.rfftfreq(len(x), 1 / SR) if len(x) > 32 else np.zeros(2)
    centroid = float((spec * freqs).sum() / max(spec.sum(), 1e-9))
    quiet = curve < max(rms_peak * 10 ** (-40 / 20), 1e-5)
    gap, run = 0, 0
    first = np.argmax(~quiet) if (~quiet).any() else 0
    last = len(quiet) - np.argmax((~quiet)[::-1]) if (~quiet).any() else 0
    for q in quiet[first:last]:
        run = run + 1 if q else 0
        gap = max(gap, run)
    return {
        "length": round(len(x) / SR, 3), "peak": round(peak, 4), "rmsPeak": round(rms_peak, 4),
        "onset": round(onset, 3), "clipped": round(float(np.mean(np.abs(x) > 0.995)), 5),
        "centroid": round(centroid), "innerGap": round(gap * 0.01, 2),
    }


def clean_oneshot(x):
    peak = np.max(np.abs(x))
    above = np.nonzero(np.abs(x) > peak * 0.1)[0]
    start = max(0, above[0] - int(0.003 * SR)) if len(above) else 0
    env = rms_curve(x)
    loud = np.nonzero(env > peak * 10 ** (-55 / 20))[0]
    end = min(len(x), int((loud[-1] * 0.01 + 0.02) * SR) + int(0.04 * SR)) if len(loud) else len(x)
    y = x[start:end].copy()
    fi, fo = int(0.002 * SR), min(int(0.025 * SR), len(y) // 3)
    y[:fi] *= np.linspace(0, 1, fi)
    if fo > 0:
        y[-fo:] *= np.linspace(1, 0, fo) ** 2
    return y


def main():
    catalog = json.load(open(os.path.join(HERE, "catalog.json")))
    entries = {e["id"]: e for e in catalog["entries"]}
    os.makedirs(FINAL, exist_ok=True)
    analysis = {}
    files = sorted(f for f in os.listdir(RAW) if f.endswith(".mp3"))
    for name in files:
        cue, take = name[:-4].split("__t")
        entry = entries.get(cue)
        if entry is None:
            continue
        x = decode(os.path.join(RAW, name))
        before = metrics(x)
        if entry["loop"]:
            y = x.copy()
            seam = float(abs(y[-1] - y[0]))
        else:
            y = clean_oneshot(x) if before["peak"] > 0.003 else x
            seam = None
        p = np.max(np.abs(y)) if len(y) else 0
        if p > 0:
            y = y * (0.95 / p)
        after = metrics(y)
        target = 0.1 if entry["loop"] else 0.25
        volume = round(min(10.0, max(0.05, target / max(after["rmsPeak"], 1e-4))), 2)
        problems = []
        quiet_ok = cue in ("MapAmbience", "SpectateLoop")
        if before["peak"] < (0.01 if quiet_ok else 0.06):
            problems.append("near silent")
        if before["clipped"] > 0.003:
            problems.append("clipped")
        if not entry["loop"] and before["onset"] > 0.35:
            problems.append("late start")
        if not entry["loop"] and after["innerGap"] > 0.35 and entry["dur"] < 1.5:
            problems.append("gap")
        if entry["loop"] and seam is not None and seam > 0.25:
            problems.append("loop seam")
        base = os.path.join(FINAL, f"{cue}__t{take}")
        write_wav(base + ".wav", y)
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "128000", base + ".wav", base + ".m4a"],
                       check=True)
        analysis[f"{cue}__t{take}"] = {"cue": cue, "take": int(take), "raw": before, "final": after,
                                      "volume": volume, "seam": seam, "problems": problems}
    with open(os.path.join(HERE, "sounds", "analysis.json"), "w") as f:
        json.dump(analysis, f, indent=1)

    override_path = os.path.join(HERE, "picks_override.json")
    override = json.load(open(override_path)) if os.path.exists(override_path) else {}
    picks = {}
    for cue, entry in entries.items():
        takes = sorted((a for a in analysis.values() if a["cue"] == cue), key=lambda a: a["take"])
        good = [a["take"] for a in takes if not a["problems"]]
        bad = [a["take"] for a in takes if a["problems"]]
        order = good + bad
        chosen = override.get(cue) or order[: entry["variants"]]
        picks[cue] = {"use": chosen, "alt": [t for t in order if t not in chosen],
                      "flags": {str(a["take"]): a["problems"] for a in takes if a["problems"]}}
    with open(os.path.join(HERE, "picks.json"), "w") as f:
        json.dump(picks, f, indent=1)
    flagged = {c: p["flags"] for c, p in picks.items() if p["flags"]}
    missing = [c for c, p in picks.items() if not p["use"]]
    print(f"{len(analysis)} takes processed; flagged {len(flagged)} cues; missing {missing}")
    for c, fl in flagged.items():
        print("  ", c, fl)


if __name__ == "__main__":
    main()
