# work/build_pair_<a>_<b>.js : several boards per call. python3 -I scripts/fill_multi.py 2_visuals,3_keybinds 4_crosshair,5_audio
import json, sys
REF = {'1_general': '73a585c9bcf8ba93aa3884f0fd148b828c7dcd8b', '2_visuals': 'b568e16e1863c15a6586fe0e5c4c0e1a5531d131',
       '3_keybinds': 'db5154818d1e925bf0151dd6ed02987b8e913162', '4_crosshair': '0573b6048557e8ea2abde49ae9201820cb11a9ad',
       '5_audio': '98faa741b1eda637a99207c404886a752f57380a'}
ORDER = list(REF)
NAMES = {'1_general': 'Settings · 1 General', '2_visuals': 'Settings · 2 Visuals', '3_keybinds': 'Settings · 3 Keybinds',
         '4_crosshair': 'Settings · 4 Crosshair', '5_audio': 'Settings · 5 Audio'}
T = open('scripts/build_multi.js.tmpl').read()
for grp in sys.argv[1:]:
    tabs = grp.split(',')
    jobs = [dict(spec=json.load(open(f'work/spec_{t}.json')), bx=-1706 + 2020*ORDER.index(t), by=4226, name=NAMES[t], ref=REF[t]) for t in tabs]
    js = T.replace('__JOBS__', json.dumps(jobs, separators=(',', ':'), ensure_ascii=False))
    out = f'work/build_multi_{"_".join(t.split("_")[0] for t in tabs)}.js'
    open(out, 'w').write(js); print(out, len(js))
