# Reads a tree dump (raw/*.tree.txt) and prints each GuiObject's rect at 1920x1080 (design px),
# from Position/Size/AnchorPoint only (ignores UIAspectRatioConstraint, UIScale and runtime code).
import re, sys
W, H = 1920.0, 1080.0
path = sys.argv[1]; maxdepth = int(sys.argv[2]) if len(sys.argv) > 2 else 99
rx = re.compile(r"^( *)(\S+) \[(\w+)\](.*)$")
num = r"(-?[\d.e+-]+)"
pr = re.compile(r"Pos=\{%s,%s,%s,%s\} Size=\{%s,%s,%s,%s\} AP=\(%s,%s\)" % ((num,) * 10))
stack = []  # (depth, rect)
for line in open(path, encoding="utf-8"):
    m = rx.match(line.rstrip("\n"))
    if not m: continue
    depth = len(m.group(1)) // 2; name, cls, rest = m.group(2), m.group(3), m.group(4)
    while stack and stack[-1][0] >= depth: stack.pop()
    parent = stack[-1][1] if stack else (0.0, 0.0, W, H)
    p = pr.search(rest)
    if p:
        v = [float(x) for x in p.groups()]
        px, py, pw, ph = parent
        w = v[4] * pw + v[5]; h = v[6] * ph + v[7]
        x = px + v[0] * pw + v[1] - v[8] * w; y = py + v[2] * ph + v[3] - v[9] * h
        rect = (x, y, w, h)
        vis = "Vis=false" not in rest
        if depth <= maxdepth:
            print("%s%s [%s]%s  x %.0f..%.0f  y %.0f..%.0f  (%.0f x %.0f)" % ("  " * depth, name, cls, "" if vis else " (hidden)", x, x + w, y, y + h, w, h))
        stack.append((depth, rect))
    else:
        stack.append((depth, parent))
