--!strict
-- Data/ItemRarity (2026-10-17, LoadoutSelect build, session ls-rarity; reference/loadout_select/PLAN.md §6, D5 A / D6 A,
-- build/rarity/CHANGES.md): Shared/Config/ItemRarity and the ItemCatalog Rarity field it reads. Every arsenal weapon and
-- special names a valid tier; of() reads the field (a skin id: the skin's own), then the coin-price rule, then Common;
-- the price steps; Tiers; the user's Figma name / bar gradients (three stops; the live match HUD's WeaponName gradients
-- when it has them) and one ink per tier; the three readers (EquipViewV2.Tiers, LoadoutModel.Tiers / tierOf,
-- GameplayHUDNew.tierOf) give ItemRarity's tier. The tiers themselves are the user's to set (ItemCatalog's RARITY
-- table), so no item is pinned to a tier here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Config = ReplicatedStorage.Shared.Config
local ItemCatalog = require(Config.ItemCatalog)
local ItemRarity = require(Config.ItemRarity) :: any
local Rarity = require(Config.Rarity)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers

local CATALOG: { [string]: any } = ItemCatalog.Items :: any
local SKINS: { [string]: any } = (ItemCatalog :: any).Skins
local ARSENAL: { string } = (ItemCatalog :: any).Arsenal
local TIERS = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

-- The user's Figma Rarities stack (Splatoon UI › InkShot › LoadoutSelect 1015:297): bright, deep, bright.
local FIGMA: { [string]: string } = {
	Common = "0 FFFFFF | 0.5 9C9C9C | 1 E0E0E0",
	Uncommon = "0 70FF91 | 0.5 00BC2C | 1 70FF91",
	Rare = "0 6EFFF3 | 0.5 0095FF | 1 6EFFF3",
	Epic = "0 FF00EE | 0.5 9900FF | 1 FF00EE",
	Legendary = "0 FFEA00 | 0.5 FF8000 | 1 FFEA00",
}
local COMMON_BAR = "0 FFFFFF | 0.5 9C9C9C | 1 FFFFFF" -- the bar under a Common name: white ends

-- The arsenal weapons (shop order), then the specials (by id).
local function rated(): { string }
	local list: { string } = {}
	for _, id in ARSENAL do
		table.insert(list, id)
	end
	local specials: { string } = {}
	for id, item in CATALOG do
		if item.Kind == "Special" then
			table.insert(specials, id)
		end
	end
	table.sort(specials)
	for _, id in specials do
		table.insert(list, id)
	end
	return list
end

-- "0 FFFFFF | 0.5 9C9C9C | 1 E0E0E0"
local function stops(sequence: any): string
	if typeof(sequence) ~= "ColorSequence" then
		return tostring(sequence)
	end
	local parts: { string } = {}
	for _, key in (sequence :: ColorSequence).Keypoints do
		table.insert(parts, string.format("%g %s", key.Time, string.upper(key.Value:ToHex())))
	end
	return table.concat(parts, " | ")
end

local function load(module: Instance?): any
	if module == nil then
		return nil
	end
	local ok, value = pcall(require, module :: any)
	return if ok then value else nil
end

