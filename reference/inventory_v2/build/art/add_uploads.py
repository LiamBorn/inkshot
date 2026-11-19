"""Merge an upload_image result (JSON on stdin) into uploads.json (picture name -> rbxassetid); list what's missing."""
import json, os, re, sys
have = json.load(open("uploads.json")) if os.path.exists("uploads.json") else {}
for url, asset in json.loads(sys.stdin.read()).items():
    have[re.search(r"([A-Za-z0-9]+)\.png$", url).group(1)] = asset
json.dump(dict(sorted(have.items())), open("uploads.json", "w"), indent=1)
need = sorted(f[:-4] for f in os.listdir("final") if f.endswith(".png"))
print(len(have), "uploaded; missing:", [n for n in need if n not in have])
