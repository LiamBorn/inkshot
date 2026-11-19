local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenPages"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3343920793 or #src ~= 210509 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local STACK_RARITY = { StreetPaint = \"Common\", NeonArcade = \"Uncommon\", CosmicVault = \"Epic\", KoiCrate = \"Legendary\" }", "-- (2026-11-13, audit Modular client_ui_meta#34) a stack's card rarity: a crate's Rarity in CrateConfig, a consumable's\n-- in ConsumableConfig (one owner each); without one, the defaults below (Common / Rare)\nlocal STACK_RARITY = (function(): { [string]: string }\n\tlocal out: { [string]: string } = {}\n\tfor _, crate in (require(ReplicatedStorage.Shared.Config.CrateConfig) :: any).List do\n\t\tif type(crate.Rarity) == \"string\" then\n\t\t\tout[crate.Id] = crate.Rarity\n\t\tend\n\tend\n\tfor id, item in InventoryModel.consumables().Items do\n\t\tif type((item :: any).Rarity) == \"string\" then\n\t\t\tout[id] = (item :: any).Rarity\n\t\tend\n\tend\n\treturn out\nend)()" })
table.insert(H, { "\t\tlocal rarity = if kind == \"Crate\" then (STACK_RARITY[item.Id] or \"Common\") else \"Rare\"", "\t\tlocal rarity = STACK_RARITY[item.Id] or (if kind == \"Crate\" then \"Common\" else \"Rare\") -- (audit Modular client_ui_meta#34)" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 159784829 or #src ~= 211068 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3343920793 -> 159784829 live=%d bytes=%d", PATH, sum(now), #now)
