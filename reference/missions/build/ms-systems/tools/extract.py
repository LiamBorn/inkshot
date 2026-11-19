#!/usr/bin/env python3
"""Extract a JSON pull ([{p, n, h, src}]) from an execute_luau tool-result file into before/<path>.lua, checking sums."""
import json, sys, os, re

def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h

def load(path):
    raw = open(path, encoding="utf-8").read()
    # tool results may be wrapped: find the first '[' and last ']'
    a = raw.find('[')
    b = raw.rfind(']')
    return json.loads(raw[a:b+1])

def main():
    src, outdir = sys.argv[1], sys.argv[2]
    os.makedirs(outdir, exist_ok=True)
    for item in load(src):
        p = item["p"]
        if item.get("missing"):
            print(f"MISSING {p}")
            continue
        data = item["src"].encode("utf-8")
        ok = len(data) == item["n"] and checksum(data) == item["h"]
        fn = os.path.join(outdir, p + ".lua")
        with open(fn, "wb") as f:
            f.write(data)
        print(f"{'OK ' if ok else 'BAD'} {p}\t{item['n']}\t{item['h']}")

main()
