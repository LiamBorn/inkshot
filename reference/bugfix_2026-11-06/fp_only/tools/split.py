# Split an execute_luau dump ("=====FILE:name=====" sections) into files and print (h*31+byte) mod 2^32 checksums.
import sys, re, os
src, outdir = sys.argv[1], sys.argv[2]
raw = open(src, 'rb').read().decode('utf-8')
parts = re.split(r'\n=====FILE:(.+?)=====\n', raw)
os.makedirs(outdir, exist_ok=True)
def ck(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h
for i in range(1, len(parts), 2):
    name = parts[i]
    body = parts[i + 1]
    if i + 2 >= len(parts):
        body = body.split('\n=====END=====\n')[0]
    data = body.encode('utf-8')
    open(os.path.join(outdir, name + '.lua'), 'wb').write(data)
    print(name, ck(data), len(data))
