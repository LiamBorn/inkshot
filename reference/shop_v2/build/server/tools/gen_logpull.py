"""Lua for execute_luau that prints a script's source to the Studio log in escaped chunks (no HTTP into Studio).
usage: python3 gen_logpull.py <runid> <path>=<name> ...   (path: dotted, may contain names with dots, e.g. X.spec)
Bytes outside 32..126 plus '\\' and '|' are written as \\xHH; each line: [SV2P:<runid>] <name> <i>/<n> <chunk>|"""
import sys
run = sys.argv[1]
items = [a.split('=', 1) for a in sys.argv[2:]]
L = ['local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end',
     'local function resolve(path)',
     '\tlocal segs = string.split(path, ".")',
     '\tlocal i = if segs[1] == "game" then 2 else 1',
     '\tlocal cur = game',
     '\twhile i <= #segs do',
     '\t\tlocal found = nil',
     '\t\tfor j = #segs, i, -1 do',
     '\t\t\tlocal child = cur:FindFirstChild(table.concat(segs, ".", i, j))',
     '\t\t\tif child ~= nil then found = child; i = j + 1; break end',
     '\t\tend',
     '\t\tif found == nil then return nil end',
     '\t\tcur = found',
     '\tend',
     '\treturn cur',
     'end',
     'local function esc(s) return (string.gsub(s, ".", function(c) local b = string.byte(c) if b < 32 or b > 126 or b == 92 or b == 124 then return string.format("\\\\x%02X", b) end return nil end)) end',
     'local ITEMS = {']
for path, name in items:
    L.append('\t{ %r, %r },' % (path, name))
L += ['}',
      'local out = {}',
      'for _, it in ITEMS do',
      '\tlocal inst = resolve(it[1])',
      '\tif inst == nil or not inst:IsA("LuaSourceContainer") then table.insert(out, "MISSING " .. it[1]) continue end',
      '\tlocal src = inst.Source',
      '\tlocal e = esc(src)',
      '\tlocal pieces = {}',
      '\tlocal i = 1',
      '\twhile i <= #e do',
      '\t\tlocal j = math.min(#e, i + 699)',
      '\t\tlocal w0 = math.max(i, j - 3)',
      '\t\tlocal k = string.find(string.sub(e, w0, j), "\\\\", 1, true)',
      '\t\tif k then local pos = w0 + k - 1 if pos + 3 > j then j = pos - 1 end end',
      '\t\ttable.insert(pieces, string.sub(e, i, j))',
      '\t\ti = j + 1',
      '\tend',
      '\tif #pieces == 0 then pieces = { "" } end',
      '\tfor k, piece in pieces do',
      '\t\tprint(string.format("[SV2P:%s] %%s %%d/%%d %%s|", it[2], k, #pieces, piece))' % run,
      '\tend',
      '\ttable.insert(out, string.format("%s %d %d", it[2], #src, sum(src)))',
      'end',
      'return table.concat(out, "\\n")']
print('\n'.join(L).replace("%r", "%r"))
