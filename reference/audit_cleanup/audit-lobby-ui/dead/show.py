import re, sys
cands = {}
for line in open("/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup/DEAD_SPECS.md"):
    m = re.match(r"- (\S+)\.spec :: (.*)$", line.strip())
    if m:
        cands[m.group(1)] = [n.strip() for n in m.group(2).split(",")]
want = sys.argv[1:]
for spec in want:
    f = f"pulled/ServerStorage.Tests.{spec}.spec.lua"
    lines = open(f, encoding="utf-8").read().split("\n")
    print(f"=== {spec} ({len(lines)} lines)")
    for name in cands[spec]:
        hits = [i for i, l in enumerate(lines) if name in l]
        print(f"  -- {name}: {len(hits)} hits")
        for i in hits[:8]:
            print(f"    {i+1}: {lines[i].strip()[:220]}")
