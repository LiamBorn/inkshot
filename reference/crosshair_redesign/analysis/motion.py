import json, math
rows = json.load(open('analysis/blobs.json'))
C = (239.5, 229.5)
out = []
for r in rows:
    parts = [b for b in r['blobs'] if (40 <= b['n'] <= 52 and max(b['w'], b['h']) <= 14) or (280 <= b['n'] <= 360 and b['el'] > 3)]
    arms = []
    for b in parts:
        dx, dy = b['cx'] - C[0], b['cy'] - C[1]
        d = math.hypot(dx, dy)
        if d < 8 or d > 260: continue
        a = math.degrees(math.atan2(dy, dx)) % 90  # fold quadrants
        if a > 45: a -= 90
        arms.append((d, a, b['n']))
    bar = [b for b in r['blobs'] if b['h'] in (11, 12, 13) and b['w'] >= 10 and abs(b['cy'] - 369.5) < 3]
    out.append(dict(t=r['t'], kind=('dash' if any(x[2] < 60 for x in arms) else 'bracket' if arms else '-'),
        gap=round(sum(x[0] for x in arms) / len(arms), 1) if arms else None,
        rot=round(sum(x[1] for x in arms) / len(arms), 1) if arms else None,
        bar=(round(bar[0]['cx'] - bar[0]['w'] / 2, 1), bar[0]['w']) if bar else None))
json.dump(out, open('analysis/motion.json', 'w'))
for o in out:
    if 7.9 <= o['t'] <= 9.4 or 16.8 <= o['t'] <= 18.1 or 18.9 <= o['t'] <= 19.9:
        print(o)
