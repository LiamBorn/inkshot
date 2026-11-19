"""
Generates every catalogue sound with the ElevenLabs Sound Effects API (eleven_text_to_sound_v2).

  python3 -I tools/generate.py <key-file> [--only Id,Id] [--takes N] [--force]

The API key is read from <key-file> at run time and never written anywhere. Each cue gets max(2, variants + 1)
takes: sounds/raw/<Id>__t<k>.mp3 (k = 1..). Existing files are kept unless --force. The request log (prompt,
duration, status, bytes; no key) goes to sounds/raw/log.jsonl.
"""

import json
import os
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(HERE, "sounds", "raw")
URL = "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128"


def takes_for(entry, forced):
    return forced if forced else max(2, entry["variants"] + 1)


def request(key, entry, path):
    body = {
        "text": entry["prompt"],
        "duration_seconds": max(0.5, min(30.0, float(entry["dur"]))),
        "prompt_influence": entry["influence"],
        "model_id": "eleven_text_to_sound_v2",
    }
    if entry["loop"]:
        body["loop"] = True
    data = json.dumps(body).encode()
    for attempt in range(6):
        req = urllib.request.Request(URL, data=data, method="POST", headers={
            "xi-api-key": key, "Content-Type": "application/json", "Accept": "audio/mpeg"})
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                audio = resp.read()
            with open(path + ".part", "wb") as f:
                f.write(audio)
            os.replace(path + ".part", path)
            return {"status": 200, "bytes": len(audio)}
        except urllib.error.HTTPError as err:
            detail = err.read()[:300].decode(errors="ignore")
            if err.code in (429, 500, 502, 503, 504):
                time.sleep(2 + attempt * 3)
                continue
            return {"status": err.code, "error": detail}
        except Exception as err:  # network hiccup
            time.sleep(2 + attempt * 3)
            last = str(err)
    return {"status": -1, "error": "gave up: " + locals().get("last", "retries")}


def main():
    args = sys.argv[1:]
    key = open(args[0]).read().strip()
    only = None
    takes = None
    force = "--force" in args
    if "--only" in args:
        only = set(args[args.index("--only") + 1].split(","))
    if "--takes" in args:
        takes = int(args[args.index("--takes") + 1])
    catalog = json.load(open(os.path.join(HERE, "catalog.json")))
    os.makedirs(RAW, exist_ok=True)
    jobs = []
    for entry in catalog["entries"]:
        if only and entry["id"] not in only:
            continue
        for k in range(1, takes_for(entry, takes) + 1):
            path = os.path.join(RAW, f"{entry['id']}__t{k}.mp3")
            if os.path.exists(path) and not force:
                continue
            jobs.append((entry, path))
    print(f"{len(jobs)} requests", flush=True)
    log = open(os.path.join(RAW, "log.jsonl"), "a")
    done = [0]

    def run(job):
        entry, path = job
        result = request(key, entry, path)
        result.update({"id": entry["id"], "file": os.path.basename(path), "dur": entry["dur"],
                       "loop": entry["loop"], "prompt": entry["prompt"], "at": time.time()})
        log.write(json.dumps(result) + "\n")
        log.flush()
        done[0] += 1
        if result["status"] != 200 or done[0] % 20 == 0:
            print(done[0], result["file"], result["status"], result.get("error", ""), flush=True)

    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(run, jobs))
    print("finished", flush=True)


if __name__ == "__main__":
    main()
