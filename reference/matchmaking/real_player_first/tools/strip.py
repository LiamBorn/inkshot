import sys, re
src, dst = sys.argv[1], sys.argv[2]
data = open(src, encoding='utf-8').read()
# script_read output: "     N→line" per line
lines = data.split('\n')
out = []
for ln in lines:
    m = re.match(r'^\s*(\d+)→(.*)$', ln, re.S)
    if m:
        out.append(m.group(2))
    elif out:
        # continuation (shouldn't happen)
        out[-1] += '\n' + ln
text = '\n'.join(out)
open(dst, 'w', encoding='utf-8', newline='').write(text)
b = text.encode('utf-8')
h = 0
for x in b:
    h = (h * 31 + x) % 4294967296
print(len(b), h)
