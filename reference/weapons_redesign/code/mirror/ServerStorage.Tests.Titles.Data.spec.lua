--!strict
--[[
	Titles/Data (titles build, helper A, 2026-10-12; reference/titles/build/CONTRACT.md §1 A, §2; PLAN.md §4.1):
	  * TitleConfig: the 24 titles in plan order (10 Set 1, 13 Set 2, Developer last), names, rarities, sets, size
	    classes, placeholder prices, DevOnly, IsTitle, frozen.
	  * ItemCatalog: every title is a hidden Cosmetic with Slot "Title", never StartOwned, not in the shop or the
	    loadouts; the Developer title is DevOnly.
	  * InventoryService/Ownership: titles are never auto-unlocked (even Developer, Price 0, at the max level), so
	    pendingUnlocks / applyUnlocks / SyncUnlocks / a new profile never grant one; owned only when stored; not sold.
	  * Keys: TitleId on combatant records and on Players.
	Schema v7 itself (EquippedTitle migration, reconcile, validate, view): Data/Migrations and Data/ProfileSchema.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig)
local Services = ServerScriptService.Server.Services
local Arsenal = require(Services.InventoryService.Arsenal)
local Ownership = require(Services.InventoryService.Ownership)
local ProfileSchema = require(Services.DataService.ProfileSchema)
local Support = require(script.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

-- CONTRACT.md §2, in plan order: { Id, DisplayName, Rarity }.
local EXPECTED: { { string } } = {
	{ "FreshInk", "Fresh Ink", "Common" },
	{ "BubblegumPop", "Bubblegum Pop", "Rare" },
	{ "FrostGlint", "Frost Glint", "Rare" },
	{ "TidalWave", "Tidal Wave", "Epic" },
	{ "ToxicOoze", "Toxic Ooze", "Epic" },
	{ "Inferno", "Inferno", "Epic" },
	{ "GoldVolt", "Gold Volt", "Legendary" },
	{ "Glitch", "Glitch", "Legendary" },
	{ "HoloFoil", "Holo Foil", "Legendary" },
	{ "CosmicOrbit", "Cosmic Orbit", "Mythic" },
	{ "NebulaDrift", "Nebula Drift", "Epic" },
	{ "HighRoller", "High Roller", "Legendary" },
	{ "RoyalFireworks", "Royal Fireworks", "Epic" },
	{ "GoldRush", "Gold Rush", "Legendary" },
	{ "FangCrest", "Fang Crest", "Mythic" },
	{ "BloodMoon", "Blood Moon", "Legendary" },
	{ "Eclipse", "Eclipse", "Mythic" },
	{ "Hexfire", "Hexfire", "Epic" },
	{ "VoidShards", "Void Shards", "Legendary" },
	{ "AcidSplat", "Acid Splat", "Rare" },
	{ "SwampGas", "Swamp Gas", "Rare" },
	{ "StormVortex", "Storm Vortex", "Legendary" },
	{ "ShadowAura", "Shadow Aura", "Mythic" },
	{ "Developer", "Developer", "Developer" },
}

local PRICES = { Common = 500, Rare = 1500, Epic = 4500, Legendary = 10000, Mythic = 25000, Developer = 0 }

local function titleIds(): { string }
	local ids: { string } = {}
	for _, entry in TitleConfig.List do
		table.insert(ids, entry.Id)
	end
	return ids
end

return function(t: TestKit.Context)
	t.describe("TitleConfig", function()
		t.it("lists the 24 titles in plan order with their names and rarities (CONTRACT §2)", function()
			t.expect(#TitleConfig.List).toBe(24)
			for index, row in EXPECTED do
				local entry = TitleConfig.List[index]
				t.expect(entry.Id).toBe(row[1])
				t.expect(entry.DisplayName).toBe(row[2])
				t.expect(entry.Rarity).toBe(row[3])
				t.expect(entry.SortOrder).toBe(index)
				t.expect(TitleConfig.ById[entry.Id]).toBe(entry)
			end
			local count = 0
			for _ in TitleConfig.ById do
				count += 1
			end
			t.expect(count).toBe(24)
		end)

		t.it("puts 10 standard titles in Set 1, 13 showcase titles in Set 2, and Developer (standard, dev only) last", function()
			local sets: { [number]: number } = {}
			for index, entry in TitleConfig.List do
				sets[entry.Set] = (sets[entry.Set] or 0) + 1
				local expectedClass = if entry.Set == 2 then "Showcase" else "Standard"
				t.expect(entry.SizeClass).toBe(expectedClass)
				t.expect(entry.DevOnly).toBe(entry.Id == "Developer")
				if index <= 10 then
					t.expect(entry.Set).toBe(1)
				elseif index <= 23 then
					t.expect(entry.Set).toBe(2)
				end
			end
			t.expect(sets[1]).toBe(11) -- Set 1 + Developer
			t.expect(sets[2]).toBe(13)
			t.expect(TitleConfig.List[24].Id).toBe(TitleConfig.DeveloperId)
			t.expect(TitleConfig.DeveloperId).toBe("Developer")
			t.expect(TitleConfig.None).toBe("")
			t.expect(TitleConfig.Slot).toBe("Title")
		end)

		t.it("prices every title by rarity (placeholders, D6); Developer is never sold", function()
			for _, entry in TitleConfig.List do
				t.expect(entry.Price).toBe((PRICES :: any)[entry.Rarity])
			end
			t.expect(TitleConfig.ById.Developer.Price).toBe(0)
		end)

		t.it("IsTitle knows every id and nothing else", function()
			for _, id in titleIds() do
				t.expect(TitleConfig.IsTitle(id)).toBe(true)
			end
			for _, value in { "", "none", "frostglint", "TentacleHair", "InkAK", 5, {} } :: { any } do
				t.expect(TitleConfig.IsTitle(value)).toBe(false)
			end
			t.expect(TitleConfig.IsTitle(nil)).toBe(false)
		end)

		t.it("is frozen and holds ids that fit the catalog", function()
			t.expect(function()
				(TitleConfig.ById :: any).Hack = {}
			end).toThrow()
			t.expect(function()
				(TitleConfig.List[1] :: any).Price = 0
			end).toThrow()
			for _, id in titleIds() do
				t.expect(#id <= ItemCatalog.MaxIdLength).toBe(true)
				t.expect(string.match(id, "^[%a%d]+$")).toBe(id)
			end
		end)
	end)

	t.describe("ItemCatalog title cosmetics", function()
		t.it("makes every title a hidden Cosmetic with Slot Title, granted only (never start-owned)", function()
			local sortOrders: { [number]: boolean } = {}
			for _, entry in TitleConfig.List do
				local item = ItemCatalog.Items[entry.Id]
				t.expect(item).never.toBeNil()
				t.expect(item.Kind).toBe("Cosmetic")
				t.expect(item.Slot).toBe("Title")
				t.expect(item.DisplayName).toBe(entry.DisplayName)
				t.expect(item.Hidden).toBe(true)
				t.expect(item.StartOwned).toBe(false)
				-- the shop's placeholder price; a never-sold title (Developer) is never priced 0 (the legacy free rule)
				t.expect(item.Price > 0).toBe(true)
				if entry.Price > 0 then
					t.expect(item.Price).toBe(entry.Price)
				else
					t.expect(item.Price >= ProgressionConfig.CurrencyMax).toBe(true)
				end
				t.expect(item.UnlockLevel).toBe(1)
				t.expect(item.Arsenal).toBeNil()
				t.expect(item.DevOnly == true).toBe(entry.DevOnly)
				t.expect(sortOrders[item.SortOrder]).toBeNil()
				sortOrders[item.SortOrder] = true
			end
			t.expect(ItemCatalog.Items.Developer.DevOnly).toBe(true)
		end)

		t.it("keeps the shop, the catalog keys, the loadouts and the old cosmetics as they were", function()
			for _, entry in TitleConfig.List do
				t.expect(table.find(ItemCatalog.ShopKeys(), entry.Id)).toBeNil()
				t.expect(table.find(ItemCatalog.CatalogKeys(), entry.Id)).toBeNil()
				t.expect(table.find(ItemCatalog.Arsenal, entry.Id)).toBeNil()
				t.expect(ItemCatalog.SlotOf(entry.Id)).toBeNil()
				t.expect(ItemCatalog.ValueOf(entry.Id)).toBe(0)
			end
			local others = 0
			for _, item in ItemCatalog.Items do
				if item.Kind == "Cosmetic" and item.Slot ~= "Title" then
					others += 1
					t.expect(item.DevOnly).toBeNil()
					t.expect(item.SortOrder < 100).toBe(true)
				end
			end
			t.expect(others).toBe(8)
		end)
	end)

	t.describe("ownership (InventoryService/Ownership)", function()
		local MAX = ProgressionConfig.Level.Max

		t.it("never auto-unlocks a title, even the Price-0 Developer title at the max level", function()
			for _, entry in TitleConfig.List do
				local item = ItemCatalog.Items[entry.Id]
				t.expect(Ownership.isTitle(item)).toBe(true)
				t.expect(Ownership.isAutoUnlocked(item, MAX)).toBe(false)
				t.expect(Ownership.owns({ Level = MAX, OwnedWeapons = {}, OwnedCosmetics = {} }, entry.Id)).toBe(false)
			end
			-- the old cosmetics keep their rules
			t.expect(Ownership.isTitle(ItemCatalog.Items.TentacleHair)).toBe(false)
			t.expect(Ownership.isAutoUnlocked(ItemCatalog.Items.SurfWetsuit, 8)).toBe(true)
			t.expect(Ownership.isAutoUnlocked(ItemCatalog.Items.BucketHat, MAX)).toBe(false)
		end)

		t.it("owns a title only when it is stored in OwnedCosmetics", function()
			local owner = { Level = 1, OwnedWeapons = {}, OwnedCosmetics = { "GoldVolt", "Developer" } }
			t.expect(Ownership.owns(owner, "GoldVolt")).toBe(true)
			t.expect(Ownership.owns(owner, "Developer")).toBe(true)
			t.expect(Ownership.owns(owner, "FrostGlint")).toBe(false)
		end)

		t.it("InventoryService:Owns (Arsenal.owns, the legacy cosmetic rule) agrees: stored titles only, at any level", function()
			for _, level in { 1, MAX } do
				local empty = { Level = level, OwnedCosmetics = {}, Inventory = { Items = {}, NextId = 1 } }
				local owner = { Level = level, OwnedCosmetics = { "Developer", "Eclipse" }, Inventory = { Items = {}, NextId = 1 } }
				for _, entry in TitleConfig.List do
					t.expect(Arsenal.owns(empty, entry.Id)).toBe(false)
					t.expect(Arsenal.owns(owner, entry.Id)).toBe(entry.Id == "Developer" or entry.Id == "Eclipse")
					t.expect(Ownership.owns({ Level = level, OwnedWeapons = {}, OwnedCosmetics = owner.OwnedCosmetics }, entry.Id)).toBe(
						Arsenal.owns(owner, entry.Id)
					)
				end
			end
		end)

		t.it("pendingUnlocks / applyUnlocks never list or grant a title at any level", function()
			for _, level in { 1, 8, 50, MAX } do
				local profile = { Level = level, OwnedWeapons = {}, OwnedCosmetics = {} }
				local pending = Ownership.pendingUnlocks(profile)
				for _, id in pending do
					t.expect(TitleConfig.IsTitle(id)).toBe(false)
				end
				local granted = Ownership.applyUnlocks(profile)
				t.expect(granted).toEqual(pending)
				for _, id in profile.OwnedCosmetics do
					t.expect(TitleConfig.IsTitle(id)).toBe(false)
				end
			end
		end)

		t.it("refuses to sell a title (not sold yet, D6)", function()
			for _, id in { "FreshInk", "CosmicOrbit", "Developer" } do
				local profile = { Level = MAX, OwnedWeapons = {}, OwnedCosmetics = {}, Currency = 1000000 }
				t.expect(select(2, Ownership.purchase(profile, id))).toBe("NotForSale")
				t.expect(profile.Currency).toBe(1000000)
				t.expect(profile.OwnedCosmetics).toEqual({})
			end
		end)

		t.it("a new profile owns no title, and SyncUnlocks at the max level grants none", function()
			local fresh = ProfileSchema.new(1700000000)
			for _, id in fresh.OwnedCosmetics do
				t.expect(TitleConfig.IsTitle(id)).toBe(false)
			end
			t.expect(fresh.EquippedTitle).toBe("")
			local env = Support.inventory()
			local player = Support.join(env, 501)
			Support.set(env.Server, player, { Level = MAX })
			local granted = env.Inventory:SyncUnlocks(player)
			for _, id in granted do
				t.expect(TitleConfig.IsTitle(id)).toBe(false)
			end
			local data = env.Server.Manager:GetData(player :: any) :: any
			for _, id in data.OwnedCosmetics do
				t.expect(TitleConfig.IsTitle(id)).toBe(false)
			end
			t.expect(data.EquippedTitle).toBe("")
		end)
	end)

	t.describe("Keys", function()
		t.it("adds TitleId to the combatant records and to Players", function()
			t.expect(Keys.CombatantAttributes.TitleId).toBe("TitleId")
			t.expect(Keys.PlayerAttributes.TitleId).toBe("TitleId")
		end)
	end)
end
