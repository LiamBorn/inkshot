# Emits an undo splice per script: each of this session's new_strings must be found exactly once and is put back to its
# old_string (reverse order); other sessions' edits elsewhere in the file are kept. Compile-checked before the write.
import json, os
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
h = json.load(open(os.path.join(HERE, 'hunks.json')))
PATHS = {
    'HudCorner.lua': ('game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.LobbyScreen', 'HudCorner'),
    'LobbyFlow.lua': ('game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController', 'LobbyFlow'),
    'LobbyController.lua': ('game.StarterPlayer.StarterPlayerScripts.Client.Controllers', 'LobbyController'),
    'MonetizationPackScreen.lua': ('game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens', 'MonetizationPackScreen'),
    'LobbyHudCorner.spec.lua': ('game.ServerStorage.Tests.Lobby', 'LobbyHudCorner.spec'),
    'LobbyFlow.spec.lua': ('game.ServerStorage.Tests.Lobby', 'LobbyFlow.spec'),
    'BundleCard.spec.lua': ('game.ServerStorage.Tests.Lobby', 'BundleCard.spec'),
}
def lit(s):
    out = []
    for b in s.encode('utf-8'):
        c = chr(b)
        if c == '\\': out.append('\\\\')
        elif c == '"': out.append('\\"')
        elif c == '\n': out.append('\\n')
        elif c == '\t': out.append('\\t')
        elif b < 32 or b > 126: out.append('\\%d' % b)
        else: out.append(c)
    return '"' + ''.join(out) + '"'
for name, (parent, child) in PATHS.items():
    e = h[name]
    L = ['-- undo ul-lobby (Update List build, 2026-11-11) in ' + child + ': run in Edit (execute_luau / command bar); prints the result',
         'local function ck(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end',
         'local inst = %s:FindFirstChild(%s)' % (parent, lit(child)),
         'assert(inst, "missing")',
         'local src = inst.Source',
         'local H = {']
    for ed in reversed(e['edits']):
        L.append('\t{ %s, %s },' % (lit(ed['new_string']), lit(ed['old_string'])))
    L.append('}')
    L.append('''for i, hk in ipairs(H) do
	local a, b = string.find(src, hk[1], 1, true)
	assert(a, "undo hunk " .. i .. " not found (already undone, or edited since)")
	assert(not string.find(src, hk[1], b + 1, true), "undo hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. hk[2] .. string.sub(src, b + 1)
end
local fn, err = loadstring(src)
assert(fn, "compile: " .. tostring(err))
local before = inst.Source
game:GetService("ScriptEditorService"):UpdateSourceAsync(inst, function(cur)
	assert(cur == before, "changed meanwhile")
	return src
end)
local now = inst.Source''')
    L.append('return "undone " .. inst:GetFullName() .. " " .. #now .. " " .. ck(now) .. %s' % lit(' (before this session: %d / %d)' % (e['before']['len'], e['before']['ck'])))
    out = os.path.join(HERE, 'rollback', 'undo_' + name.replace('.lua', '') + '.lua')
    open(out, 'w').write('\n'.join(L) + '\n')
    print(os.path.basename(out), os.path.getsize(out))
