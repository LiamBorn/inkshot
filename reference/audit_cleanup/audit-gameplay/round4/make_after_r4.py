# audit-gameplay (2026-11-13 21:xxZ): bring after/ up to the live place after the skips, dead-specs and Round 4 pushes,
# so lead/tools/compare_sums.py reads them LIVE. Each after-copy is rebuilt offline from its before (after/ when that is
# the before, else the 01:08 autosave dump) by running my own rollback hunks forward, and is written only when it lands on
# the after-checksum I recorded. Old after/ copies move to round4/after_pre_r4/. New specs are copied in after their
# checksum is checked. usage: python3 make_after_r4.py [--ranked]   (--ranked: RankedController too, once it is live)
import os, re, shutil, sys

ROOT = '/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup/'
ME = ROOT + 'audit-gameplay/'
DUMP = ROOT + 'audit-hud-ui/dead_specs/autosave10/'
AFTER = ME + 'after/'
BEFORE = ME + 'before/'
PRE = ME + 'round4/after_pre_r4/'


def cs(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


def read(path):
    return open(path, 'rb').read().decode('utf-8')


def source_for(path, want):
    for cand in (AFTER + path + '.lua', DUMP + path + '.lua'):
        if os.path.exists(cand):
            text = read(cand)
            if cs(text.encode()) == want:
                return text, cand
    raise SystemExit('no copy of %s at %d' % (path, want))


def forward(text, pairs):
    # pairs are rollback hunks { after-text, before-text } in rollback order; forward = before -> after, reversed
    for new, old in reversed(pairs):
        new = new.replace('<T>', '\t')
        old = old.replace('<T>', '\t')
        n = text.count(old)
        if n != 1:
            raise SystemExit('hunk matches %d times' % n)
        text = text.replace(old, new)
    return text


def pairs_of(block, bracket):
    strings = re.findall(r'\[' + bracket + r'\[(.*?)\]' + bracket + r'\]', block, re.S)
    assert len(strings) % 2 == 0, len(strings)
    return [(strings[i], strings[i + 1]) for i in range(0, len(strings), 2)]


jobs = []  # (path, before sum, after sum, pairs)
rb = read(ME + 'round4/rollback_round4.lua')
heads = list(re.finditer(r'^\t\{ "([^"]+)", (\d+), (\d+), \{\n', rb, re.M))
end_all = rb.index('\nlocal out = {}')
for i, m in enumerate(heads):
    stop = heads[i + 1].start() if i + 1 < len(heads) else end_all
    jobs.append((m.group(1), int(m.group(3)), int(m.group(2)), pairs_of(rb[m.end():stop], '=======')))
for file, path, before, after in (
    ('skips/rollback_skips.lua', 'StarterPlayer.StarterPlayerScripts.Client.Controllers.KeyBindsController', 1067045808, 426793604),
    ('deadspecs/rollback_deadspecs.lua', 'ServerStorage.Tests.SuperJump.Map.MapHint.spec', 3718660490, 3762735213),
):
    text = read(ME + file)
    assert ('local PATH = "%s"' % path) in text
    block = text[text.index('local HUNKS = {'):]
    jobs.append((path, before, after, pairs_of(block, '==')))
if '--ranked' in sys.argv:
    push = read(ME + 'round4/ranked/push_ranked.lua')
    parts = re.findall(r'\[==\[(.*?)\]==\]', push, re.S)
    jobs.append(('StarterPlayer.StarterPlayerScripts.Client.Controllers.RankedController', 2466693460, 2926302451,
                 list(reversed([(parts[i + 1], parts[i]) for i in range(0, len(parts), 2)]))))

os.makedirs(PRE, exist_ok=True)
for path, before, after, pairs in jobs:
    target = AFTER + path + '.lua'
    if os.path.exists(target) and cs(open(target, 'rb').read()) == after:
        print('same   ', path)
        continue
    text, origin = source_for(path, before)
    out = forward(text, pairs)
    got = cs(out.encode())
    if got != after:
        raise SystemExit('%s: forward gives %d, recorded %d' % (path, got, after))
    target = AFTER + path + '.lua'
    if os.path.exists(target):
        old = read(target)
        if cs(old.encode()) == after:
            print('same   ', path)
            continue
        shutil.copyfile(target, PRE + path + '.lua')
    elif not os.path.exists(BEFORE + path + '.lua'):
        open(BEFORE + path + '.lua', 'wb').write(text.encode())
    open(target, 'wb').write(out.encode())
    print('after  ', path, before, '->', after, '(from', os.path.relpath(origin, ROOT) + ')')

SPECS = {
    'skips/specs/KeyCaptureFocus.spec.lua': 2140121729,
    'round4/specs/SplatPayoutSchema.spec.lua': 2712577376,
    'round4/specs/LogLiveLevel.spec.lua': 273569998,
    'round4/specs/UpdateLogFrozen.spec.lua': 1199833325,
    'round4/specs/CameraHitchVelocity.spec.lua': 1547225570,
    'round4/specs/PadAssistMouse.spec.lua': 3640569263,
}
if '--ranked' in sys.argv:
    SPECS['round4/ranked/RankedOff.spec.lua'] = 1167448612
for rel, want in SPECS.items():
    b = open(ME + rel, 'rb').read()
    if cs(b) != want:
        raise SystemExit('%s is %d, recorded %d' % (rel, cs(b), want))
    name = 'ServerStorage.Tests.Audit.Gameplay.' + os.path.basename(rel)
    open(AFTER + name, 'wb').write(b)
    print('spec   ', name, want)
print('after/ now holds', len([f for f in os.listdir(AFTER) if f.endswith('.lua')]), 'copies')
