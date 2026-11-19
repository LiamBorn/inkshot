local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryModel"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1765343080 or #src ~= 66735 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "InventoryModel.CrateIcons = table.freeze({\n\tKoiCrate = \"rbxassetid://84947905280829\",\n\tStreetPaint = \"rbxassetid://103799298909626\",\n\tNeonArcade = \"rbxassetid://103735045190258\",\n\tCosmicVault = \"rbxassetid://78237156454492\",\n})", "-- (2026-11-13, audit Modular client_ui_meta#34) each crate's Icon in CrateConfig (one owner)\nInventoryModel.CrateIcons = (function(): { [string]: string }\n\tlocal out: { [string]: string } = {}\n\tfor _, crate in CrateConfig.List do\n\t\tif type((crate :: any).Icon) == \"string\" then\n\t\t\tout[crate.Id] = (crate :: any).Icon\n\t\tend\n\tend\n\treturn table.freeze(out)\nend)()" })
table.insert(H, { "-- D4: each item's colour.\nInventoryModel.FinalCardColor = table.freeze({\n\tStreetPaint = \"Grey\",\n\tNeonArcade = \"Green\",\n\tCosmicVault = \"Purple\",\n\tKoiCrate = \"Orange\",\n\tXpBoost = \"Blue\",\n\tCoinBoost = \"Blue\",\n\tQuestReroll = \"Blue\",\n})\n-- D20: the contents list in the same five, best first (the template's List.Row1..Row5). No crate holds a Mythic skin\n-- (CrateConfig), so there is no Mythic row.\nInventoryModel.FinalTierOrder = table.freeze({ \"Legendary\", \"Epic\", \"Rare\", \"Uncommon\", \"Common\" })\nInventoryModel.FinalTierColor = table.freeze({\n\tLegendary = \"Orange\",\n\tEpic = \"Purple\",\n\tRare = \"Blue\",\n\tUncommon = \"Green\",\n\tCommon = \"Grey\",\n})", "-- D20: the contents list in the same five, best first (the template's List.Row1..Row5). No crate holds a Mythic skin\n-- (CrateConfig), so there is no Mythic row.\nInventoryModel.FinalTierOrder = table.freeze({ \"Legendary\", \"Epic\", \"Rare\", \"Uncommon\", \"Common\" })\nInventoryModel.FinalTierColor = table.freeze({\n\tLegendary = \"Orange\",\n\tEpic = \"Purple\",\n\tRare = \"Blue\",\n\tUncommon = \"Green\",\n\tCommon = \"Grey\",\n})\n-- D4: each item's colour; (2026-11-13, audit Modular client_ui_meta#34) its Rarity's colour (FinalTierColor): a crate's\n-- Rarity in CrateConfig, a consumable's in ConsumableConfig (one owner each); without one, finalColor's defaults\nInventoryModel.FinalCardColor = (function(): { [string]: string }\n\tlocal out: { [string]: string } = {}\n\tfor _, crate in CrateConfig.List do\n\t\tlocal color = (InventoryModel.FinalTierColor :: any)[(crate :: any).Rarity]\n\t\tif type(color) == \"string\" then\n\t\t\tout[crate.Id] = color\n\t\tend\n\tend\n\tfor id, item in InventoryModel.consumables().Items do\n\t\tlocal color = (InventoryModel.FinalTierColor :: any)[(item :: any).Rarity]\n\t\tif type(color) == \"string\" then\n\t\t\tout[id] = color\n\t\tend\n\tend\n\treturn table.freeze(out)\nend)()" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3998252731 or #src ~= 67389 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1765343080 -> 3998252731 live=%d bytes=%d", PATH, sum(now), #now)
