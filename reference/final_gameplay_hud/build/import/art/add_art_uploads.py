"""Merge an upload_image result (JSON on stdin) into uploads.json (art name -> rbxassetid); print what is missing."""
import json, os, re, sys
here = os.path.dirname(os.path.abspath(__file__))
path = os.path.join(here, "uploads.json")
have = json.load(open(path)) if os.path.exists(path) else {}
for url, asset in json.loads(sys.stdin.read()).items():
    m = re.search(r"/final/([A-Za-z0-9_]+)\.png$", url)
    if m and ":8895/" in url:
        have[m.group(1)] = asset
json.dump(dict(sorted(have.items())), open(path, "w"), indent=1)
need = sorted(f[:-4] for f in os.listdir(os.path.join(here, "final")) if f.endswith(".png"))
print(len(have), "art uploaded; missing:", [k for k in need if k not in have])
