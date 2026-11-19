import json, sys, os
ROOT = "/Users/liamsantos/Roblox Splatoon/reference/live_fix_mapready/after"
def apply(fname, edits):
    p = os.path.join(ROOT, fname)
    s = open(p, encoding="utf-8").read()
    for i, (old, new) in enumerate(edits):
        n = s.count(old)
        if n != 1:
            raise SystemExit(f"{fname} edit {i}: anchor found {n} times:\n{old[:200]}")
        s = s.replace(old, new)
    open(p, "w", encoding="utf-8").write(s)
    h = 0
    for b in s.encode("utf-8"):
        h = (h * 31 + b) % 4294967296
    print(fname, "ok", h)
if __name__ == "__main__":
    spec = json.load(open(sys.argv[1], encoding="utf-8"))
    apply(spec["file"], [(e["old"], e["new"]) for e in spec["edits"]])
