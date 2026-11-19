# Fills scripts/build1.js.tmpl with work/geom.json + work/hashes.json -> work/build1.js
import json
S = 0.96; GT = 161; OFF = (1080 - (1212 - GT) * S) / 2
bx = lambda x: x * S
by = lambda y: (y - GT) * S + OFF
B = lambda x0, y0, x1, y1: [bx(x0), by(y0), (x1 - x0) * S, (y1 - y0) * S]
g = json.load(open('work/geom.json')); h = json.load(open('work/hashes.json'))
G = g['G']
G['fade0'] = by(300); G['fade1'] = by(650)
G['star'] = [bx(657 - 10), by(408 - 9.5), 20 * S, 19 * S]
def bbox(q):
    xs = [p[0] for p in q]; ys = [p[1] for p in q]; return [min(xs), min(ys), max(xs) - min(xs), max(ys) - min(ys)]
G['tabs']['badges_box'] = bbox(G['tabs']['badges']); G['tabs']['replays_box'] = bbox(G['tabs']['replays'])
R0 = G['row0']
R0['oc'] = [bx(668.5), by(992.5)]; R0['or'] = 60.1 * S; R0['ir'] = 49.2 * S
R0['dots'] = [bx(602), by(1056.5) - 56, (1386 - 602) * S, 56]
R0['bar_box'] = bbox(R0['bar'])
strips = [((612, 742), (617, 738)), ((773, 903), (778, 899)), ((935, 1064), (939, 1061)), ((1095, 1225), (1100, 1222)), ((1256, 1386), (1261, 1382))]
capb = [(614, 669, 745, 695), (773, 674, 908, 691), (935, 675, 1068, 690), (1096, 675, 1229, 690), (1258, 652, 1389, 701)]
names = [('Endurance', 'ENDURANCE', 'Reduces the speed of overtime debuffs'), ('Shield Boost', 'SHIELD BOOST', 'Gives you shield'),
         ('Heavy Chambers', 'HEAVY CHAMBERS', 'Increases magazine size.'), ('Rapid Fire', 'RAPID FIRE', 'Fires bullets faster!'),
         ('Fast Hands', 'FAST HANDS', 'Increases the speed at which you can equip a gun')]
cards = []
for i, ((t0, t1), (b0, b1)) in enumerate(strips):
    cards.append({'title': names[i][0], 'name': names[i][1], 'caption': names[i][2], 'selected': i == 1,
                  'strip': [[bx(t0), by(533)], [bx(t1), by(533)], [bx(b1), by(549.5)], [bx(b0), by(549.5)]],
                  'stripCy': by(541.5), 'capbox': B(*capb[i])})
U = {'title': 'BADGE NAME', 'desc': 'Not shown in either frame', 'count': '0/1', 'f': 0, 'unseen': True}
rows = [{'title': 'VICTORY', 'desc': 'Win a match', 'count': '1/1', 'f': 1},
        {'title': 'FIRST BLOOD', 'desc': 'Eliminate a player', 'count': '1/1', 'f': 1}, U, U,
        {'title': 'COMEBACK KING', 'desc': 'Win a match after falling 4 rounds behind', 'count': '0/1', 'f': 0},
        {'title': 'CLUTCH FINISH', 'desc': 'Win a match by a single round', 'count': '0/1', 'f': 0},
        {'title': 'CLOSE CALL', 'desc': 'Win a match with less than 10 health left', 'count': '0/1', 'f': 0},
        {'title': 'DECKED OUT', 'desc': 'Win a round with all 5 cards in your deck', 'count': '0/1', 'f': 0},
        {'title': '???', 'desc': 'Hidden achievement', 'count': '0/1', 'f': 0},
        {'title': 'COLLECTOR BEGINS', 'desc': 'Own 10 cards', 'count': '7/10', 'f': 0.7},
        {'title': 'GROWING COLLECTION', 'desc': 'Own 50 cards', 'count': '7/50', 'f': 0.14}, U, U, U, U]
data = {'OFF': OFF, 'G': G, 'hashes': h, 'avatar': g['avatar'], 'perk_icons': g['perk_icons'], 'trophy': g['trophy'],
        'cards': cards, 'rows': rows,
        'build': {'commit': 'feat(news): update newsfeed visuals and improve layout consistency',
                  'branch': 'feature/polish-up-game-loop (b9702591)', 'server': '2e1bb8d0-110c-4b1e-8c31-7654a5058f91'}}
def rnd(o):
    if isinstance(o, float): return round(o, 2)
    if isinstance(o, list): return [rnd(v) for v in o]
    if isinstance(o, dict): return {k: rnd(v) for k, v in o.items()}
    return o
js = open('scripts/build1.js.tmpl').read().replace('__DATA__', json.dumps(rnd(data), separators=(',', ':')))
open('work/build1.js', 'w').write(js)
print(len(js), 'chars')