return function(t: TestKit.Context)
	t.describe("the ItemCatalog Rarity field", function()
		t.it("every arsenal weapon and every special names one of the five tiers", function()
			local list = rated()
			t.expect(#ARSENAL > 0).toBe(true)
			t.expect(#list > #ARSENAL).toBe(true) -- the specials
			local bad: { string } = {}
			for _, id in list do
				local item = CATALOG[id]
				if item == nil or table.find(TIERS, item.Rarity) == nil then
					table.insert(bad, id .. " = " .. tostring(if item ~= nil then item.Rarity else "no item"))
				end
			end
			t.expect(table.concat(bad, ", ")).toBe("")
		end)
	end)

	t.describe("ItemRarity", function()
		t.it("Order: the five tiers, Common first (the same ids as the skins' Rarity.Order)", function()
			t.expect(ItemRarity.Order).toEqual(TIERS)
			t.expect(Rarity.Order).toEqual(TIERS)
			t.expect(table.isfrozen(ItemRarity.Order)).toBe(true)
		end)

		t.it("of(): the ItemCatalog Rarity field of every arsenal weapon and special", function()
			for _, id in rated() do
				t.expect(ItemRarity.of(id)).toBe(CATALOG[id].Rarity)
			end
		end)

		t.it("of(): nil, empty, unknown and client-only ids (Random, the SOON abilities) are Common", function()
			t.expect(ItemRarity.of(nil)).toBe("Common")
			for _, id in { "", "NoSuchGun", "Random", "Soon1", "Soon2", "RainCloud" } do
				t.expect(ItemRarity.of(id)).toBe("Common")
			end
			t.expect(ItemRarity.of(42 :: any)).toBe("Common")
		end)

		t.it("of(): a catalog skin id gives the skin's own Rarity (D6 A: skins keep theirs)", function()
			for id, skin in SKINS do
				local expected = if table.find(TIERS, skin.Rarity) ~= nil then skin.Rarity else "Common"
				t.expect(ItemRarity.of(id)).toBe(expected)
			end
		end)

		t.it("ofItem(): the field, else the arsenal coin price's tier, else Common; a misspelt field falls back", function()
			t.expect(ItemRarity.ofItem({ Rarity = "Epic", Arsenal = { Price = 0 } })).toBe("Epic")
			t.expect(ItemRarity.ofItem({ Rarity = "Legendary" })).toBe("Legendary")
			t.expect(ItemRarity.ofItem({ Arsenal = { Price = 0 } })).toBe("Common")
			t.expect(ItemRarity.ofItem({ Arsenal = { Price = 1500 } })).toBe("Uncommon")
			t.expect(ItemRarity.ofItem({ Arsenal = { Price = 2500 } })).toBe("Rare")
			t.expect(ItemRarity.ofItem({ Arsenal = { Price = 3000 } })).toBe("Epic")
			t.expect(ItemRarity.ofItem({ Arsenal = { Price = 9000 } })).toBe("Legendary")
			t.expect(ItemRarity.ofItem({ Rarity = "Legandary", Arsenal = { Price = 2000 } })).toBe("Rare")
			t.expect(ItemRarity.ofItem({ Rarity = "epic" })).toBe("Common")
			t.expect(ItemRarity.ofItem({ Kind = "Special" })).toBe("Common")
			t.expect(ItemRarity.ofItem(nil)).toBe("Common")
		end)

		t.it("byPrice / PriceTiers: free Common, then steps at 1, 2,000, 3,000 and 3,500 coins (Equip v2's price tiers)", function()
			local cases: { { any } } = {
				{ 0, "Common" },
				{ 1, "Uncommon" },
				{ 1500, "Uncommon" },
				{ 1999, "Uncommon" },
				{ 2000, "Rare" },
				{ 2999, "Rare" },
				{ 3000, "Epic" },
				{ 3499, "Epic" },
				{ 3500, "Legendary" },
				{ 99999, "Legendary" },
			}
			for _, case in cases do
				t.expect(ItemRarity.byPrice(case[1])).toBe(case[2])
			end
			local steps: { string } = {}
			for _, step in ItemRarity.PriceTiers do
				table.insert(steps, step.Below .. " " .. step.Tier)
			end
			t.expect(table.concat(steps, ", ")).toBe("1 Common, 2000 Uncommon, 3000 Rare, 3500 Epic")
		end)

		t.it("Tiers: of() for every arsenal weapon and special; nothing else without a Rarity field; frozen", function()
			for _, id in rated() do
				t.expect(ItemRarity.Tiers[id]).toBe(ItemRarity.of(id))
			end
			local bad: { string } = {}
			for id, tier in ItemRarity.Tiers do
				local item = CATALOG[id]
				if item == nil or tier ~= ItemRarity.of(id) or (item.Arsenal == nil and item.Kind ~= "Special" and item.Rarity == nil) then
					table.insert(bad, id)
				end
			end
			t.expect(table.concat(bad, ", ")).toBe("")
			for id, item in CATALOG do
				if item.Hidden and item.Rarity == nil then
					t.expect(ItemRarity.Tiers[id]).toBeNil() -- the retired INKWAVE weapons, titles
				end
			end
			t.expect(table.isfrozen(ItemRarity.Tiers)).toBe(true)
		end)

		t.it("isTier and rank", function()
			for index, tier in TIERS do
				t.expect(ItemRarity.isTier(tier)).toBe(true)
				t.expect(ItemRarity.rank(tier)).toBe(index)
			end
			for _, value in { "epic", "Mythic", "", 3 } :: { any } do
				t.expect(ItemRarity.isTier(value)).toBe(false)
			end
			t.expect(ItemRarity.isTier(nil)).toBe(false)
			t.expect(ItemRarity.rank(nil)).toBe(1)
			t.expect(ItemRarity.rank("Mythic")).toBe(1)
		end)

		t.it("Gradient / BarGradient: three stops at 0, 0.5 and 1 per tier, the user's Figma values; one ink per tier", function()
			for _, tier in TIERS do
				for _, map in { ItemRarity.Gradient, ItemRarity.BarGradient } do
					local sequence = map[tier]
					t.expect(typeof(sequence)).toBe("ColorSequence")
					if typeof(sequence) == "ColorSequence" then
						local keys = sequence.Keypoints
						t.expect(#keys).toBe(3)
						t.expect(keys[1].Time).toBe(0)
						t.expect(keys[2].Time).toBe(0.5)
						t.expect(keys[3].Time).toBe(1)
					end
				end
				t.expect(stops(ItemRarity.Gradient[tier])).toBe(FIGMA[tier])
				t.expect(stops(ItemRarity.BarGradient[tier])).toBe(if tier == "Common" then COMMON_BAR else FIGMA[tier])
				t.expect(typeof(ItemRarity.Color[tier])).toBe("Color3")
			end
		end)

		t.it("the live match HUD's WeaponName name gradients: one three-stop gradient per tier (when the HUD has them)", function()
			-- (2026-11-13, audit clean-up) the HUD's card look (11-07 FinalV3, kept by the 11-09 GameplayShowcase) has its own
			-- name gradients by the user's design, so only the structure is pinned here, not ItemRarity's Figma colours.
			local ui = StarterGui:FindFirstChild("UI")
			local hud = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
			local names = if hud ~= nil then hud:FindFirstChild("WeaponName", true) else nil
			if names == nil then
				return -- another HUD layout: nothing to compare
			end
			for _, tier in TIERS do
				local state = names:FindFirstChild(tier)
				local text = if state ~= nil then state:FindFirstChild("Text") else nil
				local label = if text ~= nil then text:FindFirstChild("Text") else nil
				local gradient = if label ~= nil then label:FindFirstChildOfClass("UIGradient") else nil
				if gradient ~= nil then
					t.expect(tier .. " " .. #gradient.Color.Keypoints).toBe(tier .. " 3")
				end
			end
		end)
	end)

	t.describe("readers", function()
		t.it("EquipViewV2.Tiers, LoadoutModel.Tiers / tierOf and GameplayHUDNew.tierOf give ItemRarity's tier", function()
			local view = load(Controllers.EquipController:FindFirstChild("EquipViewV2"))
			local model = load(Controllers.LobbyController:FindFirstChild("LoadoutModel"))
			local screens = Controllers.UIController.MatchHud:FindFirstChild("Screens")
			local hud = load(if screens ~= nil then screens:FindFirstChild("GameplayHUDNew") else nil)
			t.expect(view).never.toBeNil()
			t.expect(model).never.toBeNil()
			t.expect(hud).never.toBeNil()
			if view == nil or model == nil or hud == nil then
				return
			end
			for _, id in rated() do
				local tier = ItemRarity.of(id)
				t.expect(id .. " " .. tostring(view.Tiers[id])).toBe(id .. " " .. tier)
				t.expect(id .. " " .. tostring(model.Tiers[id])).toBe(id .. " " .. tier)
				t.expect(id .. " " .. model.tierOf(id, {})).toBe(id .. " " .. tier)
				t.expect(id .. " " .. hud.tierOf(id)).toBe(id .. " " .. tier)
			end
			-- the client-only Random tile keeps its tier
			t.expect(view.Tiers.Random).toBe("Common")
			t.expect(model.Tiers.Random).toBe("Common")
		end)
	end)
end
