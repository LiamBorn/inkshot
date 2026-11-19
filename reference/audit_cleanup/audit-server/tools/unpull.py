#!/usr/bin/env python3
"""Rebuild script sources printed to the Studio log by tools/pull.lua.

usage: unpull.py <TAG> <outdir> [logfile]
Lines:  [TAG] B <id> <chunks> <bytes> <sum> <path>   (begin; id is a short number)
        [TAG] C <id> <idx> <escaped chunk>|          (bytes <32, >126, backslash and | as \\xHH)
A Studio log line is cut at 1022 characters, so chunks stay under 840 and carry the id, not the path.
Writes <outdir>/<key>.lua only when bytes and the (h*31+byte) mod 2^32 checksum match.
"""
import glob, os, re, sys

tag, outdir = sys.argv[1], sys.argv[2]
log = sys.argv[3] if len(sys.argv) > 3 else max(
    glob.glob(os.path.expanduser("~/Library/Logs/Roblox/*Studio*_last.log")), key=os.path.getmtime)
os.makedirs(outdir, exist_ok=True)
begin = re.compile(rb"\[" + tag.encode() + rb"\] B (\S+) (\d+) (\d+) (\d+) (\S+)")
chunk = re.compile(rb"\[" + tag.encode() + rb"\] C (\S+) (\d+) (.*)\|\s*$")
meta, parts = {}, {}
with open(log, "rb") as f:
    for line in f:
        m = begin.search(line)
        if m:
            key = m.group(1).decode()
            meta[key] = (int(m.group(2)), int(m.group(3)), int(m.group(4)), m.group(5).decode())
            parts[key] = {}
            continue
        m = chunk.search(line.rstrip(b"\r\n"))
        if m:
            key = m.group(1).decode()
            parts.setdefault(key, {})[int(m.group(2))] = m.group(3)

def unesc(b):
    return re.sub(rb"\\x([0-9A-F]{2})", lambda m: bytes([int(m.group(1), 16)]), b)

def checksum(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h

ok = bad = 0
for key, (n, size, want, path) in sorted(meta.items(), key=lambda kv: kv[1][3]):
    got = parts.get(key, {})
    missing = [i for i in range(1, n + 1) if i not in got]
    if missing:
        print(f"MISSING {path}: chunks {missing[:8]} of {n}")
        bad += 1
        continue
    src = b"".join(unesc(got[i]) for i in range(1, n + 1))
    if len(src) != size or checksum(src) != want:
        print(f"BAD {path}: {len(src)} bytes / {checksum(src)}, wanted {size} / {want}")
        bad += 1
        continue
    with open(os.path.join(outdir, path + ".lua"), "wb") as out:
        out.write(src)
    ok += 1
    print(f"ok {path} {size} {want}")
print(f"{ok} written, {bad} failed")
