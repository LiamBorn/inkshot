"""Turn before -> after into multi_edit edits: [{old_string, new_string}], applied in order, each old_string unique
at its turn. Context: whole lines; grows until unique. Usage: python3 hunks.py before after out.json"""
import difflib, json, sys

def make(before: str, after: str, context: int = 1):
    a = before.splitlines(keepends=True)
    b = after.splitlines(keepends=True)
    sm = difflib.SequenceMatcher(a=a, b=b, autojunk=False)
    groups = []
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == "equal":
            continue
        groups.append([i1, i2, j1, j2])
    # merge groups closer than 2*context+2 lines
    merged = []
    for g in groups:
        if merged and g[0] - merged[-1][1] <= 2 * context + 4:
            merged[-1][1] = g[1]
            merged[-1][3] = g[3]
        else:
            merged.append(g)
    edits = []
    current = before
    for i1, i2, j1, j2 in merged:
        c = context
        while True:
            lo, hi = max(0, i1 - c), min(len(a), i2 + c)
            old = "".join(a[lo:hi])
            # the new text: same context lines around the changed b-lines
            new = "".join(a[lo:i1]) + "".join(b[j1:j2]) + "".join(a[i2:hi])
            if old and current.count(old) == 1:
                break
            c += 1
            if c > 60:
                raise SystemExit("no unique context for hunk at line %d" % (i1 + 1))
        edits.append({"old_string": old, "new_string": new})
        current = current.replace(old, new, 1)
    assert current == after, "sequential application does not reproduce after"
    return edits

if __name__ == "__main__":
    before = open(sys.argv[1], encoding="utf-8").read()
    after = open(sys.argv[2], encoding="utf-8").read()
    edits = make(before, after)
    json.dump(edits, open(sys.argv[3], "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(len(edits), "edits;", sum(len(e["old_string"]) for e in edits), "old chars;", sum(len(e["new_string"]) for e in edits), "new chars")
