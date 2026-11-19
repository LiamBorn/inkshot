"""QuestCompleted plan fixes (run before prepare.py; idempotent). The design's texts are sample words sized to
their own glyphs, so a longer line typed into them would shrink (TextScaled). Each box is widened to the room
it really has inside the banner, keeping the look at 1080p:
- Title "Quest Completed" and Subtitle "You got 500 Coins": 390 px wide, centred where they were (the room
  between the check, right edge 96 px, and the reward, left edge 534 px);
- Amount "500 Coins": centred on its own centre under the coin, 90 px wide (was left-aligned, 73 px)."""
import re
lines = open("plan_raw.lua").read().strip().split("\n")

def sub(line, key, value):
    return re.sub(r"([{,]" + key + r"=)(\"[^\"]*\"|[-\d.]+)", lambda m: m.group(1) + value, line, count=1)

out = []
for line in lines:
    m = re.search(r'\{i=\d+,p=(\d+),k="T",n="(\w+)"', line)
    if m:
        name = m.group(2)
        if name in ("Title", "Subtitle"):
            line = sub(line, "w", "390")
        elif name == "Amount":
            line = sub(line, "w", "90")
            line = line.replace(',ax="L"', "")
    out.append(line)
open("plan_raw.lua", "w").write("\n".join(out) + "\n")
for l in out:
    if '"T"' in l:
        print(re.search(r'n="(\w+)",cx=([-\d.]+),cy=[-\d.]+,w=([-\d.]+)', l).groups(), 'ax=L' if 'ax="L"' in l else '')
