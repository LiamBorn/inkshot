"""Leaderboard&Quests plan fixes (run before prepare.py; idempotent):
- the Timer's line separator (U+2028) becomes a newline (Roblox draws U+2028 as a box);
- the table's number columns (Score / Kills / Deaths / Assists, header and rows) are centred on their Figma text
  boxes (left-aligned auto-width texts there), so values of any width stay centred under their headers; the Player
  column stays left-aligned."""
import re
lines = open("plan_raw.lua").read().strip().split("\n")
out = []
for line in lines:
    line = line.replace("\\u{2028}", "\\n")
    if re.search(r'n="(Score|Kills|Deaths|Assists)"', line) and 'k="T"' in line and 'ax="L"' in line:
        cx = float(re.search(r",cx=([-\d.]+)", line).group(1))
        w = float(re.search(r",w=([-\d.]+)", line).group(1))
        node_w = (w - 4) / 1.06
        line = re.sub(r",cx=[-\d.]+", f",cx={round(cx - w / 2 + node_w / 2, 1)}", line, count=1).replace(',ax="L"', "")
    out.append(line)
# the rows' cells get a fixed column width (sized for live values, not the sample text): the numbers centred, Player
# left-aligned with its left edge kept; the columns don't touch (Player 9..239, Score 201..341, Kills 392..492,
# Deaths 532..632, Assists 707..807 in the row's Bar)
WIDTH = {"Player": 230, "Score": 140, "Kills": 100, "Deaths": 100, "Assists": 100}
rows = set()
for line in out:
    m = re.match(r'\{i=(\d+),p=\d+,k="F",n="Row\d"', line)
    if m:
        rows.add(int(m.group(1)) + 1)  # the row's Bar
final = []
for line in out:
    m = re.search(r',p=(\d+),k="T",n="(Player|Score|Kills|Deaths|Assists)"', line)
    if m and int(m.group(1)) in rows:
        name = m.group(2)
        cx = float(re.search(r",cx=([-\d.]+)", line).group(1))
        w = float(re.search(r",w=([-\d.]+)", line).group(1))
        want = WIDTH[name]
        if w < want:
            if name == "Player":
                cx = cx - w / 2 + want / 2
            line = re.sub(r",cx=[-\d.]+", f",cx={round(cx, 1)}", line, count=1)
            line = re.sub(r",w=[-\d.]+", f",w={want}", line, count=1)
    final.append(line)
out = final
open("plan_raw.lua", "w").write("\n".join(out) + "\n")
print("centred:", sum(1 for l in out if re.search(r'n="(Score|Kills|Deaths|Assists)"', l) and 'k="T"' in l and 'ax=' not in l), "| timer:", [l for l in out if 'n="Timer"' in l][0][-60:])
