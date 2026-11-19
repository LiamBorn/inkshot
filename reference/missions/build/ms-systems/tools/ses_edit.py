#!/usr/bin/env python3
"""Build an ASCII-only Luau snippet that applies exact-string edits to a dotted-name script through
ScriptEditorService:UpdateSourceAsync, refusing to write if the live source is not the expected 'before'.
usage: ses_edit.py <before.lua> <edits.json> <luau target expr> <out.luau>"""
import json, sys

def checksum(b):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h

def lua_str(s):
    out = ['"']
    for byte in s.encode("utf-8"):
        ch = chr(byte)
        if ch == "\\": out.append("\\\\")
        elif ch == '"': out.append('\\"')
        elif ch == "\n": out.append("\\n")
        elif ch == "\t": out.append("\\t")
        elif ch == "\r": out.append("\\r")
        elif 32 <= byte < 127: out.append(ch)
        else: out.append("\\%03d" % byte)
    out.append('"')
    return "".join(out)

before_path, edits_path, target, out_path = sys.argv[1:5]
src = open(before_path, encoding="utf-8").read()
edits = json.load(open(edits_path, encoding="utf-8"))
res = src
for i, e in enumerate(edits):
    assert res.count(e["old"]) == 1, f"edit {i}"
    res = res.replace(e["old"], e["new"], 1)
b, a = src.encode("utf-8"), res.encode("utf-8")
lines = []
lines.append("local function sum(s)\n\tlocal h = 0\n\tfor i = 1, #s do\n\t\th = (h * 31 + string.byte(s, i)) % 4294967296\n\tend\n\treturn h\nend")
lines.append(f"local target = {target}")
lines.append('if target == nil then return "STOP: target missing" end')
lines.append("local src = target.Source")
lines.append(f'if #src ~= {len(b)} or sum(src) ~= {checksum(b)} then return string.format("STOP: before moved: %d / %d", #src, sum(src)) end')
lines.append("local edits = {")
for e in edits:
    lines.append("\t{ old = " + lua_str(e["old"]) + ", new = " + lua_str(e["new"]) + " },")
lines.append("}")
lines.append("""local out = src
for i, e in edits do
	local a, b = string.find(out, e.old, 1, true)
	if a == nil then return "STOP: edit " .. i .. " not found" end
	if string.find(out, e.old, b + 1, true) ~= nil then return "STOP: edit " .. i .. " found twice" end
	out = string.sub(out, 1, a - 1) .. e.new .. string.sub(out, b + 1)
end""")
lines.append(f'if #out ~= {len(a)} or sum(out) ~= {checksum(a)} then return string.format("STOP: result %d / %d is not the expected one", #out, sum(out)) end')
lines.append("""local f, err = loadstring(out)
if f == nil then return "STOP: compile " .. tostring(err) end
local applied = false
game:GetService("ScriptEditorService"):UpdateSourceAsync(target, function(old)
	if old ~= src then return nil end
	applied = true
	return out
end)
local live = target.Source
return string.format("applied=%s live %d / %d", tostring(applied), #live, sum(live))""")
code = "\n".join(lines) + "\n"
assert all(32 <= ord(c) < 127 or c in "\n\t" for c in code)
open(out_path, "w").write(code)
print(len(b), checksum(b), "->", len(a), checksum(a), "| code", len(code), "bytes")
