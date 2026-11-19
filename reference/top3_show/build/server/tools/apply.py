"""Exact-string edits on a local copy (each old string must match exactly once); writes edits/<name>.json for multi_edit.

  python3 -I apply.py <file> <edits.py>    (edits.py defines EDITS = [(old, new), ...])
"""
import json, os, sys, runpy

path, spec = sys.argv[1], sys.argv[2]
edits = runpy.run_path(spec)["EDITS"]
text = open(path, encoding="utf-8").read()
for i, (old, new) in enumerate(edits):
    n = text.count(old)
    if n != 1:
        sys.exit("edit %d: old string matches %d times in %s" % (i + 1, n, path))
    text = text.replace(old, new, 1)
open(path, "w", encoding="utf-8", newline="").write(text)
out = os.path.join(os.path.dirname(os.path.abspath(spec)), os.path.splitext(os.path.basename(spec))[0] + ".json")
json.dump([{"old_string": o, "new_string": n} for o, n in edits], open(out, "w"), indent=1)
data = text.encode("utf-8")
h = 0
for b in data:
    h = (h * 31 + b) % 4294967296
print(len(data), h, path, "->", out)
