local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.ShopView"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1860536681 or #src ~= 62826 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tFeatured = table.freeze({\n\t\tBundleId = \"TestBundle\",\n\t\tOldPriceText = \"1,149\",\n\t\tDiscountText = \"-30%\",\n\t\tIncludesText = \"INCLUDES 2 WEAPON SKINS\",\n\t\tListPrice = 799,\n\t}),\n\tDealPool = table.freeze({}),\n\tPacks = table.freeze({\n\t\ttable.freeze({ Id = \"Gems500\", Gems = 500, Sub = \"Currency\", ProductId = 0, ListPrice = 99 }),\n\t\ttable.freeze({ Id = \"Gems1200\", Gems = 1200, Sub = \"+20% bonus\", Tag = \"POPULAR\", ProductId = 0, ListPrice = 219 }),\n\t\ttable.freeze({ Id = \"Gems3000\", Gems = 3000, Sub = \"+50% bonus\", Tag = \"BEST VALUE\", ProductId = 0, ListPrice = 479 }),\n\t}),", "\t-- (2026-11-13, overnight decision via the lead) no prices here: ShopCatalog owns them (these read SOON)\n\tFeatured = table.freeze({\n\t\tBundleId = \"TestBundle\",\n\t\tIncludesText = \"INCLUDES 2 WEAPON SKINS\",\n\t}),\n\tDealPool = table.freeze({}),\n\tPacks = table.freeze({\n\t\ttable.freeze({ Id = \"Gems500\", Gems = 500, Sub = \"Currency\", ProductId = 0 }),\n\t\ttable.freeze({ Id = \"Gems1200\", Gems = 1200, Sub = \"+20% bonus\", Tag = \"POPULAR\", ProductId = 0 }),\n\t\ttable.freeze({ Id = \"Gems3000\", Gems = 3000, Sub = \"+50% bonus\", Tag = \"BEST VALUE\", ProductId = 0 }),\n\t})," })
table.insert(H, { "local FALLBACK_OFFERS = {\n\t{ Id = \"NeonArcade\", Kind = \"Crate\", ItemId = \"NeonArcade\", Count = 1, Gems = 300, Name = \"Neon Arcade Crate\", Sub = \"Weapon Skin Crate\", Rarity = \"Uncommon\", Random = true },\n\t{ Id = \"CosmicVault\", Kind = \"Crate\", ItemId = \"CosmicVault\", Count = 1, Gems = 600, Name = \"Cosmic Vault Crate\", Sub = \"Weapon Skin Crate\", Rarity = \"Epic\", Tag = \"POPULAR\", Random = true },\n\t{ Id = \"QuestReroll5\", Kind = \"Consumable\", ItemId = \"QuestReroll\", Count = 5, Gems = 250, Name = \"Quest Reroll\", Sub = \"Swaps a weekly quest\", Rarity = \"Rare\", Tag = \"BEST VALUE\", Random = false },\n}", "-- (2026-11-13, overnight decision via the lead) emptied: ShopCatalog.Offers is the one owner (no old prices in the client)\nlocal FALLBACK_OFFERS = {}" })
table.insert(H, { "local FALLBACK_PACKS: { [string]: { { any } } } = {\n\tGems = {\n\t\t{ \"Gems500\", 500, 99, \"Gem Pack\" },\n\t\t{ \"Gems1200\", 1200, 219, \"+8% Bonus\" },\n\t\t{ \"Gems3000\", 3000, 479, \"+24% Bonus\", \"POPULAR\" },\n\t\t{ \"Gems6500\", 6500, 899, \"+43% Bonus\" },\n\t\t{ \"Gems15000\", 15000, 1799, \"+65% Bonus\", \"BEST VALUE\" },\n\t},\n\tCoins = {\n\t\t{ \"Coins5000\", 5000, 99, \"Coin Pack\" },\n\t\t{ \"Coins12000\", 12000, 219, \"+8% Bonus\" },\n\t\t{ \"Coins30000\", 30000, 479, \"+24% Bonus\", \"POPULAR\" },\n\t\t{ \"Coins65000\", 65000, 899, \"+43% Bonus\" },\n\t\t{ \"Coins150000\", 150000, 1799, \"+65% Bonus\", \"BEST VALUE\" },\n\t},\n}", "-- (2026-11-13, overnight decision via the lead) emptied: ShopCatalog's packs are the one owner (no old prices in the client)\nlocal FALLBACK_PACKS: { [string]: { { any } } } = {\n\tGems = {},\n\tCoins = {},\n}" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1710813657 or #src ~= 61997 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1860536681 -> 1710813657 live=%d bytes=%d", PATH, sum(now), #now)
