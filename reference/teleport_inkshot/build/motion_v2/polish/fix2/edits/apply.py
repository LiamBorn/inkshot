"""Apply exact-string edit pairs (multi_edit semantics: in order, each old_string unique at its turn) to a before copy,
write the work copy and the edits JSON.  python3 apply.py <edits_module> <before> <work> <json>"""
import importlib.util, json, sys

spec = importlib.util.spec_from_file_location('edits', sys.argv[1])
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
text = open(sys.argv[2], encoding='utf-8').read()
out = []
for i, (old, new) in enumerate(mod.EDITS):
    n = text.count(old)
    if n != 1:
        raise SystemExit(f'edit {i}: old_string found {n} times: {old[:80]!r}')
    text = text.replace(old, new, 1)
    out.append({'old_string': old, 'new_string': new})
open(sys.argv[3], 'w', encoding='utf-8').write(text)
json.dump(out, open(sys.argv[4], 'w', encoding='utf-8'), ensure_ascii=False)
b = text.encode('utf-8')
h = 0
for c in b:
    h = (h * 31 + c) % 4294967296
print(f'{len(out)} edits -> {sys.argv[3]} {len(b)} / {h}')
