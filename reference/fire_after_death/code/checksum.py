import sys, json, os
def cs(path):
    h = 0
    for b in open(path, "rb").read():
        h = (h * 31 + b) % 4294967296
    return h
if __name__ == "__main__":
    out = {}
    for name in sorted(os.listdir("new")):
        if not name.endswith(".lua"): continue
        key = name[:-4]
        base = os.path.join("base", name)
        out[key] = {"before": cs(base) if os.path.exists(base) else None, "after": cs(os.path.join("new", name))}
    json.dump(out, open("new/checksums.json", "w"), indent=1)
    for k, v in out.items():
        print(f"{k:28s} {v['before']} -> {v['after']}{'' if v['before'] != v['after'] else '  (unchanged)'}")
