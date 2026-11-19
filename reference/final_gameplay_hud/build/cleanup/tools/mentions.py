"""For each name: which scripts of a dump mention it in CODE (comments stripped) vs only in comments.
  python3 -I mentions.py <dumpDir> <name> [<name> ...]"""
import json, os, re, sys
sys.argv, args = sys.argv[:2], sys.argv[2:]
src_dir = os.path.join(sys.argv[1], "src")
LONG = re.compile(r"\[(=*)\[")
def strip(src):
    out, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if src.startswith("--", i):
            m = LONG.match(src, i + 2)
            if m:
                j = src.find("]" + m.group(1) + "]", m.end()); j = n if j < 0 else j + len(m.group(1)) + 2
            else:
                j = src.find("\n", i); j = n if j < 0 else j
            out.append("\n" * src.count("\n", i, j)); i = j; continue
        if c in "\"'":
            j = i + 1
            while j < n and src[j] != c and src[j] != "\n":
                j += 2 if src[j] == "\\" else 1
            out.append(src[i:j + 1]); i = j + 1; continue
        if c == "[":
            m = LONG.match(src, i)
            if m:
                j = src.find("]" + m.group(1) + "]", m.end()); j = n if j < 0 else j + len(m.group(1)) + 2
                out.append(src[i:j]); i = j; continue
        out.append(c); i += 1
    return "".join(out)
files = []
for root, _, fs in os.walk(src_dir):
    for f in fs:
        p = os.path.join(root, f)
        files.append((os.path.relpath(p, src_dir), open(p, encoding="utf-8", errors="replace").read()))
stripped = {p: strip(s) for p, s in files}
for name in args:
    code = sorted(p for p, s in files if name in stripped[p])
    com = sorted(p for p, s in files if name in s and name not in stripped[p])
    print("== %s\n   code: %s\n   comments only: %s" % (name, ", ".join(code) or "-", ", ".join(com) or "-"))
