local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.Tests.Inventory.InventoryModelFinal.spec"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3090528700 or #src ~= 14429 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t\t\tt.expect(field(tiers, \"SkinsText\")).toEqual({\n\t\t\t\t\"2 skins \\u{00B7} 0 owned\",\n\t\t\t\t\"1 skin \\u{00B7} 0 owned\",\n\t\t\t\t\"2 skins \\u{00B7} 1 owned\",\n\t\t\t\t\"3 skins \\u{00B7} 1 owned\",\n\t\t\t\t\"4 skins \\u{00B7} 2 owned\",\n\t\t\t})", "\t\t\t-- (2026-11-12, audit D5) each skin's chance from CrateConfig.finalOdds in the skins line\n\t\t\tt.expect(field(tiers, \"SkinsText\")).toEqual({\n\t\t\t\t\"3% each \\u{00B7} 0/2 owned\",\n\t\t\t\t\"1 skin \\u{00B7} 0 owned\",\n\t\t\t\t\"9% each \\u{00B7} 1/2 owned\",\n\t\t\t\t\"10% each \\u{00B7} 1/3 owned\",\n\t\t\t\t\"8.75% each \\u{00B7} 2/4 owned\",\n\t\t\t})" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4180445217 or #src ~= 14534 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3090528700 -> 4180445217 live=%d bytes=%d", PATH, sum(now), #now)
