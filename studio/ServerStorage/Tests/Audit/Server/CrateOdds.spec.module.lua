--!strict
-- Audit/Server (2026-11-12) D5 / server_meta#6 / shared#6: crates are paid random items. CrateConfig.finalOdds lists every
-- final outcome's chance (one row per skin; tier percent / the tier's skins; the rows sum to 100); CrateRoll draws an
-- ordinary roll from exactly those rows (the shown odds are the roll's table); a crate type sold for gems doesn't open
-- for a player whose paid random items are restricted (CrateCore.PaidRandomRestricted, fail closed).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local Crates = ServerScriptService.Server.Services.CrateService
local CrateCore = require(Crates.CrateCore) :: any
local CrateRoll = require(Crates.CrateRoll)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("finalOdds", function()
		t.it("one row per skin of every crate, tier percent / the tier's skins, summing to 100", function()
			for _, crate in CrateConfig.List do
				local rows = CrateConfig.finalOdds(crate.Id)
				t.expect(#rows).toBe(#crate.Skins)
				local total = 0
				for _, row in rows do
					total += row.Percent
					local skin = CrateConfig.SkinById[row.SkinId]
					t.expect(skin.CrateId).toBe(crate.Id)
					t.expect(row.Tier).toBe(skin.Rarity)
					t.expect(row.ItemId).toBe(skin.ItemId)
					t.expect(row.Percent).toBeCloseTo(crate.Odds[row.Tier] / #CrateConfig.skinsOf(crate.Id, row.Tier), 1e-9)
				end
				t.expect(total).toBeCloseTo(100, 1e-6)
			end
			t.expect(#CrateConfig.finalOdds("NotACrate")).toBe(0)
		end)

		t.it("lists the rows in roll order: tiers Common first, then the crate's own skin order", function()
			local rows = CrateConfig.finalOdds("StreetPaint")
			for index = 2, #rows do
				t.expect(CrateConfig.tierOrder(rows[index].Tier) >= CrateConfig.tierOrder(rows[index - 1].Tier)).toBe(true)
			end
		end)
	end)

	t.describe("the roll", function()
		t.it("draws every skin about as often as its shown odds", function()
			for index, crate in CrateConfig.List do
				local rng = Random.new(5150 + index)
				local rolls = 20000
				local seen: { [string]: number } = {}
				for _ = 1, rolls do
					local roll = CrateRoll.roll(crate.Id, rng)
					t.expect(roll.Rigged).toBe(false)
					seen[roll.SkinId] = (seen[roll.SkinId] or 0) + 1
				end
				for _, row in CrateConfig.finalOdds(crate.Id) do
					local expected = rolls * row.Percent / 100
					local spread = 5 * math.sqrt(expected) + 5 -- five standard deviations
					t.expect(math.abs((seen[row.SkinId] or 0) - expected) <= spread).toBe(true)
				end
			end
		end)

		t.it("pickSkin returns one of the shown rows", function()
			local rows = CrateConfig.finalOdds("CosmicVault")
			local row = CrateRoll.pickSkin("CosmicVault", Random.new(1))
			t.expect(row).never.toBeNil()
			local found = false
			for _, candidate in rows do
				if candidate.SkinId == (row :: any).SkinId then
					found = true
				end
			end
			t.expect(found).toBe(true)
			t.expect(CrateRoll.pickSkin("NotACrate", Random.new(1))).toBeNil()
		end)
	end)

	t.describe("opening where paid random items are restricted", function()
		-- A CrateCore whose only interesting dep is PaidRandomRestricted; Open must refuse before anything else is asked.
		local function core(restricted: ((player: any, crateId: string) -> boolean)?): any
			local asked = { Data = 0 }
			local c = CrateCore.new({
				Data = {
					GetData = function(_player: any): any
						asked.Data += 1
						return nil
					end,
					Update = function(): (boolean, string?)
						return false, "NotLoaded"
					end,
					RequestSave = function() end,
				},
				Inventory = {
					Owns = function(): boolean
						return false
					end,
					GrantCopiesAsync = function(): (boolean, string?, any)
						return false, "no", nil
					end,
				},
				FireAll = function() end,
				Fire = function() end,
				Now = function(): number
					return 100
				end,
				NewId = function(): string
					return "x"
				end,
				Place = function(): any
					return { Place = "Pedestal", Yaw = 0 }
				end,
				IsDeployed = function(): boolean
					return false
				end,
				CurrencyMax = 1e9,
				PaidRandomRestricted = restricted,
			})
			return c, asked
		end
		local player = { UserId = 9001, Name = "Restricted" }

		t.it("refuses a restricted player's paid crate type before reading the profile", function()
			local c, asked = core(function(_player: any, crateId: string): boolean
				return crateId == "NeonArcade"
			end)
			local ok, _text, reason = c:Open(player, "NeonArcade", 1)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe(CrateCore.Reasons.Restricted)
			t.expect(asked.Data).toBe(0)
			-- a crate that is not sold goes on to the usual checks (here: no profile)
			local _, _, other = c:Open(player, "StreetPaint", 1)
			t.expect(other).never.toBe(CrateCore.Reasons.Restricted)
		end)

		t.it("a failing check counts as restricted; no check (nil) never restricts", function()
			local failing = core(function(): boolean
				error("PolicyService down")
			end)
			t.expect((select(3, failing:Open(player, "CosmicVault", 1)))).toBe(CrateCore.Reasons.Restricted)
			local open = core(nil)
			t.expect((select(3, open:Open(player, "CosmicVault", 1)))).never.toBe(CrateCore.Reasons.Restricted)
		end)
	end)
end
