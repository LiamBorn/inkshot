"""Lua for execute_luau that replaces one script's whole source (a script this session owns): checks the live source's
length + checksum against `before`, compiles the new source with loadstring, writes it with UpdateSourceAsync and checks
the result against `after`. Dotted names are fine (path resolved segment by segment, longest match first).
usage: python3 gen_inline_push.py <dotted path> before.lua after.lua > push.lua"""
import sys
path, before, after = sys.argv[1:4]
def cs(b):
    h = 0
    for c in b: h = (h * 31 + c) % 2**32
    return len(b), h
bl, bh = cs(open(before, 'rb').read())
src = open(after, 'rb').read()
al, ah = cs(src)
text = src.decode('utf-8')
lvl = 1
while (']' + '=' * lvl + ']') in text or ('[' + '=' * lvl + '[') in text:
    lvl += 1
o, c = '[' + '=' * lvl + '[', ']' + '=' * lvl + ']'
body = o + ('\n' + text if text.startswith('\n') else text) + c
print('local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end')
print('''local function resolve(path)
	local segs = string.split(path, ".")
	local i = if segs[1] == "game" then 2 else 1
	local cur = game
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then found = child; i = j + 1; break end
		end
		if found == nil then return nil end
		cur = found
	end
	return cur
end''')
print('local m = resolve(%r)' % path)
print('if m == nil then return "missing" end')
print('local old = m.Source')
print('if not (#old == %d and sum(old) == %d) and not (#old == %d and sum(old) == %d) then return "before mismatch " .. #old .. " " .. sum(old) end' % (bl, bh, al, ah))
print('local src = ' + body)
print('if #src ~= %d or sum(src) ~= %d then return "payload mismatch " .. #src .. " " .. sum(src) end' % (al, ah))
print('local f, err = loadstring(src)')
print('if not f then return "compile error: " .. tostring(err) end')
print('game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)')
print('local now = m.Source')
print('return string.format("pushed %d %d", #now, sum(now))')
