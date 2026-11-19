"""Chunked push of one script this session owns (no HTTP into Studio): N append scripts (each checks its own chunk's
length + checksum before appending to the non-Archivable StringValue ServerStorage.<holder>), then one apply script
(checks the joined text, the live source's before checksum, compiles, UpdateSourceAsync, checks after, removes the holder).
usage: python3 gen_chunks.py <dotted path> before.lua after.lua <outprefix> [maxbytes=12000] [holder=SV2Push]"""
import sys
path, before, after, prefix = sys.argv[1:5]
maxb = int(sys.argv[5]) if len(sys.argv) > 5 else 12000
holder = sys.argv[6] if len(sys.argv) > 6 else 'SV2Push'
def cs(b):
    h = 0
    for c in b: h = (h * 31 + c) % 2**32
    return len(b), h
SUM = 'local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end'
RESOLVE = '''local function resolve(path)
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
end'''
bl, bh = cs(open(before, 'rb').read())
data = open(after, 'rb').read()
al, ah = cs(data)
lines = data.split(b'\n')
chunks, cur = [], b''
for i, line in enumerate(lines):
    piece = line + (b'\n' if i < len(lines) - 1 else b'')
    if cur and len(cur) + len(piece) > maxb:
        chunks.append(cur); cur = b''
    cur += piece
if cur:
    chunks.append(cur)
assert b''.join(chunks) == data
def bracket(text):
    lvl = 1
    while (']' + '=' * lvl + ']') in text or ('[' + '=' * lvl + '[') in text:
        lvl += 1
    o, c = '[' + '=' * lvl + '[', ']' + '=' * lvl + ']'
    return o + ('\n' + text if text.startswith('\n') else text) + c
done = 0
for k, ch in enumerate(chunks, 1):
    cl, chs = cs(ch)
    out = [SUM,
           'local ss = game:GetService("ServerStorage")',
           'local sv = ss:FindFirstChild(%r)' % holder,
           'if sv == nil then sv = Instance.new("StringValue"); sv.Name = %r; sv.Archivable = false; sv.Parent = ss end' % holder,
           'local chunk = ' + bracket(ch.decode('utf-8')),
           'if #chunk ~= %d or sum(chunk) ~= %d then return "chunk %d mismatch " .. #chunk .. " " .. sum(chunk) end' % (cl, chs, k)]
    if k == 1:
        out.append('sv.Value = chunk')
    else:
        out.append('if #sv.Value ~= %d then return "holder has " .. #sv.Value .. " bytes, expected %d (send the chunks in order)" end' % (done, done))
        out.append('sv.Value = sv.Value .. chunk')
    out.append('return "chunk %d/%d ok, holder " .. #sv.Value' % (k, len(chunks)))
    open('%s_%d.lua' % (prefix, k), 'w').write('\n'.join(out) + '\n')
    done += cl
    print('chunk', k, cl, chs)
apply = [SUM, RESOLVE,
         'local ss = game:GetService("ServerStorage")',
         'local sv = ss:FindFirstChild(%r)' % holder,
         'if sv == nil then return "no holder" end',
         'local src = sv.Value',
         'if #src ~= %d or sum(src) ~= %d then return "joined mismatch " .. #src .. " " .. sum(src) end' % (al, ah),
         'local m = resolve(%r)' % path,
         'if m == nil then return "missing script" end',
         'local old = m.Source',
         'if not (#old == %d and sum(old) == %d) then return "before mismatch " .. #old .. " " .. sum(old) end' % (bl, bh),
         'local f, err = loadstring(src)',
         'if not f then return "compile error: " .. tostring(err) end',
         'game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)',
         'sv:Destroy()',
         'local now = m.Source',
         'return string.format("pushed %d %d", #now, sum(now))']
open('%s_apply.lua' % prefix, 'w').write('\n'.join(apply) + '\n')
print('apply', al, ah, 'chunks', len(chunks))
