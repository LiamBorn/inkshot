"""Applies the xpfeed piece's exact-string edits to the before/ copies, writes after/, the multi_edit payloads
(edits/<name>.json) and prints bytes + the (h*31+byte) mod 2^32 checksum of every file."""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import edits_coins  # noqa: E402
import edits_final  # noqa: E402
import edits_specs  # noqa: E402


def checksum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


def apply(name: str, edits):
    src = open(os.path.join(HERE, "before", name), "rb").read().decode("utf-8")
    out = src
    for i, (old, new) in enumerate(edits):
        n = out.count(old)
        if n != 1:
            raise SystemExit(f"{name}: edit {i + 1} matches {n} times")
        out = out.replace(old, new, 1)
    data = out.encode("utf-8")
    open(os.path.join(HERE, "after", name), "wb").write(data)
    os.makedirs(os.path.join(HERE, "edits"), exist_ok=True)
    with open(os.path.join(HERE, "edits", name.replace(".lua", ".json")), "w") as f:
        json.dump([{"old_string": o, "new_string": nw} for o, nw in edits], f, indent=1)
    before = src.encode("utf-8")
    print(f"{name}: before {len(before)} {checksum(before)} -> after {len(data)} {checksum(data)}")


apply("Final.lua", edits_final.EDITS)
apply("Coins.lua", edits_coins.EDITS)
apply("FinalCoins.spec.lua", edits_specs.FINALCOINS)
apply("FinalHud.spec.lua", edits_specs.FINALHUD)
for extra in ["XPFeed.lua", "FinalXPFeed.spec.lua"]:
    path = os.path.join(HERE, "after", extra)
    if os.path.exists(path):
        data = open(path, "rb").read()
        print(f"{extra}: new {len(data)} {checksum(data)}")
