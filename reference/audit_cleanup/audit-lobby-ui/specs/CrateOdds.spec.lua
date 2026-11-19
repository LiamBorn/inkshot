--!strict
--[[
	Audit/Lobby/CrateOdds (2026-11-12, audit D5 = client_ui_meta#6, the user's decision relayed by the audit lead;
	reference/audit_cleanup/audit-lobby-ui/CHANGES.md): the odds a player sees before opening or buying a crate are the
	roll's own table, CrateConfig.finalOdds (audit-server: one row per skin, Percent 0..100, CrateRoll draws from exactly
	these rows), per skin.
	  The crate pop-up (CONTENTS is back on: InventoryMotion.Pages.Contents): InventoryModel.finalTiers' tier rows fit the
	  pop-up's five rows, their chances add up to 100, each tier's chance is its skins' rows added up and each skin's chance
	  is in the row's skins line ("8.75% each · 1/4 owned").
	  The BUY WITH GEMS confirm: ShopView.confirmOf's tier rows add up to 100, carry each skin's chance and how many skins,
	  and the duplicate refund is CrateConfig.refundOf.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig) :: any
local InventoryModel = require(Controllers.InventoryController.InventoryModel) :: any
local InventoryMotion = require(Controllers.InventoryController.InventoryMotion) :: any
local ShopView = require(Controllers.ShopController.ShopView) :: any

local POPUP_ROWS = 5 -- Popup.List.Row1 .. Row5

-- finalOdds grouped by tier: { [tier] = { Sum, Rows } }
local function byTier(crateId: string): { [string]: any }
	local out: { [string]: any } = {}
	for _, row in CrateConfig.finalOdds(crateId) do
		local g = out[row.Tier]
		if g == nil then
			g = { Sum = 0, Rows = {} }
			out[row.Tier] = g
		end
		g.Sum += row.Percent
		table.insert(g.Rows, row)
	end
	return out
end

local function near(a: number, b: number, eps: number): boolean
	return math.abs(a - b) <= eps
end

return function(t: TestKit.Context)
	if type(CrateConfig.finalOdds) ~= "function" then
		t.skip("CrateOdds (CrateConfig.finalOdds is not in this place yet: audit-server's D5 part)", function() end)
		return
	end

	t.describe("D5: the roll's table itself", function()
		t.it("every crate's finalOdds rows add up to 100", function()
			for _, crate in CrateConfig.List do
				local total = 0
				for _, row in CrateConfig.finalOdds(crate.Id) do
					total += row.Percent
				end
				t.expect(near(total, 100, 1e-6)).toBe(true)
			end
		end)
	end)

	t.describe("D5: the crate pop-up's odds (InventoryModel.finalTiers, CONTENTS on)", function()
		t.it("ships with CONTENTS on (the user's D5 reverses the 11-11 removal)", function()
			t.expect(InventoryMotion.Pages.Contents).toBe(true)
		end)

		t.it("fits the pop-up's five rows and its chances add up to 100 for every crate", function()
			for _, crate in CrateConfig.List do
				local rows = InventoryModel.finalTiers(crate.Id, {})
				t.expect(#rows <= POPUP_ROWS).toBe(true)
				local total = 0
				for _, row in rows do
					total += row.Chance
				end
				t.expect(near(total, 100, 1e-6)).toBe(true)
			end
		end)

		t.it("shows each tier's chance and each skin's chance exactly as the roll's table", function()
			for _, crate in CrateConfig.List do
				local groups = byTier(crate.Id)
				local shown = 0
				for _, row in InventoryModel.finalTiers(crate.Id, {}) do
					local g = groups[row.Tier]
					t.expect(g).never.toBeNil()
					t.expect(near(row.Chance, g.Sum, 1e-9)).toBe(true)
					t.expect(row.Skins).toBe(#g.Rows)
					t.expect(row.Text).toBe(InventoryModel.percentText(g.Sum))
					for _, skinRow in g.Rows do
						t.expect(near(row.Each, skinRow.Percent, 1e-9)).toBe(true)
					end
					if #g.Rows > 1 then
						local each = InventoryModel.percentText(g.Rows[1].Percent) .. " each"
						t.expect(string.find(row.SkinsText, each, 1, true) ~= nil).toBe(true)
					end
					shown += #g.Rows
				end
				t.expect(shown).toBe(#CrateConfig.finalOdds(crate.Id)) -- every skin of the roll is in a shown row
			end
		end)

		t.it("still counts the skins you own per tier", function()
			local crate = CrateConfig.List[1]
			local rows = CrateConfig.finalOdds(crate.Id)
			local owned: { [string]: boolean } = { [rows[1].SkinId] = true }
			local mine = 0
			for _, row in InventoryModel.finalTiers(crate.Id, owned) do
				mine += row.Owned
				if row.Tier == rows[1].Tier then
					t.expect(row.Owned).toBe(1)
					local owned = if row.Skins > 1 then "1/" .. row.Skins .. " owned" else "1 owned"
					t.expect(string.find(row.SkinsText, owned, 1, true) ~= nil).toBe(true)
				end
			end
			t.expect(mine).toBe(1)
		end)
	end)

	t.describe("D5: the BUY WITH GEMS confirm (ShopView.confirmOf)", function()
		t.it("lists every crate's tiers from the roll's table, each skin's chance and the refund", function()
			for _, crate in CrateConfig.List do
				local info = ShopView.confirmOf({ Key = "Offer", Name = crate.Id, Offer = { Kind = "Crate", ItemId = crate.Id, Gems = 600 } }, 900, CrateConfig)
				local groups = byTier(crate.Id)
				local total = 0
				t.expect(type(info.Odds)).toBe("table")
				for _, row in info.Odds do
					total += row.Percent
					local g = nil
					for tier, group in groups do
						if (ShopView.rarityName(tier) or tier) == row.Rarity then
							g = group
						end
					end
					t.expect(g).never.toBeNil()
					t.expect(near(row.Percent, g.Sum, 1e-9)).toBe(true)
					t.expect(row.Skins).toBe(#g.Rows)
					t.expect(near(row.Each, g.Rows[1].Percent, 1e-9)).toBe(true)
				end
				t.expect(near(total, 100, 1e-6)).toBe(true)
				t.expect(info.Refund).toBe(CrateConfig.refundOf(crate.Id))
			end
		end)

		t.it("keeps the roll's order (Common first, as oddsOf)", function()
			local crate = CrateConfig.List[1]
			local info = ShopView.confirmOf({ Key = "Offer", Name = crate.Id, Offer = { Kind = "Crate", ItemId = crate.Id, Gems = 600 } }, 900, CrateConfig)
			local tiers = {}
			for _, row in CrateConfig.oddsOf(crate.Id) do
				table.insert(tiers, ShopView.rarityName(row.Tier) or row.Tier)
			end
			local shown = {}
			for _, row in info.Odds do
				table.insert(shown, row.Rarity)
			end
			t.expect(shown).toEqual(tiers)
		end)

		t.it("a boost (no crate) has no odds and no refund (unchanged)", function()
			local info = ShopView.confirmOf({ Key = "Offer", Name = "Quest Reroll", Offer = { Kind = "Consumable", ItemId = "QuestReroll", Gems = 50 } }, 900, CrateConfig)
			t.expect(info.Odds).toBeNil()
			t.expect(info.Refund).toBeNil()
		end)
	end)
end
