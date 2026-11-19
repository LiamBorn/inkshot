#!/usr/bin/env python3
"""fps_polish: rebuild sources printed by tools/pull_log.lua from the newest Studio log.

usage: unpull.py RUN_ID OUTDIR
Reads `[FPP] C <name> <idx> <chunk>|` / `[FPP] E <name> <chunks> <bytes> <sum>|` between
`[FPP] BEGIN RUN_ID|` and `[FPP] DONE RUN_ID|`, unescapes \\xHH, checks bytes + (h*31+b) mod 2^32.
"""
import glob
import os
import re
import sys


def checksum(b: bytes) -> int:
    h = 0
    for x in b:
        h = (h * 31 + x) & 0xFFFFFFFF
    return h


def unesc(s: bytes) -> bytes:
    return re.sub(rb"\\x([0-9A-F]{2})", lambda m: bytes([int(m.group(1), 16)]), s)


def main() -> int:
    run, outdir = sys.argv[1], sys.argv[2]
    logs = sorted(glob.glob(os.path.expanduser("~/Library/Logs/Roblox/*Studio*_last.log")), key=os.path.getmtime)
    data = open(logs[-1], "rb").read()
    begin = data.rfind(b"[FPP] BEGIN " + run.encode() + b"|")
    if begin < 0:
        print("no BEGIN for", run)
        return 2
    end = data.find(b"[FPP] DONE " + run.encode() + b"|", begin)
    body = data[begin : end if end >= 0 else len(data)]
    chunks: dict[str, dict[int, bytes]] = {}
    ends: dict[str, tuple[int, int, int]] = {}
    missing = []
    for line in body.split(b"\n"):
        at = line.find(b"[FPP] ")
        if at < 0:
            continue
        rest = line[at + 6 :]
        bar = rest.rfind(b"|")
        if bar < 0:
            continue
        rest = rest[:bar]
        if rest.startswith(b"C "):
            _, name, idx, chunk = rest.split(b" ", 3)
            chunks.setdefault(name.decode(), {})[int(idx)] = chunk
        elif rest.startswith(b"E "):
            _, name, n, size, total = rest.split(b" ")
            ends[name.decode()] = (int(n), int(size), int(total))
        elif rest.startswith(b"MISSING "):
            missing.append(rest[8:].decode())
    ok = True
    os.makedirs(outdir, exist_ok=True)
    for name, (n, size, total) in ends.items():
        parts = chunks.get(name, {})
        if size == 0:
            src = b""
        elif len(parts) != n:
            print(f"BAD  {name}: {len(parts)} of {n} chunks")
            ok = False
            continue
        else:
            src = unesc(b"".join(parts[i] for i in range(1, n + 1)))
        if len(src) != size or checksum(src) != total:
            print(f"BAD  {name}: {len(src)} B sum {checksum(src)} (want {size} / {total})")
            ok = False
            continue
        open(os.path.join(outdir, name + ".lua"), "wb").write(src)
        print(f"OK   {name} {size} {total}")
    for name in missing:
        print("MISSING", name)
        ok = False
    if end < 0:
        print("no DONE line yet (still printing?)")
        ok = False
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
