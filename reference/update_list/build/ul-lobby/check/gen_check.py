# Emits check_live.lua: a READ-ONLY Studio check of ul-lobby's 7 scripts (no writes). For each script it prints
# length / checksum, EXACT when that equals ul-lobby's pushed "after" (scripts other sessions don't edit), and how many
# times each of ul-lobby's hunks is present (a 60-byte prefix + the hunk's length + checksum; the undo needs each = 1).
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
SHARED = {'LobbyController.lua'}  # other sessions edit it too: no EXACT expectation, hunk counts only
def ck(b):
    x = 0
    for c in b: x = (x * 31 + c) % 4294967296
    return x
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
L = ['-- READ-ONLY check of ul-lobby (Update List build, 2026-11-11): run in Edit; returns one line per script',
     'local function ck(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end',
     'local out = {}',
     'local function check(name, parent, child, expLen, expCk, hunks)',
     '\tlocal inst = parent:FindFirstChild(child)',
     '\tif not inst then table.insert(out, name .. " MISSING") return end',
     '\tlocal src = inst.Source',
     '\tlocal line = name .. " " .. #src .. "/" .. ck(src)',
     '\tif expLen then line ..= if #src == expLen and ck(src) == expCk then " EXACT" else " DIFF" end',
     '\tlocal counts = {}',
     '\tfor _, hk in ipairs(hunks) do',
     '\t\tlocal pre, len, sum, n, p = hk[1], hk[2], hk[3], 0, 1',
     '\t\twhile true do',
     '\t\t\tlocal a = string.find(src, pre, p, true)',
     '\t\t\tif not a then break end',
     '\t\t\tif ck(string.sub(src, a, a + len - 1)) == sum and a + len - 1 <= #src then n += 1 end',
     '\t\t\tp = a + 1',
     '\t\tend',
     '\t\ttable.insert(counts, n)',
     '\tend',
     '\ttable.insert(out, line .. " hunks=" .. table.concat(counts, ","))',
     'end']
for name, (parent, child) in PATHS.items():
    e = h[name]
    hs = []
    for ed in e['edits']:
        b = ed['new_string'].encode('utf-8')
        pre = b[:60].decode('utf-8', 'ignore')
        hs.append('{ %s, %d, %d }' % (lit(pre), len(b), ck(b)))
    exp = 'nil, nil' if name in SHARED else '%d, %d' % (e['after']['len'], e['after']['ck'])
    L.append('check(%s, %s, %s, %s, { %s })' % (lit(child), parent, lit(child), exp, ', '.join(hs)))
L.append('return table.concat(out, " | ")')
p = os.path.join(HERE, 'check', 'check_live.lua')
open(p, 'w').write('\n'.join(L) + '\n')
print(p, os.path.getsize(p))
