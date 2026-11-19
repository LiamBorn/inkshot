#!/usr/bin/env python3
"""Rebuild script sources that Studio printed as hex chunks into its log.
usage: fromlog.py <log> <tag> <KEY=out_path> ...
Each line: "<tag> <KEY> <NNNN> <hex>", ended by "<tag> <KEY> END <n>". Prints the (h*31+byte) mod 2^32 checksum."""
import re, sys

def checksum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h

log, tag = sys.argv[1], sys.argv[2]
outs = dict(arg.split("=", 1) for arg in sys.argv[3:])
chunks = {k: {} for k in outs}
ends = {}
pat = re.compile(re.escape(tag) + r" ([A-Z0-9]+) (\d{4}|END) (\S+)")
with open(log, "rb") as f:
    for raw in f:
        line = raw.decode("utf-8", "replace")
        m = pat.search(line)
        if not m or m.group(1) not in outs:
            continue
        key, idx, payload = m.groups()
        if idx == "END":
            ends[key] = int(payload)
        else:
            chunks[key][int(idx)] = bytes.fromhex(payload.strip())
for key, path in outs.items():
    n = ends.get(key)
    got = chunks[key]
    if n is None or sorted(got) != list(range(1, n + 1)):
        print(f"{key}: incomplete ({len(got)} chunks, END={n})")
        continue
    data = b"".join(got[i] for i in range(1, n + 1))
    with open(path, "wb") as f:
        f.write(data)
    print(f"{key}: {len(data)} bytes, checksum {checksum(data)} -> {path}")
