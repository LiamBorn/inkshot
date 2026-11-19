"""Rebuild sources printed by gen_logpull.py from the newest Studio log; write <outdir>/<name>, print bytes + checksum.
usage: python3 unpull.py <runid> <outdir> [expected: name=bytes:sum ...]"""
import glob, os, re, sys
run, outdir = sys.argv[1], sys.argv[2]
want = dict(a.split('=', 1) for a in sys.argv[3:])
log = max(glob.glob(os.path.expanduser('~/Library/Logs/Roblox/*Studio*_last.log')), key=os.path.getmtime)
pat = re.compile(r'\[SV2P:' + re.escape(run) + r'\] (\S+) (\d+)/(\d+) (.*)\|\s*$')
parts = {}
with open(log, 'rb') as f:
    for raw in f:
        line = raw.decode('latin-1')
        m = pat.search(line)
        if m:
            name, k, n, chunk = m.group(1), int(m.group(2)), int(m.group(3)), m.group(4)
            parts.setdefault(name, {})[k] = (n, chunk)
def unesc(s):
    out = bytearray(); i = 0
    while i < len(s):
        if s[i] == '\\' and s[i+1:i+2] == 'x':
            out.append(int(s[i+2:i+4], 16)); i += 4
        else:
            out.append(ord(s[i])); i += 1
    return bytes(out)
def cs(b):
    h = 0
    for c in b: h = (h * 31 + c) % 2**32
    return h
os.makedirs(outdir, exist_ok=True)
for name, ch in sorted(parts.items()):
    n = next(iter(ch.values()))[0]
    missing = [k for k in range(1, n + 1) if k not in ch]
    if missing:
        print(name, 'MISSING CHUNKS', missing[:10]); continue
    data = b''.join(unesc(ch[k][1]) for k in range(1, n + 1))
    open(os.path.join(outdir, name), 'wb').write(data)
    got = '%d:%d' % (len(data), cs(data))
    flag = '' if name not in want else (' OK' if want[name] == got else ' MISMATCH want ' + want[name])
    print(name, got + flag)
