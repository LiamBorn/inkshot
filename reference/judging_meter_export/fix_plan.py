"""Top (Figma Group 312) is sized by Figma's group box, which still counts the skipped Background: 1920 x 1080.
Shrink it to its children (Scores + Title) and move them into the new box. Run before prepare.py (idempotent)."""
import re
lines = open("plan_raw.lua").read().strip().split("\n")
def get(line, k):
    return float(re.search(r"[{,]" + k + r"=([-\d.]+)", line).group(1))
def put(line, k, v):
    return re.sub(r"([{,]" + k + r"=)[-\d.]+", lambda m: m.group(1) + str(round(v, 2)), line, count=1)
top = next(i for i, l in enumerate(lines) if 'n="Top"' in l)
if get(lines[top], "w") == 1920:
    tid = int(get(lines[top], "i"))
    kids = [i for i, l in enumerate(lines) if f",p={tid}," in l]
    x0 = min(get(lines[i], "cx") - get(lines[i], "w") / 2 for i in kids)
    x1 = max(get(lines[i], "cx") + get(lines[i], "w") / 2 for i in kids)
    y0 = min(get(lines[i], "cy") - get(lines[i], "h") / 2 for i in kids)
    y1 = max(get(lines[i], "cy") + get(lines[i], "h") / 2 for i in kids)
    for i in kids:
        lines[i] = put(put(lines[i], "cx", get(lines[i], "cx") - x0), "cy", get(lines[i], "cy") - y0)
    # Top sits in the 1920 x 1080 screen: its old box started at (0, 0)
    for k, v in (("cx", (x0 + x1) / 2), ("cy", (y0 + y1) / 2), ("w", x1 - x0), ("h", y1 - y0)):
        lines[top] = put(lines[top], k, v)
    print("Top ->", lines[top])
open("plan_raw.lua", "w").write("\n".join(lines) + "\n")
