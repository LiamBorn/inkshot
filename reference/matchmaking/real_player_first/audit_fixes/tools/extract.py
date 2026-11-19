# Extract sources from a persisted execute_luau JSON result into before/<name>.lua and print size + checksum.
import sys, json
path, outdir = sys.argv[1], sys.argv[2]
raw = open(path, encoding='utf-8').read().strip()
data = json.loads(raw)
for name, src in data.items():
    if name.startswith('__'):
        continue
    if src is False or src is None:
        print('MISSING', name); continue
    b = src.encode('utf-8')
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    open(f'{outdir}/{name}.lua', 'wb').write(b)
    print(len(b), h, name)
