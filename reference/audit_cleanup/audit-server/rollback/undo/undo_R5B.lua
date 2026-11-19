local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ReplicatedStorage.Shared.Config.ShopCatalog", 3409985849, 2063095439, {
	{ [==[local DEAL_GIFT_PRODUCT_IDS: { [string]: number } = {
⇥Common = 3730873164,
⇥Uncommon = 3730873223,
⇥Rare = 3730873275,
⇥Epic = 3730873315,
⇥Legendary = 3730873375,
}
]==], [==[local DEAL_GIFT_PRODUCT_IDS: { [string]: number } = {
⇥Common = 0,
⇥Uncommon = 0,
⇥Rare = 0,
⇥Epic = 0,
⇥Legendary = 0,
}
]==] },
	{ [==[local PACK_GIFT_PRODUCT_IDS: { [string]: number } = {
⇥Gems500 = 3730872689,
⇥Gems1200 = 3730872752,
⇥Gems3000 = 3730872847,
⇥Gems6500 = 3730872877,
⇥Gems15000 = 3730872924,
⇥Coins5000 = 3730872960,
⇥Coins12000 = 3730872996,
⇥Coins30000 = 3730873027,
⇥Coins65000 = 3730873080,
⇥Coins150000 = 3730873124,
}
]==], [==[local PACK_GIFT_PRODUCT_IDS: { [string]: number } = {
⇥Gems500 = 0,
⇥Gems1200 = 0,
⇥Gems3000 = 0,
⇥Gems6500 = 0,
⇥Gems15000 = 0,
⇥Coins5000 = 0,
⇥Coins12000 = 0,
⇥Coins30000 = 0,
⇥Coins65000 = 0,
⇥Coins150000 = 0,
}
]==] },
	{ [==[local DEAL_PRODUCT_IDS: { [string]: number } = {
⇥-- [SkinId] = productId: one product per deal skin
⇥InkAK_ButtonBlue = 3730873486,
⇥InkAK_Chalk = 3730873518,
⇥InkAK_CometGrey = 3730873578,
⇥InkAK_DripStripes = 3730874613,
⇥InkAK_EventHorizon = 3730876795,
⇥InkAK_HiScore = 3730876857,
⇥InkAK_KoiPond = 3730876969,
⇥InkAK_Meteorite = 3730875421,
⇥InkAK_PixelCamo = 3730874686,
⇥InkAK_RicePaper = 3730873637,
⇥InkAK_TidePool = 3730876045,
⇥InkAK_Wildstyle = 3730877044,
⇥InkBurstRifle_BrickRed = 3730873720,
⇥InkBurstRifle_CherryBlossom = 3730874813,
⇥InkBurstRifle_DragonGate = 3730877150,
⇥InkBurstRifle_Overclock = 3730877304,
⇥InkBurstRifle_Scanline = 3730874939,
⇥InkBurstRifle_Starfield = 3730874987,
⇥InkBurstRifle_ThrowUp = 3730876466,
⇥InkPistol_Aurora = 3730875046,
⇥InkPistol_CabinetBlack = 3730873775,
⇥InkPistol_HoloChip = 3730875869,
⇥InkPistol_MoonDust = 3730873864,
⇥InkPistol_PaperLantern = 3730875099,
⇥InkPistol_PrimerGrey = 3730873956,
⇥InkPistol_RiverStone = 3730874033,
⇥InkPistol_Stencil = 3730875150,
⇥InkPistol_Supernova = 3730876567,
⇥InkRPG_GridRunner = 3730875209,
⇥InkRPG_HazardTape = 3730876190,
⇥InkRPG_InkWash = 3730874102,
⇥InkRPG_Satellite = 3730874155,
⇥InkShotgun_Bamboo = 3730874189,
⇥InkShotgun_BubbleLetters = 3730876236,
⇥InkShotgun_GildedComet = 3730876301,
⇥InkShotgun_JoystickRed = 3730874228,
⇥InkShotgun_Lotus = 3730876353,
⇥InkShotgun_NeonTube = 3730876409,
⇥InkShotgun_NightSky = 3730874270,
⇥InkShotgun_TrafficCone = 3730874345,
⇥InkSniper_CheckerTag = 3730875264,
⇥InkSniper_GoldenCarp = 3730876653,
⇥InkSniper_Masterpiece = 3730877402,
⇥InkSniper_Nebula = 3730877500,
⇥InkSniper_OrbitRings = 3730875321,
⇥InkSniper_Synthwave = 3730876721,
⇥InkSniper_Tide = 3730875359,
⇥InkSniper_TokenGold = 3730874535,
}
]==], [==[local DEAL_PRODUCT_IDS: { [string]: number } = {
⇥-- [SkinId] = productId, e.g. InkAK_Chalk = 1234567890
}
]==] },
	{ [==[local PACK_PRODUCT_IDS: { [string]: number } = {
⇥Gems500 = 3730871956,
⇥Gems1200 = 3730872071,
⇥Gems3000 = 3730872128,
⇥Gems6500 = 3730872159, -- (Shop v2)
⇥Gems15000 = 3730872374,
⇥Coins5000 = 3730872437,
⇥Coins12000 = 3730872478,
⇥Coins30000 = 3730872521,
⇥Coins65000 = 3730872568,
⇥Coins150000 = 3730872630,
}
]==], [==[local PACK_PRODUCT_IDS: { [string]: number } = {
⇥Gems500 = 0,
⇥Gems1200 = 0,
⇥Gems3000 = 0,
⇥Gems6500 = 0, -- (Shop v2)
⇥Gems15000 = 0,
⇥Coins5000 = 0,
⇥Coins12000 = 0,
⇥Coins30000 = 0,
⇥Coins65000 = 0,
⇥Coins150000 = 0,
}
]==] },
	{ [==[-- Developer product ids. 0 / absent = not created yet (SOON live; Studio tests it).
-- (audit 2026-11-13, round 4) filled with the 75 Developer Products created 2026-11-13 (fixed prices, Managed pricing off;
-- reference/audit_cleanup/products/products.tsv): every deal, pack and gift below, and the bundle's two (BundleCatalog).
]==], [==[-- Developer product ids. 0 / absent = not created yet (SOON live; Studio tests it).
]==] },
} },
{ "ReplicatedStorage.Shared.Config.BundleCatalog", 1444949806, 4125122377, {
	{ [==[⇥⇥ProductId = 3730873410, -- (audit 2026-11-13, round 4) "Koi Skin Bundle" (created 2026-11-13)
⇥⇥GiftProductId = 3730873447, -- (audit 2026-11-13, round 4) "Gift: Koi Skin Bundle"
]==], [==[⇥⇥ProductId = 0,
⇥⇥GiftProductId = 0,
]==] },
} },
{ "ServerStorage.Tests.Shop.ShopGems.spec", 634791785, 419541658, {
	{ [==[⇥⇥⇥⇥t.expect(catalog.Packs[id]).toEqual({ Purchasable = true, Giftable = true }) -- (audit 2026-11-13, round 4) real products, live
]==], [==[⇥⇥⇥⇥t.expect(catalog.Packs[id]).toEqual({ Purchasable = false, Giftable = false }) -- product ids 0, live
]==] },
	{ [==[⇥⇥t.it("runs Studio test purchases of coin packs and gem packs 4-5 (Simulated); live servers refuse NoProduct", function()
⇥⇥⇥local env = setup({ NoPackProducts = true }) -- (audit 2026-11-13, round 4) the 0-id paths, on the catalog before the products
]==], [==[⇥⇥t.it("runs Studio test purchases of coin packs and gem packs 4-5 (Simulated); live servers refuse NoProduct", function()
⇥⇥⇥local env = setup()
]==] },
	{ [==[⇥⇥⇥local env = setup({ NoPackProducts = true }) -- (audit 2026-11-13, round 4) a pack without a product, as before
⇥⇥⇥local alpha = join(env, 1)
⇥⇥⇥give(env, alpha, { Gems = 300 })
]==], [==[⇥⇥⇥local env = setup()
⇥⇥⇥local alpha = join(env, 1)
⇥⇥⇥give(env, alpha, { Gems = 300 })
]==] },
	{ [==[⇥⇥Shop = if options ~= nil and options.NoPackProducts then noPackProducts() else ShopCatalog, -- (audit 2026-11-13, round 4)
]==], [==[⇥⇥Shop = ShopCatalog,
]==] },
	{ [==[-- (audit 2026-11-13, round 4) the REAL ShopCatalog with every pack's product ids at 0, as it was before the products were created
-- (2026-11-13): the 0-id paths (Studio test purchases Simulated, NoProduct on live servers) stay covered
local function noPackProducts(): any
⇥local zeroed: { [string]: any } = {}
⇥for _, id in ShopCatalog.AllPackOrder do
⇥⇥local copy = table.clone(ShopCatalog.pack(id))
⇥⇥copy.ProductId = 0
⇥⇥copy.GiftProductId = 0
⇥⇥zeroed[id] = table.freeze(copy)
⇥end
⇥return setmetatable({
⇥⇥pack = function(id: string?): any
⇥⇥⇥return if type(id) == "string" then zeroed[id] else nil
⇥⇥end,
⇥⇥giftProductId = function(kind: string?, id: string?): number
⇥⇥⇥return if kind == "Pack" then 0 else ShopCatalog.giftProductId(kind, id)
⇥⇥end,
⇥}, { __index = ShopCatalog })
end

local function setup(options: { NoPackProducts: boolean? }?): any
]==], [==[local function setup(): any
]==] },
} },
}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "ProductIds.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("ProductIds.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
