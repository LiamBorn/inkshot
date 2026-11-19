local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsFinalModel"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3074411955 or #src ~= 23053 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "Model.AbilityKey = \"X\" -- (D21) Shared/Input/KeyBinds: the Special is X\n", "-- (D21) the Special's key; (2026-11-13, audit Modular client_ui_lobby#46) read from Shared.Input.KeyBinds (the Special's\n-- default binding: \"X\" today), \"\226\128\147\" if it can't be read\nModel.AbilityKey = (function(): string\n\tlocal ok, text = pcall(function(): string\n\t\tlocal KeyBinds = require(game:GetService(\"ReplicatedStorage\").Shared.Input.KeyBinds) :: any\n\t\treturn KeyBinds.DisplayName(KeyBinds.ById.Special.Default[1])\n\tend)\n\treturn if ok and type(text) == \"string\" and text ~= \"\" then text else \"\226\128\147\"\nend)()\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1272470093 or #src ~= 23491 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3074411955 -> 1272470093 live=%d bytes=%d", PATH, sum(now), #now)
