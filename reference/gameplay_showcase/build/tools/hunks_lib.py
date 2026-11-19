"""Applies (old, new) hunks, each an exact single-occurrence replacement, and writes code/<name>; prints bytes + (h*31+byte) mod 2^32."""
import json, pathlib
HERE = pathlib.Path(__file__).resolve().parent.parent
def apply(name, hunks, src_dir="pull"):
    src = (HERE / src_dir / name).read_text()
    for old, new in hunks:
        n = src.count(old)
        assert n == 1, f"{name}: {n} matches for {old[:90]!r}"
        src = src.replace(old, new)
    out = HERE / "code" / name
    out.write_text(src)
    b = out.read_bytes()
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    (HERE / "code" / (name + ".hunks.json")).write_text(json.dumps([{"old_string": o, "new_string": n} for o, n in hunks], ensure_ascii=False))
    print(name, len(b), h)
