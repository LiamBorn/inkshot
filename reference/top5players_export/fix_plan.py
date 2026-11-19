"""Centre each card's PlayerName and Rank (Figma: left-aligned auto-width texts that sit centred on the card), so a
longer or shorter name stays centred. The box keeps the planner's width (node width x 1.06 + 4), centred on the
node: cx = left + nodeW / 2. Run before prepare.py; rewrites plan_raw.lua in place (idempotent)."""
import re
lines = open("plan_raw.lua").read().strip().split("\n")
out = []
for line in lines:
    if re.search(r'n="(PlayerName|Rank)"', line) and 'ax="L"' in line:
        cx = float(re.search(r",cx=([-\d.]+)", line).group(1))
        w = float(re.search(r",w=([-\d.]+)", line).group(1))
        node_w = (w - 4) / 1.06
        new_cx = round(cx - w / 2 + node_w / 2, 1)
        line = re.sub(r",cx=[-\d.]+", f",cx={new_cx}", line, count=1).replace(',ax="L"', "")
    out.append(line)
open("plan_raw.lua", "w").write("\n".join(out) + "\n")
print("centred:", sum(1 for l in out if re.search(r'n="(PlayerName|Rank)"', l)))
