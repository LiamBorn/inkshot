--!strict
--[[
	Inventory/InventoryModel (InkShot Inventory build, helper C1, 2026-10-13; build/CONTRACT.md "C1", PLAN.md §2-4): the
	Inventory screen's pure model — which items show and in what order, the grid layout (the preview's design px), the
	crate card's odds and contents rows (per-skin % = tier % / skins in the tier, OWNED + refund), the OPEN / USE locks,
	the boost clock and texts, and the ConsumableConfig source (helper S's module, else the contract's fallback).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local InventoryModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryModel) :: any

local DOT = "  \u{00B7}  "
local NOW = 1_800_000_000

local function full(): any
	return {
		Crates = { KoiCrate = 7, StreetPaint = 12, NeonArcade = 6, CosmicVault = 1 },
		Consumables = { XpBoost = 3, CoinBoost = 2, QuestReroll = 1 },
		Boosts = {},
		Now = NOW,
		New = { KoiCrate = true, XpBoost = true },
	}
end

local function ids(items: { any }): { string }
	local out = {}
	for _, item in items do
		table.insert(out, item.Id)
	end
	return out
end

return function(t: TestKit.Context)
	t.describe("items", function()
		t.it("lists crates NEW first then by value, then consumables in their order (the preview's grid)", function()
			local items = InventoryModel.items(full())
			t.expect(ids(items)).toEqual({ "KoiCrate", "CosmicVault", "NeonArcade", "StreetPaint", "XpBoost", "CoinBoost", "QuestReroll" })
			t.expect(items[1].Kind).toBe("Crate")
			t.expect(items[1].New).toBe(true)
			t.expect(items[1].Label).toBe("Koi Crate")
			t.expect(items[2].Label).toBe("Cosmic Vault")
			t.expect(items[2].Name).toBe("Cosmic Vault Crate")
			t.expect(items[2].Skins).toBe(12)
			t.expect(items[5].Kind).toBe("Consumable")
			t.expect(items[5].Boost).toBe("Xp")
			t.expect(items[5].Minutes).toBe(30)
			t.expect(items[7].Boost).toBeNil()
			-- without NEW, value decides: Cosmic Vault (6,000) before Koi (5,000)
			local state = full()
			state.New = {}
			t.expect(ids(InventoryModel.items(state))[1]).toBe("CosmicVault")
		end)

		t.it("drops empty and unreadable counts, keeps a used-up boost while it runs", function()
			local items = InventoryModel.items({
				Crates = { KoiCrate = 0, StreetPaint = 2.7, NeonArcade = -3, CosmicVault = "9" :: any, Unknown = 4 },
				Consumables = { XpBoost = 0, CoinBoost = 0, QuestReroll = 0 },
				Boosts = { Xp = NOW + 60, Coins = NOW - 5 },
				Now = NOW,
			})
			t.expect(ids(items)).toEqual({ "StreetPaint", "XpBoost" })
			t.expect(items[1].Count).toBe(2)
			t.expect(items[2].Count).toBe(0)
			t.expect(#InventoryModel.items({})).toBe(0)
		end)

		t.it("filters by tab and keys the item set (not counts or NEW)", function()
			local items = InventoryModel.items(full())
			t.expect(#InventoryModel.visible(items, "All")).toBe(7)
			t.expect(ids(InventoryModel.visible(items, "Crate"))).toEqual({ "KoiCrate", "CosmicVault", "NeonArcade", "StreetPaint" })
			t.expect(#InventoryModel.visible(items, "Consumable")).toBe(3)
			local key = InventoryModel.setKey(items, "All")
			local state = full()
			state.New = {}
			state.Crates.KoiCrate = 2
			t.expect(InventoryModel.setKey(InventoryModel.items(state), "All")).toBe(key)
			state.Crates.KoiCrate = 0
			t.expect(InventoryModel.setKey(InventoryModel.items(state), "All")).never.toBe(key)
			t.expect(InventoryModel.setKey(items, "Crate")).never.toBe(key)
			-- keepOrder: a steady grid while NEW clears
			local reordered = InventoryModel.keepOrder(InventoryModel.items(state), { "StreetPaint", "NeonArcade" })
			t.expect(ids(reordered)[1]).toBe("StreetPaint")
			t.expect(ids(reordered)[2]).toBe("NeonArcade")
		end)

		t.it("colours tiles per crate / consumable and falls back on the crate's accent", function()
			local koi = InventoryModel.lookOf("Crate", "KoiCrate")
			t.expect(koi.Top).toEqual(Color3.fromRGB(255, 96, 92))
			t.expect(InventoryModel.lookOf("Consumable", "XpBoost").Bottom).toEqual(Color3.fromRGB(12, 96, 60))
			local other = InventoryModel.lookOf("Crate", "Nope")
			t.expect(typeof(other.Rim)).toBe("Color3")
		end)
	end)

	t.describe("grid layout", function()
		t.it("All: one row per section, empty wells fill the rows, exactly the grid's height", function()
			local layout = InventoryModel.layout(InventoryModel.items(full()), "All")
			t.expect(#layout.Sections).toBe(2)
			t.expect(layout.Sections[1].Label).toBe("CRATES")
			t.expect(layout.Sections[1].Count).toBe(26)
			t.expect(layout.Sections[2].Label).toBe("CONSUMABLES")
			t.expect(layout.Sections[2].Count).toBe(6)
			t.expect(layout.Sections[1].Y).toBe(12)
			t.expect(layout.Sections[2].Y).toBe(332)
			t.expect(#layout.Tiles).toBe(7)
			t.expect(#layout.Wells).toBe(7)
			t.expect(layout.Tiles[1].X).toBe(29)
			t.expect(layout.Tiles[1].Y).toBe(64)
			t.expect(layout.Tiles[1].Id).toBe("KoiCrate")
			t.expect(layout.Tiles[4].X).toBe(29 + 3 * 230)
			t.expect(layout.Tiles[5].Y).toBe(384)
			t.expect(layout.Tiles[5].Section).toBe(2)
			t.expect(layout.Height).toBe(652)
			t.expect(layout.Empty).toBe(false)
		end)

		t.it("one kind: two rows; overflow adds rows and the grid scrolls; nothing = Empty", function()
			local layout = InventoryModel.layout(InventoryModel.items(full()), "Crate")
			t.expect(#layout.Sections).toBe(1)
			t.expect(#layout.Tiles + #layout.Wells).toBe(14)
			t.expect(layout.Wells[#layout.Wells].Row).toBe(1)
			-- 16 fake crates: 3 rows of 7
			local many = {}
			for i = 1, 16 do
				table.insert(many, { Id = "C" .. i, Kind = "Crate", Count = 1 })
			end
			local big = InventoryModel.layout(many, "Crate")
			t.expect(#big.Tiles).toBe(16)
			t.expect(#big.Wells).toBe(5)
			t.expect(big.Height).toBe(12 + 52 + 3 * 262 + 6)
			t.expect(big.Height).toBeGreaterThan(652)
			local none = InventoryModel.layout({}, "All")
			t.expect(none.Empty).toBe(true)
			t.expect(#none.Sections).toBe(0)
			t.expect(#none.Wells).toBe(0)
		end)
	end)

	t.describe("crate card", function()
		t.it("odds: the crate's tiers Common first, bars against the biggest tier", function()
			local odds = InventoryModel.odds("KoiCrate")
			t.expect(#odds).toBe(5)
			t.expect(odds[1].Label).toBe("COMMON")
			t.expect(odds[1].Text).toBe("35%")
			t.expect(odds[1].Fill).toBe(1)
			t.expect(odds[5].Label).toBe("LEGENDARY")
			t.expect(odds[5].Fill).toBeCloseTo(6 / 35, 1e-6)
			t.expect(odds[3].Color).toEqual(Color3.fromRGB(90, 160, 255))
			t.expect(#InventoryModel.odds("Nope")).toBe(0)
		end)

		t.it("contents: tiers best first, each skin's own %, OWNED with the duplicate refund", function()
			local owned = { [CrateConfig.ById.KoiCrate.Skins[3].SkinId] = true } -- Rice Paper (Common)
			local contents = InventoryModel.contents("KoiCrate", owned)
			t.expect(#contents.Rows).toBe(5 + 12)
			t.expect(contents.Skins).toBe(12)
			t.expect(contents.Height).toBe(16 + 5 * 60 + 12 * 80)
			local first = contents.Rows[1]
			t.expect(first.Kind).toBe("Tier")
			t.expect(first.Label).toBe("LEGENDARY")
			t.expect(first.Info).toBe("6%" .. DOT .. "2 skins")
			t.expect(first.Stars).toBe(5)
			t.expect(contents.Rows[2].Name).toBe("Koi Pond")
			t.expect(contents.Rows[2].Sub).toBe("Ink AK skin")
			t.expect(contents.Rows[2].Pct).toBe("3%")
			t.expect(contents.Rows[2].Owned).toBe(false)
			local epic = contents.Rows[4]
			t.expect(epic.Info).toBe("11%" .. DOT .. "1 skin")
			local rice
			for _, row in contents.Rows do
				if row.Name == "Rice Paper" then
					rice = row
				end
			end
			t.expect(rice.Pct).toBe("8.75%")
			t.expect(rice.Owned).toBe(true)
			t.expect(rice.OwnedText).toBe("OWNED" .. DOT .. "+2,500")
			-- Neon Arcade: 28 % over 3 Uncommon skins
			local neon = InventoryModel.contents("NeonArcade", nil)
			local found = false
			for _, row in neon.Rows do
				if row.Kind == "Skin" and row.Tier == "Uncommon" then
					t.expect(row.Pct).toBe("9.33%")
					found = true
				end
			end
			t.expect(found).toBe(true)
		end)

		t.it("writes the card's lines", function()
			t.expect(InventoryModel.crateSub("KoiCrate")).toBe("12 SKINS INSIDE" .. DOT .. "OPENS ON THE LOBBY PLATE")
			t.expect(InventoryModel.contentsSub("KoiCrate")).toBe("Koi Crate" .. DOT .. "12 skins" .. DOT .. "odds per crate")
			t.expect(InventoryModel.refundText("StreetPaint")).toBe("Already own the skin? +750 coins")
			t.expect(string.find(InventoryModel.finePrint("KoiCrate"), "pays 2,500 coins instead", 1, true)).never.toBeNil()
			t.expect(InventoryModel.ownText(7)).toBe("YOU OWN \u{00D7}7")
			t.expect(InventoryModel.countText(12)).toBe("\u{00D7}12")
		end)
	end)

	t.describe("locks and clocks", function()
		t.it("OPEN xN locks short counts (NEED k MORE) and everything while busy; USE needs one", function()
			t.expect(InventoryModel.openLock(7, 10, false)).toEqual({ Locked = true, Need = 3, Reason = "Need", Text = "NEED 3 MORE" })
			t.expect(InventoryModel.openLock(7, 5, false).Locked).toBe(false)
			t.expect(InventoryModel.openLock(7, 5, true)).toEqual({ Locked = true, Need = 0, Reason = "Busy", Text = "OPENING" })
			t.expect(InventoryModel.openLock(0, 1, true).Text).toBe("NEED 1 MORE")
			t.expect(InventoryModel.useLock(0, false).Text).toBe("NONE LEFT")
			t.expect(InventoryModel.useLock(2, false).Locked).toBe(false)
			t.expect(InventoryModel.useLock(2, true).Locked).toBe(true)
		end)

		t.it("formats clocks, percentages, coins and tile names", function()
			t.expect(InventoryModel.clock(0)).toBe("0:00")
			t.expect(InventoryModel.clock(1799.6)).toBe("29:59")
			t.expect(InventoryModel.clock(3900)).toBe("1:05:00")
			t.expect(InventoryModel.percentText(8.75)).toBe("8.75%")
			t.expect(InventoryModel.percentText(10)).toBe("10%")
			t.expect(InventoryModel.percentText(6.5)).toBe("6.5%")
			t.expect(InventoryModel.percentText(28 / 3)).toBe("9.33%")
			t.expect(InventoryModel.commas(48250)).toBe("48,250")
			t.expect(InventoryModel.commas(1234567)).toBe("1,234,567")
			t.expect(InventoryModel.commas(999)).toBe("999")
			t.expect(InventoryModel.tileName("Street Paint Crate")).toBe("Street Paint")
			t.expect(InventoryModel.tileName("Koi Crate")).toBe("Koi Crate")
		end)

		t.it("boost status: LASTS / ACTIVE with the time left and the bar's fill", function()
			local items = InventoryModel.items({ Consumables = { XpBoost = 1, QuestReroll = 1 }, Now = NOW })
			local xp, reroll = items[1], items[2]
			local off = InventoryModel.boostStatus(xp, {}, NOW)
			t.expect(off.Active).toBe(false)
			t.expect(off.Text).toBe("LASTS 30:00" .. DOT .. "NOT ACTIVE")
			local on = InventoryModel.boostStatus(xp, { Xp = NOW + 24 * 60 + 13 }, NOW)
			t.expect(on.Active).toBe(true)
			t.expect(on.Text).toBe("ACTIVE" .. DOT .. "24:13 LEFT")
			t.expect(on.Fill).toBeCloseTo((24 * 60 + 13) / 1800, 1e-6)
			t.expect(InventoryModel.boostStatus(xp, { Xp = NOW + 5000 }, NOW).Fill).toBe(1) -- stacked past 30 min
			t.expect(InventoryModel.boostStatus(reroll, {}, NOW)).toBeNil()
			t.expect(InventoryModel.boostLeft(xp, { Xp = NOW + 90 }, NOW)).toBe(90)
		end)
	end)

	t.describe("consumable source", function()
		t.it("reads ConsumableConfig when it exists, with the same icons as the contract's fallback", function()
			InventoryModel.setSource(nil)
			local source = InventoryModel.consumables()
			t.expect(source.Items.XpBoost).never.toBeNil()
			for id, fallback in InventoryModel.FALLBACK.Items do
				local item = source.Items[id]
				t.expect(item).never.toBeNil()
				if item ~= nil and item.Icon ~= nil then
					t.expect(item.Icon).toBe(fallback.Icon)
				end
			end
			-- the fallback drives the same list
			InventoryModel.setSource(InventoryModel.FALLBACK)
			local items = InventoryModel.items({ Consumables = { XpBoost = 1, CoinBoost = 1, QuestReroll = 1 } })
			t.expect(ids(items)).toEqual({ "XpBoost", "CoinBoost", "QuestReroll" })
			t.expect(items[1].Icon).toBe("rbxassetid://101572024976062")
			InventoryModel.setSource(nil)
		end)
	end)

	-- v2: the Figma Inventory (2026-10-14, reference/inventory_v2/PLAN.md)
	t.describe("v2 use buttons", function()
		local crate = { Kind = "Crate" }
		t.it("x1 / x5 / x10, the last one your max under 10, x5 only while it isn't your max (the user's rule)", function()
			local max = CrateConfig.MaxOpen or 10
			t.expect(max).toBe(10)
			t.expect(InventoryModel.useCounts(crate, 12)).toEqual({ 1, 5, 10 })
			t.expect(InventoryModel.useCounts(crate, 10)).toEqual({ 1, 5, 10 })
			t.expect(InventoryModel.useCounts(crate, 7)).toEqual({ 1, 5, 7 })
			t.expect(InventoryModel.useCounts(crate, 6)).toEqual({ 1, 5, 6 })
			t.expect(InventoryModel.useCounts(crate, 5)).toEqual({ 1, 5 })
			t.expect(InventoryModel.useCounts(crate, 4)).toEqual({ 1, 4 })
			t.expect(InventoryModel.useCounts(crate, 3)).toEqual({ 1, 3 })
			t.expect(InventoryModel.useCounts(crate, 2)).toEqual({ 1, 2 })
			t.expect(InventoryModel.useCounts(crate, 1)).toEqual({ 1 })
			t.expect(InventoryModel.useCounts(crate, 0)).toEqual({})
			t.expect(InventoryModel.useCounts(crate, -3)).toEqual({})
			t.expect(InventoryModel.useCounts(crate, 250)).toEqual({ 1, 5, 10 })
		end)
		t.it("never shows a button you can't afford, never two of the same", function()
			for owned = 0, 30 do
				local list = InventoryModel.useCounts(crate, owned)
				local seen = {}
				for _, n in list do
					t.expect(n <= owned).toBe(true)
					t.expect(seen[n]).toBeNil()
					seen[n] = true
				end
				t.expect(#list <= 3).toBe(true)
			end
		end)
		t.it("consumables use one at a time", function()
			t.expect(InventoryModel.useCounts({ Kind = "Consumable" }, 3)).toEqual({ 1 })
			t.expect(InventoryModel.useCounts({ Kind = "Consumable" }, 0)).toEqual({})
		end)
	end)

	t.describe("v2 slots and odds", function()
		t.it("lays slots 6 to a row at the Figma pitch, with two rows of wells at least", function()
			local S = InventoryModel.Slots
			local x1, y1 = InventoryModel.slotCentre(1)
			t.expect(x1).toBe(S.X0 + S.W / 2)
			t.expect(y1).toBe(S.Y0 + S.H / 2)
			local x7, y7 = InventoryModel.slotCentre(7)
			t.expect(x7).toBe(x1)
			t.expect(y7).toBe(y1 + S.PitchY)
			local x6 = InventoryModel.slotCentre(6)
			t.expect(x6).toBe(x1 + 5 * S.PitchX)
			t.expect(x6 + S.W / 2 <= S.GridW).toBe(true)
			t.expect({ InventoryModel.slotCell(8) }).toEqual({ 1, 1 })
			t.expect(InventoryModel.gridHeight(0)).toBe(S.GridH)
			t.expect(InventoryModel.gridHeight(12)).toBe(S.GridH)
			t.expect(InventoryModel.gridHeight(13)).toBe(S.Y0 + 2 * S.PitchY + S.H + 8)
			t.expect(InventoryModel.wellCount(7)).toBe(5)
			t.expect(InventoryModel.wellCount(0)).toBe(12)
			t.expect(InventoryModel.wellCount(13)).toBe(5)
		end)
		t.it("lists every skin of a crate best first with its own %, gun, OWNED, and a picture for each tier", function()
			for _, crate in CrateConfig.List do
				local id = crate.Id
				local rows = InventoryModel.oddsList(id, {})
				t.expect(#rows > 0).toBe(true)
				t.expect(#rows <= #CrateConfig.ById[id].Skins).toBe(true)
				local last = math.huge
				for _, row in rows do
					local rank = CrateConfig.tierOrder(row.Tier)
					t.expect(rank <= last).toBe(true)
					last = rank
					t.expect(string.find(row.Description, row.Tier .. " Skin for ", 1, true)).toBe(1)
					t.expect(string.sub(row.Pct, -1)).toBe("%")
					t.expect(row.Owned).toBe(false)
					t.expect(InventoryModel.faceOf(row.Tier).Glow).never.toBe(InventoryModel.Faces.Grey.Glow)
				end
				t.expect(InventoryModel.CrateIcons[id]).never.toBeNil()
				local first = rows[1]
				if first ~= nil then
					t.expect(InventoryModel.oddsList(id, { [first.SkinId] = true })[1].Owned).toBe(true)
				end
				t.expect(InventoryModel.oddsHeight(#rows) >= InventoryModel.OddsList.Height).toBe(true)
			end
			t.expect(InventoryModel.faceOf("Nope")).toBe(InventoryModel.Faces.Common)
		end)
	end)

	-- (2026-10-29, Lobby Minimal: InventoryModel "Min" section; reference/lobby_minimal/build/inventory/CHANGES.md)
	t.describe("Min (Lobby Minimal)", function()
		local TIMES = "\u{00D7}"
		local function texts(list: { any }): { string }
			local out = {}
			for _, b in list do
				table.insert(out, b.Text)
			end
			return out
		end
		t.it("splits the items into the two tabs with totals and the NEW flag", function()
			local items = InventoryModel.items(full())
			t.expect(ids(InventoryModel.minTab(items, "Crate"))).toEqual({ "KoiCrate", "CosmicVault", "NeonArcade", "StreetPaint" })
			t.expect(ids(InventoryModel.minTab(items, "Consumable"))).toEqual({ "XpBoost", "CoinBoost", "QuestReroll" })
			t.expect(InventoryModel.minTotal(items, "Crate")).toBe(26)
			t.expect(InventoryModel.minTotal(items, "Consumable")).toBe(6)
			t.expect(InventoryModel.minHasNew(items, "Crate")).toBe(true)
			local tab = InventoryModel.minTabText("Crate", 26, true)
			t.expect(string.find(tab, "Crates", 1, true)).toBe(1)
			t.expect(string.find(tab, ">26<", 1, true) ~= nil).toBe(true)
			t.expect(string.find(InventoryModel.minTabText("Consumable", 6, false), "\u{2022}", 1, true)).toBeNil()
		end)
		t.it("gives odds by rarity best first, summing to 100, and every skin with its own chance", function()
			for _, crate in CrateConfig.List do
				local tiers = InventoryModel.minTiers(crate.Id)
				local sum, last = 0, math.huge
				for _, row in tiers do
					sum += row.Percent
					local rank = CrateConfig.tierOrder(row.Tier)
					t.expect(rank < last).toBe(true)
					last = rank
					t.expect(row.Skins > 0).toBe(true)
				end
				t.expect(sum).toBeCloseTo(100, 0.01)
				t.expect(#InventoryModel.minSkins(crate.Id, {})).toBe(#crate.Skins)
			end
			local koi = InventoryModel.minTiers("KoiCrate")
			t.expect(koi[1].Tier).toBe("Legendary")
			t.expect(koi[1].Text).toBe("6%")
			t.expect(InventoryModel.minSkinsLabel("KoiCrate")).toBe("See all 12 skins")
			t.expect(InventoryModel.minSkinsLabel("KoiCrate", true)).toBe("All skins")
		end)
		t.it("follows the user's x1 / x5 / x10 rule: never a button you can't use, never two the same (0-30 owned)", function()
			local item = InventoryModel.items(full())[1]
			for n = 0, 30 do
				local list = InventoryModel.minButtons(item, n, {}, NOW, false)
				local seen = {}
				for _, b in list do
					t.expect(b.Count <= n).toBe(true)
					t.expect(seen[b.Count]).toBeNil()
					seen[b.Count] = true
					t.expect(b.Text).toBe("Open " .. TIMES .. b.Count)
					t.expect(b.Kind).toBe("Primary")
				end
				if n >= 1 then
					t.expect(list[1].Count).toBe(1)
					t.expect(list[#list].Count).toBe(math.min(n, 10))
				else
					t.expect(#list).toBe(0)
				end
			end
			t.expect(texts(InventoryModel.minButtons(item, 7, {}, NOW, false))).toEqual({ "Open " .. TIMES .. "1", "Open " .. TIMES .. "5", "Open " .. TIMES .. "7" })
			for _, b in InventoryModel.minButtons(item, 7, {}, NOW, true) do
				t.expect(b.Kind).toBe("Disabled")
			end
		end)
		t.it("boosts: Use, Add 30 min while it runs, Maxed at the cap; the status and meta texts", function()
			local items = InventoryModel.items(full())
			local xp = InventoryModel.minTab(items, "Consumable")[1]
			t.expect(texts(InventoryModel.minButtons(xp, 3, {}, NOW))).toEqual({ "Use" })
			t.expect(texts(InventoryModel.minButtons(xp, 3, { Xp = NOW + 600 }, NOW))).toEqual({ "Add 30 min" })
			local maxed = InventoryModel.minButtons(xp, 3, { Xp = NOW + InventoryModel.minBoostCap() }, NOW)
			t.expect(texts(maxed)).toEqual({ "Maxed (10 h)" })
			t.expect(maxed[1].Kind).toBe("Disabled")
			t.expect(#InventoryModel.minButtons(xp, 0, {}, NOW)).toBe(0)
			local off = InventoryModel.minStatus(xp, {}, NOW)
			t.expect(off.Active).toBe(false)
			t.expect(off.Time).toBe("30:00")
			local on = InventoryModel.minStatus(xp, { Xp = NOW + 900 }, NOW)
			t.expect(on.Active).toBe(true)
			t.expect(on.Time).toBe("15:00")
			t.expect(on.Fill).toBeCloseTo(0.5, 0.001)
			local text, accent = InventoryModel.minMeta(xp, { Xp = NOW + 95 }, NOW)
			t.expect(text).toBe("Active \u{00B7} 1:35")
			t.expect(accent).toBe(true)
			t.expect(InventoryModel.minStatus(InventoryModel.minTab(items, "Crate")[1], {}, NOW)).toBeNil()
			local reroll = InventoryModel.minTab(items, "Consumable")[3]
			t.expect(texts(InventoryModel.minButtons(reroll, 1, {}, NOW))).toEqual({ "Choose a quest" })
		end)
		t.it("reads the week's quests for the reroll picker", function()
			local q = InventoryModel.minQuests({
				Enabled = true,
				Slots = {
					{ Text = "Splat 25 opponents", Target = 25, Progress = 25, Done = true },
					{ Text = "Ink 5,000 points of turf", Target = 5000, Progress = 2140, Done = false },
				},
			})
			t.expect(#q).toBe(2)
			t.expect(q[1].Progress).toBe("Done")
			t.expect(q[2].Progress).toBe("2,140 / 5,000")
			t.expect(q[2].Slot).toBe(2)
			t.expect(#InventoryModel.minQuests(nil)).toBe(0)
			t.expect(#InventoryModel.minQuests({ Enabled = false, Slots = { {} } })).toBe(0)
		end)
		t.it("lays out cells and button rows for desktop and phone", function()
			local cells, h = InventoryModel.minCells(4, "Desktop")
			t.expect(cells[4][1]).toBe(0)
			t.expect(cells[4][2]).toBe(344)
			t.expect(h).toBe(832)
			local _, tall = InventoryModel.minCells(7, "Desktop")
			t.expect(tall).toBe(3 * 328 + 2 * 16)
			local pcells = InventoryModel.minCells(4, "Phone")
			t.expect(pcells[4][1]).toBe(268)
			t.expect(pcells[4][2]).toBe(208)
			local row = InventoryModel.minButtonRow(3, 600, 12)
			t.expect(row[1][2]).toBe(192)
			t.expect(row[3][1]).toBe(408)
			t.expect(#InventoryModel.minButtonRow(0, 600, 12)).toBe(0)
			for _, mode in { "Desktop", "Phone" } do
				local L = InventoryModel.MinLayout[mode]
				t.expect(L.Grid[3] + L.Panel[3] <= (if mode == "Phone" then 983 else 1792)).toBe(true)
				t.expect(L.Foot.Buttons[4] >= 44).toBe(true)
				t.expect(L.Main.Link[4] >= (if mode == "Phone" then 44 else 40)).toBe(true)
			end
		end)
	end)
end
