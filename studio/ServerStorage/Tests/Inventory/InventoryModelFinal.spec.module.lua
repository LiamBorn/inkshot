--!strict
--[[
	Inventory/InventoryModelFinal (FinalInventory build, inv-specs, 2026-11-04; reference/final_inventory/build/
	CONTRACT.md §4.6, PLAN.md D2-D5, D8, D9, D20): the model's Final section. The user's five colours and each item's
	(D4), the cards' subtitles and the consumables' Desc lines, "xN", the pictures, the pop-up's amounts (the user's
	rule: never an amount you can't open, never two the same, the last one is your max under 10; Quest Reroll x1; a
	boost at its 10 h cap shows none) and the CONTENTS list (five tiers best first in the five colours, skins / owned /
	chance, the bar's share).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local InventoryModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryModel) :: any

local NOW = 1_800_000_000
local HOUR = 3600

-- The plan's demo profile (PLAN.md "picks applied", D5): x12, x7, x3, x1, x2, x5, x1.
local function demo(): any
	return {
		Crates = { CosmicVault = 12, KoiCrate = 7, NeonArcade = 3, StreetPaint = 1 },
		Consumables = { XpBoost = 2, CoinBoost = 5, QuestReroll = 1 },
		Boosts = {},
		Now = NOW,
		New = {},
	}
end

local function byId(items: { any }): { [string]: any }
	local out = {}
	for _, item in items do
		out[item.Id] = item
	end
	return out
end

local function field(rows: { any }, key: string): { any }
	local out = {}
	for _, row in rows do
		table.insert(out, row[key])
	end
	return out
end

return function(t: TestKit.Context)
	t.describe("colours (D4)", function()
		t.it("holds the user's five card colours (face / plate)", function()
			local C = InventoryModel.FinalColors
			t.expect({ C.Grey.Face:ToHex(), C.Grey.Plate:ToHex() }).toEqual({ "e9e9e9", "4d4d4d" })
			t.expect({ C.Green.Face:ToHex(), C.Green.Plate:ToHex() }).toEqual({ "01f511", "44be5a" })
			t.expect({ C.Blue.Face:ToHex(), C.Blue.Plate:ToHex() }).toEqual({ "0192f5", "4467be" })
			t.expect({ C.Purple.Face:ToHex(), C.Purple.Plate:ToHex() }).toEqual({ "bc01f5", "7844be" })
			t.expect({ C.Orange.Face:ToHex(), C.Orange.Plate:ToHex() }).toEqual({ "f58f01", "c58c3c" })
		end)

		t.it("colours the plan's seven cards in its order: purple, orange, green, grey, then blue", function()
			local items = InventoryModel.items(demo())
			t.expect(field(items, "Id")).toEqual({ "CosmicVault", "KoiCrate", "NeonArcade", "StreetPaint", "XpBoost", "CoinBoost", "QuestReroll" })
			local names = {}
			for _, item in items do
				local colour = InventoryModel.finalColor(item)
				table.insert(names, colour.Name)
				t.expect(colour.Face).toEqual(InventoryModel.FinalColors[colour.Name].Face)
				t.expect(colour.Plate).toEqual(InventoryModel.FinalColors[colour.Name].Plate)
			end
			t.expect(names).toEqual({ "Purple", "Orange", "Green", "Grey", "Blue", "Blue", "Blue" })
			-- an id works as well as the item
			t.expect(InventoryModel.finalColor("KoiCrate").Name).toBe("Orange")
			t.expect(InventoryModel.finalColor("QuestReroll").Name).toBe("Blue")
		end)

		t.it("gives every live crate and consumable its own pick; unknown crates Grey, unknown consumables Blue", function()
			for _, crate in CrateConfig.List do
				t.expect(InventoryModel.FinalCardColor[crate.Id]).never.toBeNil()
			end
			for id in InventoryModel.consumables().Items do
				t.expect(InventoryModel.FinalCardColor[id]).never.toBeNil()
			end
			t.expect(InventoryModel.finalColor({ Id = "FutureCrate", Kind = "Crate" }).Name).toBe("Grey")
			t.expect(InventoryModel.finalColor({ Id = "FutureItem", Kind = "Consumable" }).Name).toBe("Blue")
			t.expect(InventoryModel.finalColor("FutureItem").Name).toBe("Blue")
			t.expect(InventoryModel.finalColor(nil).Name).toBe("Grey")
		end)
	end)

	t.describe("cards", function()
		t.it("writes each card's subtitle (crates, then the consumables' own lines)", function()
			local items = byId(InventoryModel.items(demo()))
			for _, id in { "CosmicVault", "KoiCrate", "NeonArcade", "StreetPaint" } do
				t.expect(InventoryModel.finalSubtitle(items[id])).toBe("Weapon Skin Crate")
				t.expect(InventoryModel.finalSubtitle(id)).toBe("Weapon Skin Crate")
			end
			t.expect(InventoryModel.finalSubtitle(items.XpBoost)).toBe("Doubles XP for 30 min")
			t.expect(InventoryModel.finalSubtitle(items.CoinBoost)).toBe("Doubles coins for 30 min")
			t.expect(InventoryModel.finalSubtitle(items.QuestReroll)).toBe("Swaps a weekly quest")
			t.expect(InventoryModel.finalSubtitle("CoinBoost")).toBe("Doubles coins for 30 min")
			t.expect(InventoryModel.finalSubtitle(nil)).toBe("")
		end)

		t.it("writes a consumable's two Desc lines where CONTENTS is (none for a crate)", function()
			local items = byId(InventoryModel.items(demo()))
			t.expect(InventoryModel.finalDesc(items.XpBoost)).toEqual({ "Doubles XP", "30 min each use" })
			t.expect(InventoryModel.finalDesc(items.CoinBoost)).toEqual({ "Doubles coins", "30 min each use" })
			t.expect(InventoryModel.finalDesc(items.QuestReroll)).toEqual({ "Swaps one", "weekly quest" })
			t.expect(InventoryModel.finalDesc("XpBoost")).toEqual({ "Doubles XP", "30 min each use" })
			t.expect(InventoryModel.finalDesc(items.KoiCrate)).toEqual({ "", "" })
		end)

		t.it("counts as xN on the green splat", function()
			t.expect(InventoryModel.finalCountText(12)).toBe("x12")
			t.expect(InventoryModel.finalCountText(1)).toBe("x1")
			t.expect(InventoryModel.finalCountText(999)).toBe("x999")
			t.expect(InventoryModel.finalCountText(2.7)).toBe("x2")
			t.expect(InventoryModel.finalCountText(0)).toBe("x0")
			t.expect(InventoryModel.finalCountText(-3)).toBe("x0")
			t.expect(InventoryModel.finalCountText(0 / 0)).toBe("x0")
		end)

		t.it("shows the crate pictures (Koi = the user's art) and the consumables' icons", function()
			local items = byId(InventoryModel.items(demo()))
			for _, crate in CrateConfig.List do
				t.expect(InventoryModel.finalIcon(crate.Id)).toBe(InventoryModel.CrateIcons[crate.Id])
			end
			t.expect(InventoryModel.finalIcon(items.KoiCrate)).toBe("rbxassetid://84947905280829")
			for id, def in InventoryModel.consumables().Items do
				t.expect(InventoryModel.finalIcon(items[id])).toBe(def.Icon)
				t.expect(InventoryModel.finalIcon(id)).toBe(def.Icon)
			end
			t.expect(InventoryModel.finalIcon({ Id = "FutureCrate", Kind = "Crate" })).toBeNil()
			t.expect(InventoryModel.finalIcon(nil)).toBeNil()
		end)
	end)

	t.describe("amounts (D8: only what you can open)", function()
		t.it("matches the plan's table: 1 -> x1, 3 -> x1 x3, 5 -> x1 x5, 7 -> x1 x5 x7, 10+ -> x1 x5 x10", function()
			local koi = byId(InventoryModel.items(demo())).KoiCrate
			local want: { [number]: { number } } = {
				[0] = {},
				[1] = { 1 },
				[2] = { 1, 2 },
				[3] = { 1, 3 },
				[4] = { 1, 4 },
				[5] = { 1, 5 },
				[6] = { 1, 5, 6 },
				[7] = { 1, 5, 7 },
				[9] = { 1, 5, 9 },
				[10] = { 1, 5, 10 },
				[12] = { 1, 5, 10 },
				[999] = { 1, 5, 10 },
			}
			for have, amounts in want do
				t.expect(InventoryModel.finalAmounts(koi, have)).toEqual(amounts)
			end
			-- the item's own count when none is given (the plan's Koi x7)
			t.expect(InventoryModel.finalAmounts(koi)).toEqual({ 1, 5, 7 })
		end)

		t.it("is today's useCounts for crates (0-30 owned)", function()
			local koi = byId(InventoryModel.items(demo())).KoiCrate
			for have = 0, 30 do
				t.expect(InventoryModel.finalAmounts(koi, have)).toEqual(InventoryModel.useCounts(koi, have))
			end
		end)

		t.it("keeps the user's rule for every crate and boost, 0-30 owned (property loop)", function()
			local items = byId(InventoryModel.items(demo()))
			local subjects: { any } = { items.CosmicVault, items.KoiCrate, items.NeonArcade, items.StreetPaint, items.XpBoost, items.CoinBoost, "KoiCrate", "XpBoost", nil }
			local max = CrateConfig.MaxOpen or 10
			local bad: { string } = {}
			local function check(ok: boolean, what: string)
				if not ok then
					table.insert(bad, what)
				end
			end
			for index = 1, #subjects + 1 do
				local subject = subjects[index]
				for have = 0, 30 do
					local amounts = InventoryModel.finalAmounts(subject, have)
					local tag = string.format("#%d have=%d %s", index, have, table.concat(amounts, ","))
					if have == 0 then
						check(#amounts == 0, tag .. ": shows an amount with none owned")
					else
						check(amounts[1] == 1, tag .. ": x1 first")
						check(amounts[#amounts] == math.min(have, max), tag .. ": the last one is your max (x10 at 10+)")
						check(#amounts <= 3, tag .. ": at most three amounts")
						check((table.find(amounts, 5) ~= nil) == (have >= 5), tag .. ": x5 shows once you own five")
						for i, n in amounts do
							check(n >= 1 and n == math.floor(n), tag .. ": a whole amount")
							check(n <= have, tag .. ": an amount you can't open")
							check(n <= max, tag .. ": more than one opening allows")
							check(i == 1 or n > amounts[i - 1], tag .. ": two the same (or out of order)")
						end
					end
				end
			end
			t.expect(bad).toEqual({})
		end)

		t.it("uses Quest Reroll one at a time", function()
			local reroll = byId(InventoryModel.items(demo())).QuestReroll
			for have = 1, 30 do
				t.expect(InventoryModel.finalAmounts(reroll, have)).toEqual({ 1 })
				t.expect(InventoryModel.finalAmounts("QuestReroll", have)).toEqual({ 1 })
			end
			t.expect(InventoryModel.finalAmounts(reroll, 0)).toEqual({})
		end)

		t.it("stops a boost's amounts at its 10 h cap when given the boosts (none once maxed)", function()
			local items = byId(InventoryModel.items(demo()))
			local function at(left: number?): any
				return { Boosts = { Xp = if left ~= nil then NOW + left else nil }, Now = NOW }
			end
			t.expect(InventoryModel.finalAmounts(items.XpBoost, 12, at(10 * HOUR))).toEqual({})
			t.expect(InventoryModel.finalAmounts(items.XpBoost, 12, at(10 * HOUR - 1))).toEqual({}) -- minButtons' "Maxed"
			t.expect(InventoryModel.finalAmounts(items.XpBoost, 12, at(9.5 * HOUR))).toEqual({ 1 })
			t.expect(InventoryModel.finalAmounts(items.XpBoost, 12, at(9 * HOUR + 50 * 60))).toEqual({ 1 })
			t.expect(InventoryModel.finalAmounts(items.XpBoost, 12, at(8 * HOUR))).toEqual({ 1, 4 })
			t.expect(InventoryModel.finalAmounts(items.XpBoost, 12, at(7 * HOUR))).toEqual({ 1, 5, 6 })
			t.expect(InventoryModel.finalAmounts(items.XpBoost, 12, at(0))).toEqual({ 1, 5, 10 })
			t.expect(InventoryModel.finalAmounts(items.XpBoost, 12, at(-50))).toEqual({ 1, 5, 10 }) -- ran out
			t.expect(InventoryModel.finalAmounts(items.XpBoost, 2, at(9 * HOUR))).toEqual({ 1, 2 })
			-- the other boost, crates and Quest Reroll don't care; without opts nothing is capped
			t.expect(InventoryModel.finalAmounts(items.CoinBoost, 5, at(10 * HOUR))).toEqual({ 1, 5 })
			t.expect(InventoryModel.finalAmounts(items.KoiCrate, 7, at(10 * HOUR))).toEqual({ 1, 5, 7 })
			t.expect(InventoryModel.finalAmounts(items.QuestReroll, 1, at(10 * HOUR))).toEqual({ 1 })
			t.expect(InventoryModel.finalAmounts(items.XpBoost, 12)).toEqual({ 1, 5, 10 })
		end)
	end)

	t.describe("contents (D9, D20)", function()
		t.it("lists every crate's five tiers best first in the user's five colours, all its odds and skins", function()
			for _, crate in CrateConfig.List do
				local tiers = InventoryModel.finalTiers(crate.Id, {})
				t.expect(field(tiers, "Tier")).toEqual({ "Legendary", "Epic", "Rare", "Uncommon", "Common" })
				t.expect(field(tiers, "Label")).toEqual({ "LEGENDARY", "EPIC", "RARE", "UNCOMMON", "COMMON" })
				t.expect(field(tiers, "ColorName")).toEqual({ "Orange", "Purple", "Blue", "Green", "Grey" })
				local chance, skins = 0, 0
				for _, row in tiers do
					t.expect(row.Color).toEqual(InventoryModel.FinalColors[row.ColorName].Face)
					t.expect(row.Plate).toEqual(InventoryModel.FinalColors[row.ColorName].Plate)
					t.expect(row.Owned).toBe(0)
					chance += row.Chance
					skins += row.Skins
				end
				t.expect(chance).toBeCloseTo(100, 1e-9) -- every odds row is listed (a Mythic would need a sixth row)
				t.expect(skins).toBe(#crate.Skins)
			end
		end)

		t.it("shows each crate's own odds (the plan's numbers) and skins per tier", function()
			local function chances(id: string): { any }
				return field(InventoryModel.finalTiers(id, nil), "Text")
			end
			t.expect(chances("NeonArcade")).toEqual({ "4%", "8%", "15%", "28%", "45%" })
			t.expect(chances("StreetPaint")).toEqual({ "2%", "6%", "13%", "27%", "52%" })
			t.expect(chances("CosmicVault")).toEqual({ "6%", "11%", "18%", "30%", "35%" })
			t.expect(chances("KoiCrate")).toEqual({ "6%", "11%", "18%", "30%", "35%" })
			t.expect(field(InventoryModel.finalTiers("KoiCrate", nil), "Chance")).toEqual({ 6, 11, 18, 30, 35 })
			t.expect(field(InventoryModel.finalTiers("KoiCrate", nil), "Skins")).toEqual({ 2, 1, 2, 3, 4 })
		end)

		t.it("counts the skins you own per tier (the preview's Koi: 0, 0, 1, 1, 2)", function()
			local owned: { [string]: boolean } = {}
			owned[CrateConfig.skinsOf("KoiCrate", "Rare")[1].SkinId] = true
			owned[CrateConfig.skinsOf("KoiCrate", "Uncommon")[2].SkinId] = true
			owned[CrateConfig.skinsOf("KoiCrate", "Common")[1].SkinId] = true
			owned[CrateConfig.skinsOf("KoiCrate", "Common")[4].SkinId] = true
			owned[CrateConfig.skinsOf("KoiCrate", "Legendary")[1].SkinId] = false -- not owned
			owned[CrateConfig.skinsOf("NeonArcade", "Legendary")[1].SkinId] = true -- another crate's
			owned.NotASkin = true
			local tiers = InventoryModel.finalTiers("KoiCrate", owned)
			t.expect(field(tiers, "Owned")).toEqual({ 0, 0, 1, 1, 2 })
			-- (2026-11-12, audit D5) each skin's chance from CrateConfig.finalOdds in the skins line
			t.expect(field(tiers, "SkinsText")).toEqual({
				"3% each \u{00B7} 0/2 owned",
				"1 skin \u{00B7} 0 owned",
				"9% each \u{00B7} 1/2 owned",
				"10% each \u{00B7} 1/3 owned",
				"8.75% each \u{00B7} 2/4 owned",
			})
		end)

		t.it("fills each bar as a share of the crate's commonest tier", function()
			local koi = InventoryModel.finalTiers("KoiCrate", nil)
			t.expect(koi[5].Fill).toBeCloseTo(1, 1e-9)
			t.expect(koi[1].Fill).toBeCloseTo(6 / 35, 1e-9)
			local street = InventoryModel.finalTiers("StreetPaint", nil)
			t.expect(street[1].Fill).toBeCloseTo(2 / 52, 1e-9)
			for _, row in street do
				t.expect(row.Fill > 0 and row.Fill <= 1).toBe(true)
			end
		end)

		t.it("returns nothing for an unknown crate", function()
			t.expect(InventoryModel.finalTiers("NotACrate", {})).toEqual({})
		end)
	end)
end
