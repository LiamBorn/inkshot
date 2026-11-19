--!strict
--[[
	Crates/CrateRoll (skin crates build, helper B, 2026-10-12; build/CONTRACT.md §0 Mythic, §4 Open step 1):
	CrateService/CrateRoll — 100k seeded rolls per crate land on CrateConfig.oddsOf within tolerance, only tiers the
	crate has skins of, uniform skins within a tier, every skin from the crate's own pool, the same seed gives the same
	rolls, and a rig forces the tier (a Mythic rig gives the best tier below it; an unknown tier is ignored).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateRoll = require(ServerScriptService.Server.Services.CrateService.CrateRoll)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ROLLS = 100000

return function(t: TestKit.Context)
	t.describe("distribution", function()
		for index, crate in CrateConfig.List do
			t.it(string.format("%s: %d rolls match oddsOf per tier and are uniform within a tier", crate.Id, ROLLS), function()
				local rng = Random.new(20261012 + index)
				local tiers: { [string]: number } = {}
				local skins: { [string]: number } = {}
				for _ = 1, ROLLS do
					local roll = CrateRoll.roll(crate.Id, rng)
					tiers[roll.Tier] = (tiers[roll.Tier] or 0) + 1
					skins[roll.SkinId] = (skins[roll.SkinId] or 0) + 1
					if roll.Rigged then
						t.fail("an unrigged roll says Rigged")
						break
					end
				end
				local odds = CrateConfig.oddsOf(crate.Id)
				local listed: { [string]: number } = {}
				for _, entry in odds do
					listed[entry.Tier] = entry.Percent
					local p = entry.Percent / 100
					local expected = ROLLS * p
					local sd = math.sqrt(ROLLS * p * (1 - p))
					local got = tiers[entry.Tier] or 0
					if math.abs(got - expected) > 5 * sd then
						t.fail(string.format("%s %s: %d rolls, expected %.0f +- %.0f", crate.Id, entry.Tier, got, expected, 5 * sd))
					end
					-- uniform skins inside the tier
					local pool = CrateConfig.skinsOf(crate.Id, entry.Tier)
					for _, skin in pool do
						local q = p / #pool
						local each = ROLLS * q
						local sdEach = math.sqrt(ROLLS * q * (1 - q))
						local n = skins[skin.SkinId] or 0
						if math.abs(n - each) > 5 * sdEach then
							t.fail(string.format("%s %s: %d rolls, expected %.0f +- %.0f", crate.Id, skin.SkinId, n, each, 5 * sdEach))
						end
					end
				end
				for tier in tiers do
					if listed[tier] == nil then
						t.fail(crate.Id .. " rolled " .. tier .. ", which it has no odds for")
					end
				end
				for skinId in skins do
					local skin = CrateConfig.SkinById[skinId]
					if skin == nil or skin.CrateId ~= crate.Id then
						t.fail(crate.Id .. " dropped " .. skinId .. ", not one of its skins")
					end
				end
			end)
		end

		t.it("never rolls a tier without skins (no crate has Mythic yet)", function()
			for _, crate in CrateConfig.List do
				for _, entry in CrateConfig.oddsOf(crate.Id) do
					t.expect(#CrateConfig.skinsOf(crate.Id, entry.Tier) > 0).toBe(true)
				end
				local rng = Random.new(7)
				for _ = 1, 2000 do
					t.expect(CrateRoll.roll(crate.Id, rng).Tier ~= "Mythic").toBe(true)
				end
			end
			t.expect(table.find(CrateRoll.tiersWithSkins(), "Mythic")).toBeNil()
			t.expect(CrateRoll.tiersWithSkins()).toEqual({ "Common", "Uncommon", "Rare", "Epic", "Legendary" })
		end)

		t.it("gives the same rolls for the same seed", function()
			local a, b = Random.new(99), Random.new(99)
			for _ = 1, 200 do
				local x, y = CrateRoll.roll("NeonArcade", a), CrateRoll.roll("NeonArcade", b)
				t.expect(x.SkinId).toBe(y.SkinId)
				t.expect(x.Tier).toBe(y.Tier)
			end
		end)

		t.it("pickTier follows the cumulative odds (0 = Common, just under 1 = the top tier)", function()
			local function fixed(value: number): any
				return {
					NextNumber = function()
						return value
					end,
				}
			end
			t.expect(CrateRoll.pickTier("StreetPaint", fixed(0) :: any)).toBe("Common")
			t.expect(CrateRoll.pickTier("StreetPaint", fixed(0.5199) :: any)).toBe("Common")
			t.expect(CrateRoll.pickTier("StreetPaint", fixed(0.5201) :: any)).toBe("Uncommon")
			t.expect(CrateRoll.pickTier("StreetPaint", fixed(0.9799) :: any)).toBe("Epic")
			t.expect(CrateRoll.pickTier("StreetPaint", fixed(0.99999) :: any)).toBe("Legendary")
			t.expect(CrateRoll.pickTier("NoSuchCrate", fixed(0.5) :: any)).toBeNil()
		end)
	end)

	t.describe("rig", function()
		t.it("forces the tier, with a skin of that tier from the crate", function()
			local rng = Random.new(3)
			for _, crate in CrateConfig.List do
				for _, tier in { "Common", "Rare", "Epic", "Legendary" } do
					for _ = 1, 50 do
						local roll = CrateRoll.roll(crate.Id, rng, tier)
						t.expect(roll.Tier).toBe(tier)
						t.expect(roll.Rigged).toBe(true)
						local skin = CrateConfig.SkinById[roll.SkinId]
						t.expect(skin.CrateId).toBe(crate.Id)
						t.expect(skin.Rarity).toBe(tier)
					end
				end
			end
		end)

		t.it("a Mythic rig gives the best tier below it the crate has (Legendary today)", function()
			t.expect(CrateRoll.rigTier("CosmicVault", "Mythic")).toBe("Legendary")
			local roll = CrateRoll.roll("CosmicVault", Random.new(1), "Mythic")
			t.expect(roll.Tier).toBe("Legendary")
			t.expect(roll.Rigged).toBe(true)
		end)

		t.it("ignores an unknown tier or crate (an ordinary roll)", function()
			t.expect(CrateRoll.rigTier("StreetPaint", "Shiny")).toBeNil()
			t.expect(CrateRoll.rigTier("NoSuchCrate", "Epic")).toBeNil()
			local roll = CrateRoll.roll("StreetPaint", Random.new(5), "Shiny")
			t.expect(roll.Rigged).toBe(false)
			t.expect(CrateConfig.SkinById[roll.SkinId].CrateId).toBe("StreetPaint")
		end)
	end)
end
