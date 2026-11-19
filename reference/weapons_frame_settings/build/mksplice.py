"""Lua for execute_luau that splices hunks into a script addressed by a dotted name (multi_edit can't address those):
checks the old source's length + checksum, applies each unique old -> new, checks the result against the local after
file, compiles, writes with UpdateSourceAsync.   usage: python3 mksplice.py <lua path expr> before.lua after.lua hunks.json"""
import json, sys
path, before, after, hunks = sys.argv[1:5]
def cs(b):
    h = 0
    for c in b: h = (h * 31 + c) % 2**32
    return len(b), h
bl, bh = cs(open(before, 'rb').read()); al, ah = cs(open(after, 'rb').read())
H = json.load(open(hunks))
lvl = 4
txt = ''.join(h['old_string'] + h['new_string'] for h in H)
while (']' + '=' * lvl + ']') in txt: lvl += 1
o, c = '[' + '=' * lvl + '[', ']' + '=' * lvl + ']'
def lit(s):
    return o + ('\n' + s if s.startswith('\n') else s) + c
lines = ['local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end',
         'local m = ' + path, 'local src = m.Source',
         'if #src ~= %d or sum(src) ~= %d then return "before mismatch " .. #src .. " " .. sum(src) end' % (bl, bh),
         'local H = {']
for h in H:
    lines.append('{ ' + lit(h['old_string']) + ', ' + lit(h['new_string']) + ' },')
lines += ['}',
          'for i, pair in H do',
          '\tlocal a, b = string.find(src, pair[1], 1, true)',
          '\tif not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end',
          '\tsrc = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)',
          'end',
          'if #src ~= %d or sum(src) ~= %d then return "after mismatch " .. #src .. " " .. sum(src) end' % (al, ah),
          'if not loadstring(src) then return "compile error" end',
          'game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)',
          'return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)']
print('\n'.join(lines))
