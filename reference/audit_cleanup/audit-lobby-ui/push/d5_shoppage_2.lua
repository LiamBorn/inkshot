local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1349160100 or #src ~= 203090 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tsetText(cp.Sub, if type(info.Sub) == \"string\" then info.Sub elseif cardSub ~= nil then rarity .. \" \194\183 \" .. cardSub else rarity)", "\tlocal subText = if type(info.Sub) == \"string\" then info.Sub elseif cardSub ~= nil then rarity .. \" \194\183 \" .. cardSub else rarity\n\t-- (2026-11-12, audit D5) the duplicate refund once, on the sub-line (\"Epic \194\183 Weapon Skin Crate \194\183 duplicate +750 coins\")\n\tlocal refund = tonumber(info.Refund)\n\tif refund ~= nil and refund > 0 then\n\t\tsubText ..= \" \194\183 duplicate +\" .. groups(refund) .. \" coins\"\n\tend\n\tsetText(cp.Sub, subText)" })
table.insert(H, { "\t-- the odds rows (crates only): Templates.OddsRow per rarity, top-down in Odds.List\n\tlocal odds = if type(info.Odds) == \"table\" then info.Odds else {}", "\t-- (2026-11-12, audit D5) a percent with at most 2 places (\"8.75%\", \"28%\"); a tier row from the roll's table reads its\n\t-- skins (\"Common \195\1514\") and each skin's chance in the % column; rows without them read as before\n\tlocal function pctText(n: number): string\n\t\tlocal text = string.format(\"%.2f\", math.floor(n * 100 + 0.5) / 100)\n\t\ttext = string.gsub(text, \"0+$\", \"\")\n\t\ttext = string.gsub(text, \"%.$\", \"\")\n\t\treturn text .. \"%\"\n\tend\n\t-- the odds rows (crates only): Templates.OddsRow per rarity, top-down in Odds.List\n\tlocal odds = if type(info.Odds) == \"table\" then info.Odds else {}" })
table.insert(H, { "\t\t\tsetText(row:FindFirstChild(\"Rarity\"), r)\n\t\t\tsetText(row:FindFirstChild(\"Percent\"), tostring(percent) .. \"%\")", "\t\t\t-- (audit D5) \"Common \195\1514\" and each skin's chance; the bar stays the tier's share\n\t\t\tlocal skins, each = tonumber(entry.Skins), tonumber(entry.Each)\n\t\t\tsetText(row:FindFirstChild(\"Rarity\"), if skins ~= nil and skins >= 1 then r .. \" \195\151\" .. skins else r)\n\t\t\tsetText(row:FindFirstChild(\"Percent\"), pctText(if each ~= nil then each else percent))" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1279654485 or #src ~= 204050 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1349160100 -> 1279654485 live=%d bytes=%d", PATH, sum(now), #now)
