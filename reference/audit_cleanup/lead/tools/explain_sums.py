#!/usr/bin/env python3
"""For every non-LIVE row of compare_sums.py's output, look for the LIVE checksum in the records (CHANGES.md, rows,
TSVs, after/ copies' checksums) of every chat, and say where it is recorded. A row whose live checksum appears in some
record is explained (a later, recorded change); one that appears nowhere is UNEXPLAINED.

usage: python3 explain_sums.py lead/compare_final2.txt
"""
import glob, os, re, sys

roots = [
    "/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup",
    "/Users/liamsantos/Roblox Splatoon/reference/own_textures",
    "/Users/liamsantos/Roblox Splatoon/reference/gamemode_selector/build",
]
texts = {}
for r in roots:
    for f in glob.glob(os.path.join(r, "**", "*"), recursive=True):
        if os.path.isfile(f) and f.endswith((".md", ".tsv", ".txt", ".json")) and os.path.getsize(f) < 4_000_000:
            try:
                texts[f] = open(f, errors="ignore").read()
            except OSError:
                pass

def cs(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h

# checksums of every .lua copy under the roots (after/, round folders, pulls)
copy_sums = {}
for r in roots:
    for f in glob.glob(os.path.join(r, "**", "*.lua"), recursive=True):
        try:
            copy_sums.setdefault(cs(open(f, "rb").read()), []).append(f)
        except OSError:
            pass

unexplained = 0
for line in open(sys.argv[1]):
    m = re.match(r"^(OTHER|MISSING|NOT PUSHED)\s+(\S+)\s+(\S+) live=(\S+)", line)
    if not m:
        continue
    kind, sess, name, live = m.groups()
    if live == "None":
        print(f"{kind:10s} {sess:14s} {name}  (not in the place: moved or removed; check the move records)")
        continue
    where = [os.path.relpath(f, roots[0]) for f, t in texts.items() if live in t][:3]
    copies = [os.path.relpath(f, roots[0]) for f in copy_sums.get(int(live), [])][:2]
    if where or copies:
        print(f"explained  {sess:14s} {name.split('.')[-1]:30s} live={live}  records: {where[:2]} copies: {copies[:1]}")
    else:
        unexplained += 1
        print(f"UNEXPLAINED {sess:14s} {name} live={live}")
print(f"\nunexplained rows: {unexplained}")
