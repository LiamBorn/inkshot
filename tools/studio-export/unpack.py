"""Turns export.lua's posts into script files.

  python3 -I unpack.py <dumpDir> <outDir>

<outDir>/<Service>/<A>/<B>.<kind>.lua for every script (kind: server / client / module, Rojo-style
suffixes; a script with script children keeps its file next to a folder of the same name), plus
<outDir>/manifest.tsv (path, class, run context, enabled, bytes, file). <outDir> is emptied first.
"""
import glob, json, os, re, shutil, sys

dump, out = sys.argv[1], sys.argv[2]
def ordered(pattern):
    return sorted(glob.glob(os.path.join(dump, pattern)), key=lambda p: int(re.findall(r"(\d+)", os.path.basename(p))[-1]))

if glob.glob(os.path.join(dump, "tree_*.json")):
    rows = json.loads(b"".join(open(p, "rb").read() for p in ordered("tree_*.json")))
else:
    rows = json.load(open(os.path.join(dump, "tree.json"), "rb"))
data = b"".join(open(p, "rb").read() for p in (ordered("stream_*.bin") or ordered("sources_*.bin")))
sources, i = {}, 0
while i < len(data):
    nl = data.index(b"\n", i)
    sid, n = (int(x) for x in data[i:nl].split())
    sources[sid] = data[nl + 1 : nl + 1 + n]
    i = nl + 1 + n + 1

def clean(name):
    name = re.sub(r'[\\/:*?"<>|\x00-\x1f]', "_", name).strip() or "_"
    return "_" + name if name.startswith(".") else name

def kind(r):
    if r["cls"] == "ModuleScript":
        return "module"
    if r["cls"] == "LocalScript" or r.get("rc") == "Client":
        return "client"
    return "server"

if os.path.isdir(out):
    shutil.rmtree(out)
used, manifest, bad = set(), [], 0
for r in sorted(rows, key=lambda r: [s.lower() for s in r["segs"]]):
    src = sources[r["i"]]
    if len(src) != r["n"]:
        bad += 1
        print("LENGTH MISMATCH", ".".join(r["segs"]), len(src), r["n"])
    rel = "/".join(clean(s) for s in r["segs"])
    f, k = "%s.%s.lua" % (rel, kind(r)), 2
    while f.lower() in used:
        f = "%s~%d.%s.lua" % (rel, k, kind(r))
        k += 1
    used.add(f.lower())
    full = os.path.join(out, f)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    open(full, "wb").write(src)
    manifest.append("\t".join([".".join(r["segs"]), r["cls"], r.get("rc", ""), str(r.get("on", "")), str(len(src)), f]))
with open(os.path.join(out, "manifest.tsv"), "w") as fh:
    fh.write("path\tclass\trun_context\tenabled\tbytes\tfile\n" + "\n".join(manifest) + "\n")
print("scripts", len(rows), "bytes", sum(len(v) for v in sources.values()), "length mismatches", bad)
