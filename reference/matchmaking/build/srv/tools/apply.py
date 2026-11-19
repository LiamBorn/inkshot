"""Exact-string edits defined in a Python file: python3 apply.py <edits.py>
The edits file defines SRC (input path), OUT (output path) and EDITS = [(old, new), ...] or (old, new, count)."""
import os, runpy, sys
spec = runpy.run_path(sys.argv[1])
base = os.path.dirname(os.path.abspath(sys.argv[1]))
src_path = os.path.join(base, spec["SRC"])
out_path = os.path.join(base, spec["OUT"])
src = open(src_path, encoding="utf-8").read()
for i, edit in enumerate(spec["EDITS"]):
    old, new = edit[0], edit[1]
    want = edit[2] if len(edit) > 2 else 1
    n = src.count(old)
    if n != want:
        sys.exit("edit %d: found %d times, expected %d: %r" % (i, n, want, old[:160]))
    src = src.replace(old, new)
os.makedirs(os.path.dirname(out_path), exist_ok=True)
open(out_path, "w", encoding="utf-8").write(src)
data = src.encode()
h = 0
for b in data:
    h = (h * 31 + b) % 4294967296
print(len(data), h, os.path.relpath(out_path, base))
