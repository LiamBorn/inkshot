# work/build_<tab>.js from the template + spec. python3 -I scripts/fill.py
import json
REF = {'1_general': '73a585c9bcf8ba93aa3884f0fd148b828c7dcd8b', '2_visuals': 'b568e16e1863c15a6586fe0e5c4c0e1a5531d131',
       '3_keybinds': 'db5154818d1e925bf0151dd6ed02987b8e913162', '4_crosshair': '0573b6048557e8ea2abde49ae9201820cb11a9ad',
       '5_audio': '98faa741b1eda637a99207c404886a752f57380a'}
NAMES = {'1_general': 'Settings · 1 General', '2_visuals': 'Settings · 2 Visuals', '3_keybinds': 'Settings · 3 Keybinds',
         '4_crosshair': 'Settings · 4 Crosshair', '5_audio': 'Settings · 5 Audio'}
T = open('scripts/build.js.tmpl').read()
for i, t in enumerate(REF):
    spec = json.load(open(f'work/spec_{t}.json'))
    js = T.replace('__SPEC__', json.dumps(spec, separators=(',', ':'))).replace('__BX__', str(-1706 + 2020*i)).replace('__BY__', '4226')
    js = js.replace('__NAME__', json.dumps(NAMES[t])).replace('__REFHASH__', json.dumps(REF[t]))
    open(f'work/build_{t}.js', 'w').write(js)
    print(t, len(js))
