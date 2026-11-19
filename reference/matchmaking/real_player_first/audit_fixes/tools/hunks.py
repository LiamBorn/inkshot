# Build multi_edit hunks (old_string/new_string) that turn before/<name>.lua into after/<name>.lua when applied in
# order, each on the result of the previous (as multi_edit does). Every old_string is grown with context lines until it
# is unique in the text it is applied to; the result is checked to equal the after file exactly.
import sys, json, difflib
name = sys.argv[1]
before = open(f'before/{name}.lua', encoding='utf-8').read()
after = open(f'after/{name}.lua', encoding='utf-8').read()
a = before.split('\n'); b = after.split('\n')
ops = [op for op in difflib.SequenceMatcher(a=a, b=b, autojunk=False).get_opcodes() if op[0] != 'equal']
# ranges in original line space: [lo, hi) replaced by b[jlo:jhi]
regions = [[i1, i2, j1, j2] for _, i1, i2, j1, j2 in ops]
def build(edits_done_state, r):
    lo, hi, j1, j2 = r
    return '\n'.join(a[lo:hi]), '\n'.join(b[j1:j2])
edits = []
state = before
k = 0
while k < len(regions):
    lo, hi, j1, j2 = regions[k]
    while True:
        old = '\n'.join(a[lo:hi]); new = '\n'.join(b[j1 - (regions[k][0] - lo):j2 + (hi - regions[k][1])])
        if old and new and state.count(old) == 1:
            break
        nlo = max(0, lo - 1); nhi = min(len(a), hi + 1)
        # never grow into the previous region (already applied) or the next one (merge instead)
        if k > 0 and nlo < regions[k - 1][1]:
            nlo = lo
        if k + 1 < len(regions) and nhi > regions[k + 1][0]:
            # merge with the next region
            r2 = regions.pop(k + 1)
            regions[k] = [regions[k][0], r2[1], regions[k][2], r2[3]]
            hi = max(hi, r2[1]); j2 = r2[3]
            continue
        if nlo == lo and nhi == hi:
            raise SystemExit(f'{name}: cannot make hunk unique at line {lo}')
        lo, hi = nlo, nhi
    assert state.count(old) == 1
    state = state.replace(old, new, 1)
    edits.append({'old_string': old, 'new_string': new})
    k += 1
assert state == after, 'reconstruction mismatch'
json.dump(edits, open(f'tools/edits_{name}.json', 'w', encoding='utf-8'), ensure_ascii=False)
print(name, len(edits), 'hunks, ok')
