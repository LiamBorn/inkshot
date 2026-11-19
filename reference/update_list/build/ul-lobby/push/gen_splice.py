# Emits a checksum-checked Luau splice program for one script from hunks.json (exact-string, single-match hunks).
import json, sys, os
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
h = json.load(open(os.path.join(HERE, 'hunks.json')))
name, path = sys.argv[1], sys.argv[2]   # e.g. LobbyFlow.spec.lua  game.ServerStorage.Tests.Lobby|LobbyFlow.spec
def lit(s):
    out = []
    for b in s.encode('utf-8', 'surrogateescape'):
        c = chr(b)
        if c == '\\': out.append('\\\\')
        elif c == '"': out.append('\\"')
        elif c == '\n': out.append('\\n')
        elif c == '\t': out.append('\\t')
        elif b < 32 or b > 126: out.append('\\%d' % b)
        else: out.append(c)
    return '"' + ''.join(out) + '"'
e = h[name]
parent, child = path.split('|')
lines = []
lines.append('local function ck(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end')
lines.append('local inst = %s:FindFirstChild(%s)' % (parent, lit(child)))
lines.append('assert(inst, "missing")')
lines.append('local src = inst.Source')
lines.append('if #src == %d and ck(src) == %d then return "ALREADY AFTER" end' % (e['after']['len'], e['after']['ck']))
lines.append('assert(#src == %d and ck(src) == %d, "before mismatch: " .. #src .. " " .. ck(src))' % (e['before']['len'], e['before']['ck']))
lines.append('local H = {')
for ed in e['edits']:
    lines.append('\t{ %s, %s },' % (lit(ed['old_string']), lit(ed['new_string'])))
lines.append('}')
lines.append('''for i, hk in ipairs(H) do
	local a, b = string.find(src, hk[1], 1, true)
	assert(a, "hunk " .. i .. " not found")
	assert(not string.find(src, hk[1], b + 1, true), "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. hk[2] .. string.sub(src, b + 1)
end''')
lines.append('assert(#src == %d and ck(src) == %d, "after mismatch: " .. #src .. " " .. ck(src))' % (e['after']['len'], e['after']['ck']))
lines.append('local fn, err = loadstring(src)')
lines.append('assert(fn, "compile: " .. tostring(err))')
lines.append('''game:GetService("ScriptEditorService"):UpdateSourceAsync(inst, function(cur)
	assert(#cur == %d and ck(cur) == %d, "changed meanwhile")
	return src
end)''' % (e['before']['len'], e['before']['ck']))
lines.append('local now = inst.Source')
lines.append('return "pushed " .. inst:GetFullName() .. " " .. #now .. " " .. ck(now)')
open(os.path.join(HERE, 'push', name.replace('.lua', '') + '.splice.lua'), 'w').write('\n'.join(lines) + '\n')
print(name, 'ok', os.path.getsize(os.path.join(HERE, 'push', name.replace('.lua', '') + '.splice.lua')))
