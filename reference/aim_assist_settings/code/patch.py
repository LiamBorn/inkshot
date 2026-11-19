# Applies exact (old -> new) replacements to a "before" copy and writes code/new/<name>.
# usage: python3 patch.py <name> <patchfile.py>   (the patch file defines EDITS = [(old, new), ...])
import sys, os, runpy
ROOT = os.path.dirname(os.path.abspath(__file__))
name, patch = sys.argv[1], sys.argv[2]
src = open(os.path.join(ROOT, "before", name), encoding="utf-8", newline="").read()
for old, new in runpy.run_path(patch)["EDITS"]:
    n = src.count(old)
    if n != 1:
        sys.exit("edit anchor found %d times: %r" % (n, old[:80]))
    src = src.replace(old, new)
open(os.path.join(ROOT, "new", name), "w", encoding="utf-8", newline="").write(src)
h = 0
for b in src.encode("utf-8"):
    h = (h * 31 + b) % 4294967296
print(name, len(src.encode("utf-8")), h)
