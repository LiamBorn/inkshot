"""Apply a .patch (the Select A Mode build's exact find / replace format) to a source file.
  @@ ALL <old> => <new>            replace every occurrence (must occur at least once)
  @@ FIND / <old> / @@ WITH / <new> / @@ END       exactly one occurrence
  @@ RANGE / <start> / @@ TO / <end> / @@ WITH / <new> / @@ END   from <start> (exactly one) to the first <end> after it
The same rules run in Studio (the Lua twin in build/binder/code/push_selectamode.lua) so both copies match byte for byte.
Usage: python3 apply_patch.py <source> <patch> <out>"""
import sys

def parse(text):
    ops, lines, i = [], text.split("\n"), 0
    while i < len(lines):
        line = lines[i]
        if line.startswith("@@ ALL "):
            old, new = line[len("@@ ALL "):].split(" => ")
            ops.append(("ALL", old, new)); i += 1; continue
        if line in ("@@ FIND", "@@ RANGE"):
            kind = line[3:]; i += 1; parts, cur = [], []
            while lines[i] != "@@ END":
                if lines[i] in ("@@ TO", "@@ WITH"):
                    parts.append("\n".join(cur)); cur = []
                else:
                    cur.append(lines[i])
                i += 1
            parts.append("\n".join(cur)); i += 1
            ops.append((kind, *parts)); continue
        if line.strip() == "":
            i += 1; continue
        raise SystemExit(f"bad line {i + 1}: {line!r}")
    return ops

def apply(src, ops):
    for n, op in enumerate(ops, 1):
        if op[0] == "ALL":
            c = src.count(op[1]); assert c >= 1, (n, op[1]); src = src.replace(op[1], op[2])
        elif op[0] == "FIND":
            c = src.count(op[1]); assert c == 1, (n, c, op[1][:80]); src = src.replace(op[1], op[2])
        else:
            start, end, new = op[1], op[2], op[3]
            c = src.count(start); assert c == 1, (n, c, start[:80])
            a = src.index(start); b = src.index(end, a); assert b >= 0, (n, end[:80])
            src = src[:a] + new + src[b + len(end):]
    return src

def checksum(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h

if __name__ == "__main__":
    src = open(sys.argv[1], encoding="utf-8", newline="").read()
    ops = parse(open(sys.argv[2], encoding="utf-8", newline="").read())
    out = apply(src, ops)
    open(sys.argv[3], "w", encoding="utf-8", newline="").write(out)
    for p in (sys.argv[1], sys.argv[2], sys.argv[3]):
        b = open(p, "rb").read(); print(p, len(b), checksum(b))
    print("ops", len(ops))
