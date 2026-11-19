"""Exact multi_edit hunks (old -> new) from before/<name>.lua to after/<name>.lua: each changed block with enough context
lines that the old string is unique in the text it applies to (applied in order). Writes hunks/<name>.json and checks
that replaying them on the before text gives the after text exactly."""
import difflib, json, sys
def ck(b):
    h = 0
    for x in b: h = (h * 31 + x) & 0xFFFFFFFF
    return h
name = sys.argv[1]
before = open(f"before/{name}.lua", encoding="utf-8").read()
after = open(f"after/{name}.lua", encoding="utf-8").read()
a = before.splitlines(keepends=True)
b = after.splitlines(keepends=True)
sm = difflib.SequenceMatcher(None, a, b, autojunk=False)
ops = [op for op in sm.get_opcodes() if op[0] != "equal"]
hunks = []
text = before
for tag, i1, i2, j1, j2 in ops:
    ctx = 1
    while True:
        lo = max(0, i1 - ctx); hi = min(len(a), i2 + ctx)
        old = "".join(a[lo:hi]); new = "".join(a[lo:i1] + b[j1:j2] + a[i2:hi])
        if old and text.count(old) == 1:
            break
        ctx += 1
    hunks.append({"old_string": old, "new_string": new})
    text = text.replace(old, new, 1)
assert text == after, "replay mismatch"
json.dump(hunks, open(f"code/hunks/{name}.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(name, "hunks", len(hunks), "before", len(before.encode()), ck(before.encode()), "after", len(after.encode()), ck(after.encode()))
