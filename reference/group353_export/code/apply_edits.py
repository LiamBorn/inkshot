"""Re-apply the Group 353 GameplayScreen edits to a GameplayScreen source file.

    python3 apply_edits.py <in.lua> <out.lua>

Every edit's old text must occur exactly as often as listed in edits.py (else nothing is written).
Prints the (h*31+byte) mod 2^32 checksum Studio uses to compare sources.
"""
import sys
from edits import EDITS

src = open(sys.argv[1], encoding="utf-8").read()
for i, (old, new, count) in enumerate(EDITS, 1):
    found = src.count(old)
    if found != count:
        raise SystemExit(f"edit {i}: expected {count} match(es), found {found}: {old[:70]!r}")
    src = src.replace(old, new)
open(sys.argv[2], "w", encoding="utf-8").write(src)
h = 0
for b in src.encode("utf-8"):
    h = (h * 31 + b) % 2**32
print(f"{len(EDITS)} edits applied: {len(src.encode())} bytes, checksum {h}")
