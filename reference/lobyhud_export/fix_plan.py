"""LobyHUD plan fixes (run before prepare.py; idempotent). The design's texts are sample words sized to their own
glyphs, so a longer word typed into them would shrink (TextScaled). Each box gets the room it really has:
- SpawnBtn.Title "SPAWN": centred on the jelly (was left-aligned), 260 px wide;
- Players.Heading.Title "Players": left-aligned at its Figma left edge (37 px into the heading), 200 px wide;
- RowN.PlayerName: left-aligned at 37 px, 230 px wide (up to the score column);
- RowN.Score: centred under the trophy (x 312.5 in the row), 60 px wide;
- hotbar button titles: at least the button's width (156 px), centred;
- Badge.Count: centred on the red dot, 28 px wide (the dot's size)."""
import re
lines = open("plan_raw.lua").read().strip().split("\n")

def sub(line, key, value):
    return re.sub(r"([{,]" + key + r"=)(\"[^\"]*\"|[-\d.]+)", lambda m: m.group(1) + value, line, count=1)

def get(line, key):
    return float(re.search(r"[{,]" + key + r"=([-\d.]+)", line).group(1))

names = {}
for line in lines:
    m = re.search(r"\{i=(\d+),p=(\d+),k=\"\w\",n=\"(\w+)\"", line)
    names[int(m.group(1))] = (m.group(3), int(m.group(2)))

out = []
for line in lines:
    m = re.search(r'\{i=(\d+),p=(\d+),k="T",n="(\w+)"', line)
    if m:
        name, parent = m.group(3), names[int(m.group(2))][0]
        if parent == "SpawnBtn" and name == "Title":
            line = sub(sub(line, "cx", "167.5"), "w", "260").replace(',ax="L"', "")
        elif parent == "Heading" and name == "Title":
            line = sub(sub(line, "cx", "137"), "w", "200")
            if ',ax="L"' not in line:
                line = line.replace(',t="', ',ax="L",t="', 1)
        elif name == "PlayerName":
            line = sub(sub(line, "cx", "152"), "w", "230")
        elif name == "Score":
            line = sub(sub(line, "cx", "312.5"), "w", "60").replace(',ax="L"', "")
        elif parent.endswith("Btn") and name == "Title":
            line = sub(line, "w", str(max(156, get(line, "w"))))
        elif name == "Count":
            line = sub(sub(line, "cx", "18"), "w", "28").replace(',ax="L"', "")
    out.append(line)
open("plan_raw.lua", "w").write("\n".join(out) + "\n")
for l in out:
    if '"T"' in l:
        print(re.search(r'n="(\w+)",cx=([-\d.]+),cy=[-\d.]+,w=([-\d.]+)', l).groups(), 'ax=L' if 'ax="L"' in l else '')
