"""Exact-string multi_edit hunks from a local before / after pair: each changed block with enough unchanged lines around
it to be unique in the old source (nearby blocks merged into one hunk). Prints JSON [{old_string, new_string}] and checks
that applying them in order gives the after file byte for byte.   usage: python3 mkhunks.py before.lua after.lua"""
import difflib, json, sys
a = open(sys.argv[1], encoding='utf-8').read()
b = open(sys.argv[2], encoding='utf-8').read()
A = a.split('\n'); B = b.split('\n')
ops = [op for op in difflib.SequenceMatcher(None, A, B, autojunk=False).get_opcodes() if op[0] != 'equal']
spans = []
for tag, i1, i2, j1, j2 in ops:
    ctx = 1
    while True:
        lo, hi = max(0, i1 - ctx), min(len(A), i2 + ctx)
        old = '\n'.join(A[lo:hi])
        if old.strip() and a.count(old) == 1:
            break
        ctx += 1
    if spans and lo <= spans[-1][1]:
        spans[-1][1] = max(spans[-1][1], hi); spans[-1][2].append((i1, i2, j1, j2))
    else:
        spans.append([lo, hi, [(i1, i2, j1, j2)]])
hunks = []
for lo, hi, inner in spans:
    out, i = [], lo
    for i1, i2, j1, j2 in inner:
        out += A[i:i1] + B[j1:j2]; i = i2
    out += A[i:hi]
    old = '\n'.join(A[lo:hi])
    assert a.count(old) == 1
    hunks.append({'old_string': old, 'new_string': '\n'.join(out)})
s = a
for h in hunks:
    assert s.count(h['old_string']) == 1, h['old_string'][:80]
    s = s.replace(h['old_string'], h['new_string'])
assert s == b, 'apply mismatch'
print(json.dumps(hunks, indent=1))
print(len(hunks), 'hunks ok', sum(len(h['old_string']) + len(h['new_string']) for h in hunks), 'chars', file=sys.stderr)
