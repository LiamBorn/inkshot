"""Merge an upload_image result (JSON on stdin) into uploads.json (piece key -> rbxassetid)."""
import json, os, re, sys
path = "uploads.json"
have = json.load(open(path)) if os.path.exists(path) else {}
for url, asset in json.loads(sys.stdin.read()).items():
    have[re.search(r"(R\d+)\.png$", url).group(1)] = asset
json.dump(dict(sorted(have.items(), key=lambda kv: int(kv[0][1:]))), open(path, "w"), indent=1)
need = [f[:-4] for f in os.listdir("final")]
print(len(have), "uploaded; missing:", sorted(set(need) - set(have), key=lambda k: int(k[1:])))
