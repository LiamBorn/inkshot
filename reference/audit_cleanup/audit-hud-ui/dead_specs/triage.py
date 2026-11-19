# Offline triage of the DEAD_SPECS.md candidates for one section: for each (spec, name) print the spec lines that use
# the name and where else the name occurs (non-spec code = likely made at runtime).
import os, re, sys
ROOT = os.path.dirname(os.path.abspath(__file__))
DUMP = os.path.join(ROOT, "autosave10")
section = sys.argv[1] if len(sys.argv) > 1 else "audit-hud-ui"
md = open(os.path.join(ROOT, "..", "..", "DEAD_SPECS.md"), encoding="utf8").read()
part = md.split("## " + section)[1].split("\n## ")[0]
cands = []
for line in part.splitlines():
    m = re.match(r"- (\S+) :: (.*)$", line)
    if m:
        cands.append((m.group(1), [n.strip() for n in m.group(2).split(",")]))
files = {f[:-4]: open(os.path.join(DUMP, f), encoding="utf8", errors="replace").read() for f in os.listdir(DUMP)}
code = {p: s for p, s in files.items() if not p.startswith("ServerStorage.Tests.")}
specs = {p: s for p, s in files.items() if p.startswith("ServerStorage.Tests.")}
only = sys.argv[2:]
for spec, names in cands:
    if only and not any(o in spec for o in only):
        continue
    path = "ServerStorage.Tests." + spec
    src = specs.get(path)
    print("=" * 100)
    print(spec, "::", ", ".join(names), "" if src else "  [SPEC NOT IN AUTOSAVE]")
    if not src:
        continue
    lines = src.splitlines()
    for name in names:
        print("  --", name)
        for i, l in enumerate(lines, 1):
            if name in l:
                print("    %4d: %s" % (i, l.strip()[:150]))
        lit = re.compile(r"[\"']" + re.escape(name))
        hits = [p for p, s in code.items() if lit.search(s)]
        print("    code literal hits:", len(hits), "; ".join(h.replace("StarterPlayer.StarterPlayerScripts.Client.", "C.").replace("ReplicatedStorage.", "RS.").replace("ServerScriptService.", "SSS.") for h in hits[:4]))
