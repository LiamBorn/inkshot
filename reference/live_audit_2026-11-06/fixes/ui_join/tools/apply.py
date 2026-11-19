# apply.py before.lua edits.json after.lua -> applies multi_edit-style exact edits (each old_string must match once,
# in order, on the running result) and prints the (h*31+byte) mod 2^32 checksum of the result.
import json, sys
src, edits_path, dst = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(src, "rb").read().decode("utf-8")
edits = json.load(open(edits_path, "r", encoding="utf-8"))
for i, e in enumerate(edits):
    old, new = e["old_string"], e["new_string"]
    n = text.count(old)
    if n != 1:
        sys.exit("edit %d: old_string found %d times" % (i, n))
    text = text.replace(old, new, 1)
b = text.encode("utf-8")
open(dst, "wb").write(b)
h = 0
for x in b:
    h = (h * 31 + x) % 4294967296
print(h, len(b), dst)
