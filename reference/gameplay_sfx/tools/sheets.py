"""
Packs the chosen takes into one audio "sheet" per catalogue category, for upload to Roblox, plus the regions
AudioConfig needs (SampleSpec Start / Length; AudioController plays a region with PlaybackRegion / LoopRegion).

  python3 tools/sheets.py                         (plain python3: numpy)
  -> sheets/<n>_<category>.wav (mono 44.1 kHz 16-bit) and sheets/sheets.json:
     { "<Cue>": [ { "sheet": "01_guns", "take": 2, "start": 0.25, "length": 0.48, "volume": 1.3 }, ... ] }

Why sheets: Roblox limits how many audio files an account can upload a month, and 205 separate uploads would take
several months; ten sheets take ten uploads. Each region starts after GAP seconds of silence so a slightly early
PlaybackRegion never catches the previous sound.
"""

import json
import os
import subprocess
import wave

import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 44100
GAP = 0.25


def load(cue, take):
    with wave.open(os.path.join(HERE, "sounds", "final", f"{cue}__t{take}.wav")) as w:
        return np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16)


def main():
    catalog = json.load(open(os.path.join(HERE, "catalog.json")))
    picks = json.load(open(os.path.join(HERE, "picks.json")))
    analysis = json.load(open(os.path.join(HERE, "sounds", "analysis.json")))
    out_dir = os.path.join(HERE, "sheets")
    os.makedirs(out_dir, exist_ok=True)
    regions = {}
    summary = []
    for n, cat in enumerate(catalog["categories"], 1):
        name = f"{n:02d}_{cat['key']}"
        parts, pos = [], 0
        for e in catalog["entries"]:
            if e["cat"] != cat["key"]:
                continue
            for take in picks[e["id"]]["use"]:
                x = load(e["id"], take)
                parts.append(np.zeros(int(GAP * SR), dtype=np.int16))
                pos += int(GAP * SR)
                regions.setdefault(e["id"], []).append({
                    "sheet": name, "take": take, "start": round(pos / SR, 4), "length": round(len(x) / SR, 4),
                    "volume": analysis[f"{e['id']}__t{take}"]["volume"], "loop": e["loop"]})
                parts.append(x)
                pos += len(x)
        parts.append(np.zeros(int(GAP * SR), dtype=np.int16))
        audio = np.concatenate(parts)
        path = os.path.join(out_dir, name + ".wav")
        with wave.open(path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(audio.tobytes())
        summary.append((name, len(audio) / SR, os.path.getsize(path)))
    with open(os.path.join(out_dir, "sheets.json"), "w") as f:
        json.dump(regions, f, indent=1)
    for name, secs, size in summary:
        print(f"{name}: {secs:.1f} s, {size / 1e6:.1f} MB")
    print(len(regions), "cues in", len(summary), "sheets")


if __name__ == "__main__":
    main()
