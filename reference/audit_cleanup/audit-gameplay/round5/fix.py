# audit-gameplay Round 5 FIX (2026-11-14, after the lead's full suite, 4 failures from my batches): takes the 4 live
# scripts from the 00:13Z afters (pre_fix/after) to the rebuilt afters (after/; Remotes back to its base):
#   shared#20 renamed back (Remotes' six Payloads "ClientReady" again, Types.Net's `Empty` replaced by a note, the
#   PaintTransport comment as it was): Damage/NoClientDamage, Match/RespawnNow, Movement/Slide pin the real shape;
#   cg#21's remembered tier is set inside graphicsTier, so `Tier = graphicsTier()` and `effects:SetTier(graphicsTier())`
#   are back as they were (SettingsSystems/ParticleCap pins the second).
# Writes push/r5_fix_push.lua (one all-or-none batch, dry runs first; DRY flag) and rollback_fix.lua (back to the 00:13Z
# afters), each proven offline here byte for byte. usage: python3 fix.py
import os
HERE = os.path.dirname(os.path.abspath(__file__)) + '/'
def cs(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h
def read(path):
    return open(path, encoding='utf-8').read()
def entry(path, a, b, pairs):
    lines = ['\t{ "%s", %d, %d, {' % (path, a, b)]
    for old, new in pairs:
        lines.append('\t\t{ [=======[' + old + ']=======], [=======[' + new + ']=======] },')
    lines.append('\t} },')
    return '\n'.join(lines)
def apply(text, pairs):
    for old, new in pairs:
        o, n = old.replace('<T>', '\t'), new.replace('<T>', '\t')
        assert text.count(o) == 1, (old[:80], text.count(o))
        text = text.replace(o, n)
    return text

S = 'ReplicatedStorage.Shared.'
P = 'StarterPlayer.StarterPlayerScripts.Client.Rendering.ProjectileRenderer'
OLD_EMPTY = '''export type ClientReady = { ClientVersion: string? }

-- (audit 2026-11-13, Round 5, shared#20) a request with no fields (the client sends {}): RequestCancelSuperJump,
-- RequestLeaveQueue, MatchLoadedIn, RequestPaintSnapshot, RequestRespawnNow, RequestSlide (they named ClientReady before)
export type Empty = {}
'''
NEW_NOTE = '''export type ClientReady = { ClientVersion: string? }
-- (audit 2026-11-14, shared#20: not a bug) also the payload of the empty requests RequestCancelSuperJump,
-- RequestLeaveQueue, MatchLoadedIn, RequestPaintSnapshot, RequestRespawnNow and RequestSlide: the client sends {},
-- and the validators that check them accept this shape, the optional ClientVersion included
'''
OLD_TAIL = '''<T>if ok and type(tier) == "string" then
<T><T>return tier
<T>end
<T>if not warnedTier then
<T><T>warnedTier = true
<T><T>log:Warn("graphics tier lookup failed, using Medium: %s", tostring(tier))
<T>end
<T>return "Medium"
end
'''
NEW_TAIL = '''<T>if ok and type(tier) == "string" then
<T><T>vfxTierName = tier -- (audit 2026-11-13, client_gameplay#21) the tier the shot VFX get, kept for the fireball and rockets
<T><T>return tier
<T>end
<T>if not warnedTier then
<T><T>warnedTier = true
<T><T>log:Warn("graphics tier lookup failed, using Medium: %s", tostring(tier))
<T>end
<T>vfxTierName = "Medium"
<T>return "Medium"
end
'''
FIX = [  # (path, forward pairs: live 00:13Z after -> fixed)
    (S + 'Types.Net', [(OLD_EMPTY, NEW_NOTE)]),
    (S + 'Networking.Remotes', [('%s = c2s("Empty",' % n, '%s = c2s("ClientReady",' % n) for n in (
        'RequestCancelSuperJump', 'RequestLeaveQueue     ', 'MatchLoadedIn         ', 'RequestPaintSnapshot  ',
        'RequestRespawnNow     ', 'RequestSlide          ')]),
    (S + 'Paint.PaintTransport', [('''-- RequestPaintSnapshot carries an empty payload (Types/Net Empty since audit shared#20; the client sends {}); an optional
-- ClientVersion is still accepted, as before.
''', '''-- RequestPaintSnapshot carries a ClientReady payload: { ClientVersion: string? } (the client sends {}).
''')]),
    (P, [
        ('''<T>vfxTierName = graphicsTier() -- (cg#21) remembered for the fireball and rockets
<T>local created = ShotVfx.new({
''', '''<T>local created = ShotVfx.new({
'''),
        ('''<T><T>Tier = vfxTierName,
''', '''<T><T>Tier = graphicsTier(),
'''),
        ('''<T><T><T>vfxTierName = graphicsTier()
<T><T><T>effects:SetTier(vfxTierName)
''', '''<T><T><T>effects:SetTier(graphicsTier())
'''),
        (OLD_TAIL, NEW_TAIL),
    ]),
]
push, back, rows = [], [], []
for path, pairs in FIX:
    old = read(HERE + 'pre_fix/after/' + path + '.lua')  # the live 00:13Z after
    want_path = HERE + 'after/' + path + '.lua'
    new_target = read(want_path) if os.path.exists(want_path) else read(HERE + 'base/' + path + '.lua')  # Remotes: its base
    got = apply(old, pairs)
    assert got == new_target, path + ': forward does not give the rebuilt after'
    rev = [(n, o) for (o, n) in reversed(pairs)]
    assert apply(got, rev) == old, path + ': reverse does not give the live after back'
    a, b = cs(old.encode()), cs(got.encode())
    rows.append((path, a, b, len(old.encode()), len(got.encode())))
    push.append(entry(path, a, b, pairs))
    back.append(entry(path, b, a, rev))
TAIL = ['}', 'local out = {}', 'for _, e in EDITS do',
        '\tlocal r = edit(e[1], e[2], e[4], { Raw = true, Expect = e[3], DryRun = true })',
        '\tif string.sub(r, 1, 3) ~= "DRY" then return "NOTHING WRITTEN: " .. r end', '\ttable.insert(out, r)', 'end']
open(HERE + 'push/r5_fix_push.lua', 'w', encoding='utf-8').write('\n'.join(
    ['-- audit-gameplay ROUND 5 FIX PUSH (generated by round5/fix.py, 2026-11-14): shared#20 renamed back and cg#21\'s',
     '-- SetTier line restored (the lead\'s full suite: Damage/NoClientDamage, Match/RespawnNow, Movement/Slide,',
     '-- SettingsSystems/ParticleCap). One batch: every dry run first, then all writes. DRY = true: dry runs only.',
     'local DRY = true', 'local edit = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()', 'local EDITS = {']
    + push + TAIL + ['if DRY then return table.concat(out, "\\n") end', 'out = {}', 'for _, e in EDITS do',
                     '\ttable.insert(out, edit(e[1], e[2], e[4], { Raw = true, Expect = e[3] }))', 'end',
                     'return table.concat(out, "\\n")', '']))
open(HERE + 'rollback_fix.lua', 'w', encoding='utf-8').write('\n'.join(
    ['-- audit-gameplay ROUND 5 FIX ROLLBACK (generated by round5/fix.py): the 4 fixed scripts back to their 00:13Z Round 5',
     '-- afters (gated on the fixed checksums; all or none). To undo all of Round 5 instead, run rollback_round5.lua (it',
     '-- starts from the fixed afters).',
     'local edit = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()', 'local EDITS = {']
    + back + TAIL + ['out = {}', 'for _, e in EDITS do',
                     '\ttable.insert(out, edit(e[1], e[2], e[4], { Raw = true, Expect = e[3] }))', 'end',
                     'return table.concat(out, "\\n")', '']))
for r in rows:
    print('%-75s %10d -> %10d  (%d -> %d B)' % r)
for f in ('push/r5_fix_push.lua', 'rollback_fix.lua'):
    b = open(HERE + f, 'rb').read()
    print(f, len(b), 'B', cs(b))
