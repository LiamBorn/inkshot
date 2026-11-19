--!strict
--[[
	Inventory/InventoryModelPages (2026-11-11, FinalInventory pages build, inv2-data; reference/final_inventory_v2/build/
	CONTRACT.md §4.3, PLAN.md D2-D5, D16, D17): the "Pages" section of InventoryController.InventoryModel, pure, Edit mode.
	  * D4 rarities (crates / consumables, skins from the catalog, titles with Mythic and Developer on Legendary) and the
	    five colours by rarity;
	  * pagesCards: D3 order (crates by value with NEW first, consumables, skins newest first, titles best first), keys,
	    kinds, counts, names, subtitles, Equipped, New (state.New / Seen keys), unknown ids skipped, broken state tolerated;
	  * pagesSplit of 0 / 1 / 15 / 16 / 80 / 81 cards (and the tablet / phone page sizes), pagesFind, pagesRarityLine.
	Record: reference/final_inventory_v2/build/data/CHANGES.md.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InventoryModel = require(Controllers.InventoryController.InventoryModel) :: any
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog) :: any
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig) :: any

local NOW = 1700000000
local DOT = " \u{00B7} "

local function keys(cards: { any }): { string }
	local out = {}
	for _, card in cards do
		table.insert(out, card.Key)
	end
	return out
end

local function find(cards: { any }, key: string): any
	for _, card in cards do
		if card.Key == key then
			return card
		end
	end
	return nil
end

