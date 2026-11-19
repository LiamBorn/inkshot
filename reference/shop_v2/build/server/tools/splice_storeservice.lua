local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerScriptService.Server.Services.StoreService
local src = m.Source
if #src ~= 14437 or sum(src) ~= 4077889083 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[	the real handler (StoreResult Simulated = true). StoreSimulate / StoreReset take Kind "Pack" / "Deal" too.
	Owner: weapon showroom stream B (packs and daily deals: Shop build, shop-systems).
]]]====], [====[	the real handler (StoreResult Simulated = true). StoreSimulate / StoreReset take Kind "Pack" / "Deal" too.
	(Shop v2, shop2-server, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.7, record build/server/CHANGES.md) CRATES &
	BOOSTS bought with gems (RequestStorePurchase Kind "Offer"), coin packs and gem packs 4-5 (every pack is priced),
	gift products' prices, the new c2s remote RequestGiftCheck (Store:GiftCheck, Notify GiftCheck) and PolicyService
	(D36): GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted, read once per player before their first
	StoreCatalog (2 retries; a failure or a missing answer counts as restricted: fail closed) and cached until they leave.
	In Studio only, the ReplicatedStorage attribute ShopPolicyTest = "Restricted" | "Open" overrides it (any other value:
	the real answer). Restricted players see the crate offers off sale and are refused "Restricted".
	Owner: weapon showroom stream B (packs and daily deals: Shop build, shop-systems; Shop v2: shop2-server).
]]]====] },
{ [====[local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")]====], [====[local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService") -- (Shop v2, D36)
local ReplicatedStorage = game:GetService("ReplicatedStorage")]====] },
{ [====[local names: { [number]: { Name: string, At: number } } = {} -- user names looked up for gifts
]====], [====[local names: { [number]: { Name: string, At: number } } = {} -- user names looked up for gifts
local policies: { [Player]: boolean } = {} -- (Shop v2, D36) paid random items restricted, per player (nil = not read yet)

-- (Shop v2) Studio's test override of PolicyService: ReplicatedStorage attribute ShopPolicyTest (never read live).
local POLICY_TEST_ATTRIBUTE = "ShopPolicyTest"
local POLICY_ATTEMPTS = 3 -- the first read + 2 retries

local function policyOverride(): boolean?
	if not RunService:IsStudio() then
		return nil
	end
	local value = ReplicatedStorage:GetAttribute(POLICY_TEST_ATTRIBUTE)
	if value == "Restricted" then
		return true
	elseif value == "Open" then
		return false
	end
	return nil
end

-- (Shop v2, D36) Reads and caches whether paid random items are restricted for `player`; a failure (after 2 retries) or an
-- answer without the field counts as restricted (fail closed). Yields.
local function fetchPolicyAsync(player: Player): boolean
	for attempt = 1, POLICY_ATTEMPTS do
		local ok, info = pcall(function(): any
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if ok and type(info) == "table" then
			local restricted = info.ArePaidRandomItemsRestricted ~= false
			policies[player] = restricted
			return restricted
		end
		if attempt < POLICY_ATTEMPTS then
			task.wait(attempt)
		else
			log:Warn("PolicyService for %s failed (%s): crate offers stay off sale for them", player.Name, tostring(info))
		end
	end
	policies[player] = true
	return true
end

-- (Shop v2, D36) Whether crates bought with gems are refused for `player`: Studio's override, else the cached answer (not
-- read yet: restricted).
local function restrictedFor(player: Player): boolean
	local override = policyOverride()
	if override ~= nil then
		return override
	end
	local known = policies[player]
	if known == nil then
		return true
	end
	return known
end
]====] },
{ [====[	end
	for _, id in ShopCatalog.PackOrder do
		local pack = ShopCatalog.pack(id)]====], [====[	end
	for _, id in ShopCatalog.AllPackOrder do -- (Shop v2) every gem and coin pack, and their gift products
		local pack = ShopCatalog.pack(id)]====] },
{ [====[			table.insert(products, { ProductId = pack.ProductId, Of = id })
		end
	end
	local now = os.time()]====], [====[			table.insert(products, { ProductId = pack.ProductId, Of = id })
			table.insert(products, { ProductId = pack.GiftProductId, Of = id .. " (gift)" })
		end
	end
	for tier, productId in ShopCatalog.DealGiftProducts do -- (Shop v2) one gift product per deal rarity tier
		table.insert(products, { ProductId = productId, Of = tier .. " deals (gift)" })
	end
	local now = os.time()]====] },
{ [====[		end,
		NewId = function(): string]====], [====[		end,
		Policy = restrictedFor, -- (Shop v2, D36)
		GetPlayers = function(): { Player } -- (Shop v2) GiftCheck
			return Players:GetPlayers()
		end,
		NewId = function(): string]====] },
{ [====[		end)
	end))

	-- The game's ONE receipt handler: nothing else may set MarketplaceService.ProcessReceipt.]====], [====[		end)
	end))
	-- (Shop v2) the gift picker's OWNED rows: read-only, no yield
	Net.Server.SetValidator("RequestGiftCheck", RequestSchemas.Validators.RequestGiftCheck)
	maid:Add(Net.Server.On("RequestGiftCheck", function(player: Player, payload: any)
		local ok, err = pcall(function()
			current:GiftCheck(player, payload)
		end)
		if not ok then
			log:Warn("GiftCheck for %s failed: %s", player.Name, tostring(err))
		end
	end))

	-- The game's ONE receipt handler: nothing else may set MarketplaceService.ProcessReceipt.]====] },
{ [====[		task.spawn(function()
			current:OnProfileLoadedAsync(player)]====], [====[		task.spawn(function()
			fetchPolicyAsync(player) -- (Shop v2, D36) before the first StoreCatalog (its Policy and crate offers)
			current:OnProfileLoadedAsync(player)]====] },
{ [====[		current:Forget(player)
	end))]====], [====[		current:Forget(player)
		policies[player] = nil -- (Shop v2)
	end))]====] },
{ [====[		bridge:Invoke("StoreReset", { Kind = "Deal", DealId = "InkAK_Chalk" })      -- that skin's copies (default: today's)
]]]====], [====[		bridge:Invoke("StoreReset", { Kind = "Deal", DealId = "InkAK_Chalk" })      -- that skin's copies (default: today's)
	(Shop v2) coin packs and gem packs 4-5 are packs; gifts of deals and packs:
		bridge:Invoke("StoreSimulate", { Kind = "Pack", PackId = "Coins12000" })    -- +12,000 coins through the real handler
		bridge:Invoke("StoreSimulate", { Kind = "Gift", DealId = "InkAK_Chalk", RecipientUserId = -2 })  -- to Player2
		bridge:Invoke("StoreSimulate", { Kind = "Gift", PackId = "Gems500" })      -- no recipient: kept as a gift token
]]]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 18597 or sum(src) ~= 3607318585 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)
