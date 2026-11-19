"""Apply a hunks module to a local source and report: python3 apply.py <hunks.py[:NAME]> <source.lua> [<out.lua>]

Every old string must occur exactly once (in the text as it stands when that hunk applies). Prints the
(h*31+byte) mod 2^32 checksums of the input and the output, and writes the output when a path is given.
Also writes <out>.json: the hunks as multi_edit edits ([{old_string, new_string}]).
"""
import importlib.util
import json
import sys


def checksum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


def load(path):
    name = "HUNKS"
    if ":" in path:
        path, name = path.split(":", 1)
    spec = importlib.util.spec_from_file_location("hunks", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return getattr(module, name)


def main():
    hunks = load(sys.argv[1])
    source = open(sys.argv[2], encoding="utf-8").read()
    print("in ", checksum(source.encode("utf-8")), len(source.splitlines()), "lines")
    text = source
    ok = True
    for index, (old, new) in enumerate(hunks, 1):
        count = text.count(old)
        if count != 1:
            ok = False
            print(f"hunk {index}: old string found {count} times: {old[:80]!r}")
            continue
        text = text.replace(old, new)
    print("out", checksum(text.encode("utf-8")), len(text.splitlines()), "lines", "OK" if ok else "FAILED")
    if len(sys.argv) > 3 and ok:
        open(sys.argv[3], "w", encoding="utf-8").write(text)
        json.dump([{"old_string": o, "new_string": n} for o, n in hunks], open(sys.argv[3] + ".json", "w"), indent=1)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