-- A State as InventoryController.Flow.buildState makes it (the pages' fields included).
local function state(fields: { [string]: any }?): any
	local s: any = {
		Crates = {},
		Consumables = {},
		Boosts = {},
		Now = NOW,
		Coins = 0,
		Gems = 0,
		OwnedSkins = {},
		New = {},
		Busy = false,
		Skins = {},
		SkinByGun = {},
		Titles = {},
		EquippedTitle = nil,
		Seen = {},
	}
	for key, value in (fields or {}) :: any do
		s[key] = value
	end
	return s
end

-- Skins as Flow keeps them: { [SkinId] = { SkinId, ItemId, Instance } }, acquired in list order (the last is the newest).
local function skinsInOrder(ids: { string }): { [string]: any }
	local out = {}
	for index, skinId in ids do
		out[skinId] = { SkinId = skinId, ItemId = ItemCatalog.Skins[skinId].ItemId, Instance = 100 + index }
	end
	return out
end

local function setOf(ids: { string }): { [string]: boolean }
	local out = {}
	for _, id in ids do
		out[id] = true
	end
	return out
end

-- Every ownable thing: the 4 crates, 3 consumables, 50 skins, 23 titles (+ Developer for a developer).
local function everything(developer: boolean): any
	local skins = {}
	local index = 0
	for skinId, skin in ItemCatalog.Skins do
		index += 1
		skins[skinId] = { SkinId = skinId, ItemId = skin.ItemId, Instance = index }
	end
	local titles = {}
	for _, entry in TitleConfig.List do
		if not entry.DevOnly or developer then
			titles[entry.Id] = true
		end
	end
	return state({
		Crates = { StreetPaint = 1, NeonArcade = 3, CosmicVault = 12, KoiCrate = 7 },
		Consumables = { XpBoost = 2, CoinBoost = 5, QuestReroll = 1 },
		Skins = skins,
		Titles = titles,
	})
end

return function(t: TestKit.Context)
	t.describe("InventoryModel Pages", function()
		t.it("gives the stacks their D4 rarity and keys the five colours by rarity", function()
			t.expect(InventoryModel.PagesRarity.StreetPaint).toBe("Common")
			t.expect(InventoryModel.PagesRarity.NeonArcade).toBe("Uncommon")
			t.expect(InventoryModel.PagesRarity.CosmicVault).toBe("Epic")
			t.expect(InventoryModel.PagesRarity.KoiCrate).toBe("Legendary")
			for _, id in { "XpBoost", "CoinBoost", "QuestReroll" } do
				t.expect(InventoryModel.PagesRarity[id]).toBe("Rare")
			end
			t.expect(InventoryModel.RarityColors.Common).toBe(InventoryModel.FinalColors.Grey)
			t.expect(InventoryModel.RarityColors.Uncommon).toBe(InventoryModel.FinalColors.Green)
			t.expect(InventoryModel.RarityColors.Rare).toBe(InventoryModel.FinalColors.Blue)
			t.expect(InventoryModel.RarityColors.Epic).toBe(InventoryModel.FinalColors.Purple)
			t.expect(InventoryModel.RarityColors.Legendary).toBe(InventoryModel.FinalColors.Orange)
			t.expect(InventoryModel.RarityColors.Legendary.Face).toEqual(Color3.fromHex("#F58F01"))
			t.expect(InventoryModel.PagesCardRarities).toEqual({ "Common", "Uncommon", "Rare", "Epic", "Legendary" })
			-- every catalog skin and every title lands on one of the five cards
			for _, card in InventoryModel.pagesCards(everything(true)) do
				t.expect(InventoryModel.RarityColors[card.Rarity]).never.toBeNil()
			end
			-- the Final look's section is untouched
			t.expect(InventoryModel.finalColor("KoiCrate").Name).toBe("Orange")
		end)

		t.it("orders the cards as D3: crates (NEW first, then by value), consumables, skins newest first, titles best first", function()
			local s = state({
				Crates = { StreetPaint = 1, NeonArcade = 3, CosmicVault = 12, KoiCrate = 7 },
				Consumables = { XpBoost = 2, CoinBoost = 5, QuestReroll = 1 },
				Skins = skinsInOrder({ "InkAK_Wildstyle", "InkBurstRifle_DragonGate", "InkShotgun_BubbleLetters" }),
				Titles = setOf({ "FreshInk", "GoldVolt", "CosmicOrbit", "TidalWave", "BubblegumPop", "Glitch" }),
			})
			t.expect(keys(InventoryModel.pagesCards(s))).toEqual({
				"Crate:CosmicVault",
				"Crate:KoiCrate",
				"Crate:NeonArcade",
				"Crate:StreetPaint",
				"Use:XpBoost",
				"Use:CoinBoost",
				"Use:QuestReroll",
				"Skin:InkShotgun_BubbleLetters", -- the newest copy
				"Skin:InkBurstRifle_DragonGate",
				"Skin:InkAK_Wildstyle",
				"Title:CosmicOrbit", -- Mythic
				"Title:GoldVolt", -- Legendary, plan order 7
				"Title:Glitch", -- Legendary, plan order 8
				"Title:TidalWave", -- Epic
				"Title:BubblegumPop", -- Rare
				"Title:FreshInk", -- Common
			})
			-- a NEW crate leads the crates (as the Final look's items())
			s.New = { StreetPaint = true }
			local cards = InventoryModel.pagesCards(s)
			t.expect(cards[1].Key).toBe("Crate:StreetPaint")
			t.expect(cards[1].New).toBe(true)
			t.expect(cards[2].New).toBe(false)
		end)

		t.it("orders skins by AcquiredAt when every skin has one (the FakeData form), else by the copies' instance numbers", function()
			local timed = state({
				Skins = {
					InkAK_Wildstyle = { SkinId = "InkAK_Wildstyle", ItemId = "InkAK", AcquiredAt = 300, Instance = 1 },
					InkAK_Chalk = { SkinId = "InkAK_Chalk", ItemId = "InkAK", AcquiredAt = 100, Instance = 3 },
					InkSniper_Tide = { SkinId = "InkSniper_Tide", ItemId = "InkSniper", AcquiredAt = 200, Instance = 2 },
				},
			})
			t.expect(keys(InventoryModel.pagesCards(timed))).toEqual({ "Skin:InkAK_Wildstyle", "Skin:InkSniper_Tide", "Skin:InkAK_Chalk" })
			timed.Skins.InkSniper_Tide.AcquiredAt = nil -- one without a time: the instance numbers decide
			t.expect(keys(InventoryModel.pagesCards(timed))).toEqual({ "Skin:InkAK_Chalk", "Skin:InkSniper_Tide", "Skin:InkAK_Wildstyle" })
			-- no numbers at all: by id, never an error
			local bare = state({ Skins = { InkSniper_Tide = true, InkAK_Chalk = true } })
			t.expect(keys(InventoryModel.pagesCards(bare))).toEqual({ "Skin:InkAK_Chalk", "Skin:InkSniper_Tide" })
		end)

		t.it("fills every card: key, kind, id, count, rarity, name, subtitle, icon and the skin's gun", function()
			local s = state({
				Crates = { KoiCrate = 7 },
				Consumables = { XpBoost = 2, QuestReroll = 1 },
				Skins = skinsInOrder({ "InkBurstRifle_DragonGate" }),
				Titles = setOf({ "CosmicOrbit", "Developer", "FreshInk" }),
			})
			local cards = InventoryModel.pagesCards(s)
			local koi = find(cards, "Crate:KoiCrate")
			t.expect(koi.Kind).toBe("Crate")
			t.expect(koi.Id).toBe("KoiCrate")
			t.expect(koi.Count).toBe(7)
			t.expect(koi.Rarity).toBe("Legendary")
			t.expect(koi.Subtitle).toBe("Weapon Skin Crate")
			t.expect(koi.Icon).toBe(InventoryModel.CrateIcons.KoiCrate)
			t.expect(koi.SeenKey).toBeNil()
			local xp = find(cards, "Use:XpBoost")
			t.expect(xp.Kind).toBe("Use")
			t.expect(xp.Count).toBe(2)
			t.expect(xp.Rarity).toBe("Rare")
			t.expect(xp.Subtitle).toBe("Doubles XP for 30 min")
			t.expect(type(xp.Icon)).toBe("string")
			t.expect(find(cards, "Use:QuestReroll").Subtitle).toBe("Swaps a weekly quest")
			local skin = find(cards, "Skin:InkBurstRifle_DragonGate")
			t.expect(skin.Kind).toBe("Skin")
			t.expect(skin.Id).toBe("InkBurstRifle_DragonGate")
			t.expect(skin.SkinId).toBe("InkBurstRifle_DragonGate")
			t.expect(skin.ItemId).toBe("InkBurstRifle")
			t.expect(skin.GunName).toBe(ItemCatalog.Items.InkBurstRifle.DisplayName)
			t.expect(skin.Count).toBe(1)
			t.expect(skin.Name).toBe("Dragon Gate")
			t.expect(skin.Rarity).toBe("Legendary")
			t.expect(skin.RarityText).toBe("Legendary")
			t.expect(skin.Subtitle).toBe(ItemCatalog.Items.InkBurstRifle.DisplayName .. " skin")
			t.expect(skin.SeenKey).toBe("Skin:InkBurstRifle_DragonGate")
			t.expect(skin.Icon).toBeNil()
			local mythic = find(cards, "Title:CosmicOrbit")
			t.expect(mythic.Kind).toBe("Title")
			t.expect(mythic.Rarity).toBe("Legendary") -- no Mythic card yet (D4)
			t.expect(mythic.RarityText).toBe("Mythic")
			t.expect(mythic.Name).toBe("Cosmic Orbit")
			t.expect(mythic.Subtitle).toBe("Title")
			t.expect(mythic.Count).toBe(1)
			t.expect(mythic.SeenKey).toBe("Title:CosmicOrbit")
			local developer = find(cards, "Title:Developer")
			t.expect(developer.Rarity).toBe("Legendary")
			t.expect(developer.RarityText).toBe("Developer")
			t.expect(cards[#cards - 2].Key).toBe("Title:Developer") -- the best rarity first
			local common = find(cards, "Title:FreshInk")
			t.expect(common.Rarity).toBe("Common")
		end)

		t.it("flags the skin worn on its gun and the worn title as Equipped (subtitle 'Equipped')", function()
			local s = state({
				Skins = skinsInOrder({ "InkAK_Wildstyle", "InkAK_Chalk", "InkBurstRifle_ThrowUp" }),
				SkinByGun = { InkAK = "InkAK_Wildstyle", InkBurstRifle = "InkBurstRifle_ThrowUp" },
				Titles = setOf({ "GoldVolt", "TidalWave" }),
				EquippedTitle = "TidalWave",
			})
			local cards = InventoryModel.pagesCards(s)
			t.expect(find(cards, "Skin:InkAK_Wildstyle").Equipped).toBe(true)
			t.expect(find(cards, "Skin:InkAK_Wildstyle").Subtitle).toBe("Equipped")
			t.expect(find(cards, "Skin:InkBurstRifle_ThrowUp").Equipped).toBe(true)
			t.expect(find(cards, "Skin:InkAK_Chalk").Equipped).toBe(false)
			t.expect(find(cards, "Skin:InkAK_Chalk").Subtitle).toBe(ItemCatalog.Items.InkAK.DisplayName .. " skin")
			t.expect(find(cards, "Title:TidalWave").Equipped).toBe(true)
			t.expect(find(cards, "Title:TidalWave").Subtitle).toBe("Equipped")
			t.expect(find(cards, "Title:GoldVolt").Equipped).toBe(false)
			t.expect(find(cards, "Title:GoldVolt").Subtitle).toBe("Title")
		end)

		t.it("marks skins and titles NEW until their Seen key is in state.Seen; stacks follow state.New", function()
			local s = state({
				Crates = { KoiCrate = 1 },
				New = { KoiCrate = true },
				Skins = skinsInOrder({ "InkAK_Wildstyle", "InkAK_Chalk" }),
				Titles = setOf({ "GoldVolt", "FreshInk" }),
				Seen = { ["Skin:InkAK_Wildstyle"] = true, ["Title:GoldVolt"] = true, ["Passive:InkAK.QuickMag"] = true },
			})
			local cards = InventoryModel.pagesCards(s)
			t.expect(find(cards, "Crate:KoiCrate").New).toBe(true)
			t.expect(find(cards, "Skin:InkAK_Wildstyle").New).toBe(false)
			t.expect(find(cards, "Skin:InkAK_Chalk").New).toBe(true)
			t.expect(find(cards, "Title:GoldVolt").New).toBe(false)
			t.expect(find(cards, "Title:FreshInk").New).toBe(true)
		end)

		t.it("keeps a running boost's card at x0, as the Final look does", function()
			local cards = InventoryModel.pagesCards(state({ Boosts = { Xp = NOW + 600 } }))
			t.expect(keys(cards)).toEqual({ "Use:XpBoost" })
			t.expect(cards[1].Count).toBe(0)
		end)

		t.it("skips unknown ids and tolerates a broken state without errors", function()
			local cards = InventoryModel.pagesCards(state({
				Crates = { QaNoSuchCrate = 3, StreetPaint = 1 },
				Consumables = { QaNoSuchItem = 2 },
				Skins = { QaNoSuchSkin = { SkinId = "QaNoSuchSkin" }, InkAK_Chalk = { SkinId = "InkAK_Chalk", Instance = "x" } },
				Titles = { QaNoSuchTitle = true, FreshInk = false, GoldVolt = true },
				SkinByGun = "broken",
				Seen = 7,
			}))
			t.expect(keys(cards)).toEqual({ "Crate:StreetPaint", "Skin:InkAK_Chalk", "Title:GoldVolt" })
			t.expect(InventoryModel.pagesCards(nil)).toEqual({})
			t.expect(InventoryModel.pagesCards({})).toEqual({})
			t.expect(InventoryModel.pagesCards(state({ Skins = "broken", Titles = 5 }))).toEqual({})
		end)

		t.it("splits 0 / 1 / 15 / 16 / 80 / 81 cards into pages of 15, and of 10 (tablet) and 5 (phone)", function()
			local function cardsOf(n: number): { any }
				local list = {}
				for index = 1, n do
					table.insert(list, { Key = "Crate:K" .. index })
				end
				return list
			end
			local function sizes(pages: { { any } }): { number }
				local out = {}
				for _, page in pages do
					table.insert(out, #page)
				end
				return out
			end
			t.expect(sizes(InventoryModel.pagesSplit(cardsOf(0), 15))).toEqual({ 0 }) -- page 1/1, the Empty state
			t.expect(sizes(InventoryModel.pagesSplit(cardsOf(1), 15))).toEqual({ 1 })
			t.expect(sizes(InventoryModel.pagesSplit(cardsOf(15), 15))).toEqual({ 15 })
			t.expect(sizes(InventoryModel.pagesSplit(cardsOf(16), 15))).toEqual({ 15, 1 })
			t.expect(sizes(InventoryModel.pagesSplit(cardsOf(80), 15))).toEqual({ 15, 15, 15, 15, 15, 5 })
			t.expect(sizes(InventoryModel.pagesSplit(cardsOf(81), 15))).toEqual({ 15, 15, 15, 15, 15, 6 })
			t.expect(#InventoryModel.pagesSplit(cardsOf(80), 10)).toBe(8)
			t.expect(#InventoryModel.pagesSplit(cardsOf(80), 5)).toBe(16)
			-- order is kept across pages
			local pages = InventoryModel.pagesSplit(cardsOf(16), 15)
			t.expect(pages[1][1].Key).toBe("Crate:K1")
			t.expect(pages[2][1].Key).toBe("Crate:K16")
			-- a missing / broken page size = 15
			t.expect(sizes(InventoryModel.pagesSplit(cardsOf(16), nil))).toEqual({ 15, 1 })
			t.expect(sizes(InventoryModel.pagesSplit(cardsOf(16), 0 / 0))).toEqual({ 15, 1 })
			t.expect(sizes(InventoryModel.pagesSplit(cardsOf(3), 0))).toEqual({ 1, 1, 1 })
		end)

		t.it("a maxed profile lists every stack, skin and title once (80 = 6 PC pages on 11-11); a developer's one more", function()
			local skinCount, titleCount = 0, 0
			for _ in ItemCatalog.Skins do
				skinCount += 1
			end
			for _, entry in TitleConfig.List do
				if not entry.DevOnly then
					titleCount += 1
				end
			end
			local cards = InventoryModel.pagesCards(everything(false))
			t.expect(#cards).toBe(7 + skinCount + titleCount) -- 4 crates + 3 consumables + 50 skins + 23 titles = 80 today
			local pages = InventoryModel.pagesSplit(cards, 15)
			t.expect(#pages).toBe(math.ceil(#cards / 15))
			local unique = {}
			for _, card in cards do
				t.expect(unique[card.Key]).toBeNil()
				unique[card.Key] = true
				t.expect(card.Kind == "Crate" or card.Kind == "Use" or card.Kind == "Skin" or card.Kind == "Title").toBe(true)
				t.expect(type(card.Name) == "string" and card.Name ~= "").toBe(true)
				t.expect(type(card.Subtitle) == "string" and card.Subtitle ~= "").toBe(true)
			end
			local dev = InventoryModel.pagesCards(everything(true))
			t.expect(#dev).toBe(#cards + 1)
			t.expect(dev[#dev - titleCount].Key).toBe("Title:Developer") -- the first title: the best rarity
		end)

		t.it("finds a card by key and writes the pop-up's rarity line", function()
			local s = state({
				Crates = { KoiCrate = 2 },
				Skins = skinsInOrder({ "InkBurstRifle_DragonGate" }),
				Titles = setOf({ "CosmicOrbit" }),
			})
			local cards = InventoryModel.pagesCards(s)
			local index, card = InventoryModel.pagesFind(cards, "Skin:InkBurstRifle_DragonGate")
			t.expect(index).toBe(2)
			t.expect(card.Id).toBe("InkBurstRifle_DragonGate")
			t.expect((InventoryModel.pagesFind(cards, "Skin:Nope"))).toBeNil()
			t.expect(InventoryModel.pagesRarityLine(card)).toBe("Legendary" .. DOT .. ItemCatalog.Items.InkBurstRifle.DisplayName)
			t.expect(InventoryModel.pagesRarityLine(find(cards, "Title:CosmicOrbit"))).toBe("Mythic" .. DOT .. "Title")
			t.expect(InventoryModel.pagesRarityLine(find(cards, "Crate:KoiCrate"))).toBe("Legendary" .. DOT .. "Weapon Skin Crate")
			t.expect(InventoryModel.pagesRarityLine(nil)).toBe("")
			t.expect(InventoryModel.pagesKey("Crate", "KoiCrate")).toBe("Crate:KoiCrate")
			t.expect(InventoryModel.pagesKey("Use", "XpBoost")).toBe("Use:XpBoost")
			t.expect(InventoryModel.pagesKey("Skin", "InkAK_Chalk")).toBe("Skin:InkAK_Chalk")
			t.expect(InventoryModel.pagesKey("Title", "GoldVolt")).toBe("Title:GoldVolt")
		end)
	end)
end
