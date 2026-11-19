#!/usr/bin/env python3
"""Print every line (in game / devtools / spec scripts) that spells a word. usage: where.py <dump> <word> [--all] [--code]"""
import json, os, re, sys
dump, word = sys.argv[1], sys.argv[2]
show_all = "--all" in sys.argv
rows = json.load(open(os.path.join(dump, "tree.json")))
pat = re.compile(r"(?<!\w)" + re.escape(word) + r"(?!\w)")
for r in sorted((r for r in rows if r.get("file")), key=lambda r: r["path"]):
    if not show_all and (r["path"].startswith("ServerStorage.Tests") or r["path"].startswith("ServerStorage.AuditRollback")):
        continue
    src = open(os.path.join(dump, "src", r["file"]), "rb").read().decode("utf8", "replace")
    for i, line in enumerate(src.splitlines(), 1):
        if pat.search(line):
            if "--code" in sys.argv and line.strip().startswith("--"):
                continue
            print("%s:%d: %s" % (r["path"].replace("StarterPlayer.StarterPlayerScripts.Client.", "C."), i, line.strip()[:170]))
