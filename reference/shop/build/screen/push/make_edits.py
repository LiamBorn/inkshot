"""Turn (studio text -> local text) into exact-string multi_edit edits, and prove them by simulation.

Usage: python3 -I make_edits.py <studio_file> <local_file> <out_json> [group_gap]
Each edit's old_string must occur exactly once in the text at the moment it is applied (edits run in order),
and applying them all must give the local file byte for byte. Checksum = (h*31+byte) mod 2^32.
"""
import difflib
import json
import sys


def csum(data: bytes) -> int:
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


def main() -> None:
    studio_path, local_path, out_path = sys.argv[1], sys.argv[2], sys.argv[3]
    gap = int(sys.argv[4]) if len(sys.argv) > 4 else 3
    old = open(studio_path, "r", encoding="utf-8", newline="").read()
    new = open(local_path, "r", encoding="utf-8", newline="").read()
    a = old.splitlines(keepends=True)
    b = new.splitlines(keepends=True)
    ops = [op for op in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes() if op[0] != "equal"]
    # group nearby hunks
    groups = []
    for op in ops:
        if groups and op[1] - groups[-1][-1][2] <= gap:
            groups[-1].append(op)
        else:
            groups.append([op])
    edits = []
    text = old
    for g in groups:
        i1, i2 = g[0][1], g[-1][2]
        j1, j2 = g[0][3], g[-1][4]
        before, after = 0, 0
        while True:
            lo, hi = max(0, i1 - before), min(len(a), i2 + after)
            jlo, jhi = j1 - (i1 - lo), j2 + (hi - i2)
            old_s = "".join(a[lo:hi])
            new_s = "".join(b[jlo:jhi])
            if old_s and text.count(old_s) == 1:
                break
            if before <= after and lo > 0:
                before += 1
            elif hi < len(a):
                after += 1
            elif lo > 0:
                before += 1
            else:
                raise SystemExit("cannot make a unique anchor")
        assert old_s != new_s
        text = text.replace(old_s, new_s, 1)
        edits.append({"old_string": old_s, "new_string": new_s})
    data = text.encode("utf-8")
    want = new.encode("utf-8")
    print("edits", len(edits), "result", len(data), csum(data), "local", len(want), csum(want), "equal", data == want)
    for i, e in enumerate(edits):
        print(f"  edit {i}: old {len(e['old_string'])} chars, new {len(e['new_string'])} chars,"
              f" old first line {e['old_string'].splitlines()[0][:70]!r}")
    if data != want:
        raise SystemExit("simulation does not reproduce the local file")
    json.dump(edits, open(out_path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("wrote", out_path)


if __name__ == "__main__":
    main()
