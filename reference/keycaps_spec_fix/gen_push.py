# Builds push.lua: a checksum-guarded exact-string push of edits.json to the live spec (ScriptEditorService).
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
edits = json.load(open(os.path.join(HERE, "edits.json")))
def ck(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h
before = open(os.path.join(HERE, "before", "KeyBindsRuntime.spec.lua"), "rb").read()
after = open(os.path.join(HERE, "after", "KeyBindsRuntime.spec.lua"), "rb").read()
def ls(s):
    assert "]==]" not in s and not s.startswith("\n")
    return "[==[" + s + "]==]"
pairs = ",\n".join("\t{ " + ls(e["old"]) + ", " + ls(e["new"]) + " }" for e in edits)
lua = f'''-- push.lua (2026-11-06, keycaps_spec_fix): exact-string edits to Tests.InputCamera["KeyBindsRuntime.spec"]
local BEFORE_LEN, BEFORE_SUM = {len(before)}, {ck(before)}
local AFTER_LEN, AFTER_SUM = {len(after)}, {ck(after)}
local EDITS = {{
{pairs},
}}
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local spec = game.ServerStorage.Tests.InputCamera:FindFirstChild("KeyBindsRuntime.spec")
assert(spec, "spec missing")
local src = spec.Source
if #src == AFTER_LEN and sum(src) == AFTER_SUM then
	return "already pushed: " .. AFTER_LEN .. " / " .. AFTER_SUM
end
assert(#src == BEFORE_LEN and sum(src) == BEFORE_SUM, "live spec changed: " .. #src .. " / " .. sum(src))
for i, e in EDITS do
	local a = string.find(src, e[1], 1, true)
	assert(a, "edit " .. i .. ": old string not found")
	assert(string.find(src, e[1], a + 1, true) == nil, "edit " .. i .. ": old string found twice")
	src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, a + #e[1])
end
assert(#src == AFTER_LEN and sum(src) == AFTER_SUM, "built text mismatch: " .. #src .. " / " .. sum(src))
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function()
	return src
end)
local now = spec.Source
return "pushed: " .. #now .. " / " .. sum(now) .. (if sum(now) == AFTER_SUM then " OK" else " MISMATCH")
'''
open(os.path.join(HERE, "push.lua"), "w").write(lua)
# rollback.lua: the same edits reversed (guarded by the after checksum), giving back the before text
rpairs = ",\n".join("\t{ " + ls(e["new"]) + ", " + ls(e["old"]) + " }" for e in reversed(edits))
rlua = (lua.replace(pairs, rpairs)
    .replace("push.lua (2026-11-06, keycaps_spec_fix): exact-string edits", "rollback.lua (2026-11-06, keycaps_spec_fix): reverses push.lua")
    .replace(f"local BEFORE_LEN, BEFORE_SUM = {len(before)}, {ck(before)}", f"local BEFORE_LEN, BEFORE_SUM = {len(after)}, {ck(after)}")
    .replace(f"local AFTER_LEN, AFTER_SUM = {len(after)}, {ck(after)}", f"local AFTER_LEN, AFTER_SUM = {len(before)}, {ck(before)}")
    .replace('"already pushed: "', '"already rolled back: "').replace('"pushed: "', '"rolled back: "'))
open(os.path.join(HERE, "rollback.lua"), "w").write(rlua)
print(len(lua))
