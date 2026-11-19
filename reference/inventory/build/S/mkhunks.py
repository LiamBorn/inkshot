# mkhunks.py OLD NEW -> JSON list of {old_string, new_string} edits (applied in order) that turn OLD into NEW.
# Each hunk is a changed line block plus context lines, grown until old_string is unique in OLD (and in the
# partially edited text), so it can go straight into multi_edit.
import sys, json, difflib
old = open(sys.argv[1], encoding='utf-8').read()
new = open(sys.argv[2], encoding='utf-8').read()
a = old.splitlines(keepends=True)
b = new.splitlines(keepends=True)
sm = difflib.SequenceMatcher(None, a, b, autojunk=False)
ops = [op for op in sm.get_opcodes() if op[0] != 'equal']
hunks = []
# merge ops closer than 2 lines
merged = []
for op in ops:
    if merged and op[1] - merged[-1][2] <= 2:
        m = merged[-1]
        merged[-1] = ('replace', m[1], op[2], m[3], op[4])
    else:
        merged.append(op)
for tag, i1, i2, j1, j2 in merged:
    ctx = 1
    while True:
        s1, e1 = max(0, i1 - ctx), min(len(a), i2 + ctx)
        o = ''.join(a[s1:e1])
        if o and old.count(o) == 1:
            break
        ctx += 1
        if ctx > 40:
            raise SystemExit('cannot make unique hunk at line %d' % i1)
    # matching new block: same leading/trailing context
    lead = i1 - s1
    trail = e1 - i2
    n = ''.join(b[j1 - lead:j2 + trail])
    hunks.append({'old_string': o, 'new_string': n})
# verify: apply sequentially
cur = old
for h in hunks:
    assert cur.count(h['old_string']) == 1, 'not unique during apply'
    cur = cur.replace(h['old_string'], h['new_string'])
assert cur == new, 'hunks do not reproduce NEW'
json.dump(hunks, sys.stdout, ensure_ascii=False, indent=1)
