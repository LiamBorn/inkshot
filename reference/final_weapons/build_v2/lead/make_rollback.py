"""Turns before/* vs code/* into reverse edits for multi_edit: lead/rollback_code_edits.json = { script path: [ {old_string, new_string}, ... ] }.
Range, Input and LobbyController's additions are inert on the old templates and stay (see CHANGES.md)."""
import difflib, json, os
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
PATHS = {
 'WeaponsScreenFinal.lua': 'game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenFinal',
 'WeaponsFinalModel.lua': 'game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsFinalModel',
 'WeaponsMotion.lua': 'game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsMotion',
 'WeaponsFinalLayout.lua': 'game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsFinalLayout',
 'Showroom.Range.Hud.lua': 'game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range.Hud',
}
out = {}
for name, path in PATHS.items():
    before = open(os.path.join(ROOT, 'before', name), encoding='utf-8').read()
    after = open(os.path.join(ROOT, 'code', name), encoding='utf-8').read()
    a = after.splitlines(keepends=True); b = before.splitlines(keepends=True)
    sm = difflib.SequenceMatcher(None, a, b, autojunk=False)
    edits = []
    ops = [op for op in sm.get_opcodes() if op[0] != 'equal']
    for tag, i1, i2, j1, j2 in ops:
        # add context lines until the "after" block is unique in the current text
        pre = 0
        while True:
            start = max(0, i1 - pre)
            old = ''.join(a[start:i2 + pre])
            if after.count(old) == 1 or start == 0 and i2 + pre >= len(a):
                break
            pre += 1
        new = ''.join(a[start:i1]) + ''.join(b[j1:j2]) + ''.join(a[i2:i2 + pre])
        edits.append({'old_string': old, 'new_string': new})
    # verify they rebuild the old text (applied in reverse order so earlier spans stay valid)
    check = after
    for e in reversed(edits):
        assert check.count(e['old_string']) >= 1, (name, e['old_string'][:60])
        check = check.replace(e['old_string'], e['new_string'], 1)
    assert check == before, name
    out[path] = list(reversed(edits))
    print(name, 'edits', len(edits), 'verified')
json.dump(out, open(os.path.join(ROOT, 'lead', 'rollback_code_edits.json'), 'w'), indent=1)
