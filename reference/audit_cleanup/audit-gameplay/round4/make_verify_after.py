# audit-gameplay: write scratchpad verify_after.lua, one Edit read that checks every after/ copy against the live place.
import os
ME = '/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup/audit-gameplay/'
OUT = '/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/7c5f217e-99b1-4135-9c54-2a879b7d1198/scratchpad/verify_after.lua'
def cs(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h
rows = []
for f in sorted(os.listdir(ME + 'after')):
    if f.endswith('.lua'):
        rows.append('\t{ "%s", %d },' % (f[:-4], cs(open(ME + 'after/' + f, 'rb').read())))
lua = '''-- audit-gameplay: every after/ copy (%d) against the live place (read only)
local function resolve(path)
	local segs = string.split(path, ".")
	local node: Instance = game
	local i = 1
	while i <= #segs do
		local name = segs[i]
		local child = node:FindFirstChild(name)
		local j = i
		while child == nil and j < #segs do
			j += 1
			name = name .. "." .. segs[j]
			child = node:FindFirstChild(name)
		end
		if child == nil then return nil end
		node = child
		i = j + 1
	end
	return node
end
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) %% 4294967296 end return h end
local WANT = {
%s
}
local live, bad = 0, {}
for _, row in WANT do
	local inst = resolve(row[1])
	if inst == nil then
		table.insert(bad, "MISSING " .. row[1])
	else
		local got = sum((inst :: any).Source)
		if got == row[2] then live += 1 else table.insert(bad, string.format("OTHER %%s live %%d after %%d", row[1], got, row[2])) end
	end
end
return string.format("LIVE %%d of %%d", live, #WANT) .. (if #bad > 0 then "\\n" .. table.concat(bad, "\\n") else "")
''' % (len(rows), '\n'.join(rows))
open(OUT, 'w').write(lua)
print(len(rows), 'rows ->', OUT)
