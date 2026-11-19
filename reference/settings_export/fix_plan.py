"""Settings plan fixes (run before prepare.py; idempotent). The design's texts are sample words sized to their
own glyphs, so typing a longer word into them would shrink it (TextScaled). Each box is widened to the room it
really has, keeping the look at 1080p:
- tab / RESET titles: trailing spaces dropped ("Accessibility ", "RESET "), box 180 px wide, centred on the face;
- row Title ("Name"): left-aligned at its Figma left edge (18 px into the Face), 280 px wide (up to the slider);
- row Description: 292 px wide from the same left edge (stops before the slider at 313 px);
- row Value ("1.00x"): 86 px wide, centred where it was."""
import re
lines = open("plan_raw.lua").read().strip().split("\n")
tab_faces = {"3", "12", "22", "31", "40", "108"}
row_faces = {"58", "71", "84", "97"}
values_parents = {"61", "74", "87", "100"}

def sub(line, key, value):
    return re.sub(r"([{,]" + key + r"=)(\"[^\"]*\"|[-\d.]+)", lambda m: m.group(1) + value, line, count=1)

out = []
for line in lines:
    m = re.search(r'\{i=\d+,p=(\d+),k="T",n="(\w+)"', line)
    if m:
        parent, name = m.groups()
        if parent in tab_faces and name == "Title":
            line = re.sub(r't="([^"]*?) +"', r't="\1"', line)
            line = sub(line, "w", "180")
        elif parent in row_faces and name == "Title":
            line = sub(line, "cx", "158")
            line = sub(line, "w", "280")
            if ',ax="L"' not in line:
                line = line.replace(',ts=', ',ax="L",ts=', 1)
        elif parent in row_faces and name == "Description":
            line = sub(line, "cx", "164")
            line = sub(line, "w", "292")
        elif parent in values_parents and name == "Value":
            line = sub(line, "w", "86")
    out.append(line)
open("plan_raw.lua", "w").write("\n".join(out) + "\n")
for l in out:
    if '"T"' in l:
        print(re.search(r'i=(\d+).*?n="(\w+)",cx=([-\d.]+),cy=[-\d.]+,w=([-\d.]+).*?t="([^"]*)"', l).groups(), 'ax=L' if 'ax="L"' in l else '')
