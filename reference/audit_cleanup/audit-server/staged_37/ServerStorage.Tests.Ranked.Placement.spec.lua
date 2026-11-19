--!strict
-- Placements (Shared/Ranked/Placement) and season soft resets (Shared/Ranked/Season).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Placement = require(game:GetService("ServerScriptService").Server.Services.RankedService.Placement) -- (audit 2026-11-13, round 4: shared#37) server only
local Season = require(game:GetService("ServerScriptService").Server.Services.RankedService.Season) -- (audit 2026-11-13, round 4: shared#37) server only
local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SEASONS = RankedConfig.Seasons

return function(t: TestKit.Context)
	t.describe("Placement", function()
		t.it("needs more placement matches for new players than for returning ones", function()
			t.expect(Placement.new(false)).toEqual({ Played = 0, Required = RankedConfig.Placement.Matches })
			t.expect(Placement.new(true)).toEqual({ Played = 0, Required = RankedConfig.Placement.ReturningMatches })
		end)

		t.it("hides the rank until the last placement match, then places from the rating", function()
			local state = Placement.new(false)
			local placed: Tiers.Visible? = nil
			for match = 1, RankedConfig.Placement.Matches - 1 do
				state, placed = Placement.record(state, 1500 + match, nil)
				t.expect(placed).toBeNil()
				t.expect(Placement.isPlacing(state)).toBe(true)
			end
			t.expect(Placement.remaining(state)).toBe(1)
			state, placed = Placement.record(state, 1500, nil)
			t.expect(Placement.isPlacing(state)).toBe(false)
			t.expect(placed).toEqual(Tiers.placeFromRating(1500))
			local after, again = Placement.record(state, 2500, nil)
			t.expect(again).toBeNil()
			t.expect(after).toEqual(state)
		end)
	end)

	t.describe("Season", function()
		t.it("finds the active season, preseason and extended seasons", function()
			local first, last = SEASONS[1], SEASONS[#SEASONS]
			local active = Season.current(first.StartsAt + 10)
			t.expect(active.Id).toBe(first.Id)
			t.expect(active.State).toBe("Active")
			t.expect(Season.current(first.EndsAt).Id).toBe(SEASONS[2].Id)
			local pre = Season.current(first.StartsAt - 1)
			t.expect(pre.Id).toBe(first.Id)
			t.expect(pre.State).toBe("Preseason")
			local extended = Season.current(last.EndsAt + 86400)
			t.expect(extended.Id).toBe(last.Id)
			t.expect(extended.State).toBe("Extended")
			t.expect(Season.get(first.Id)).never.toBeNil()
			t.expect(Season.get(999)).toBeNil()
		end)

		t.it("keeps the configured seasons contiguous and ordered", function()
			for index = 2, #SEASONS do
				t.expect(SEASONS[index].StartsAt).toBe(SEASONS[index - 1].EndsAt)
				t.expect(SEASONS[index].Id).toBeGreaterThan(SEASONS[index - 1].Id)
			end
		end)

		t.it("soft-resets a rating toward the mean with more uncertainty", function()
			local reset = RankedConfig.SoftReset
			local high = Season.resetRating({ Rating = 2000, Rd = 60, Volatility = 0.07 })
			t.expect(high.Rating).toBeCloseTo(reset.Mean + 500 * reset.Carry, 1e-9)
			t.expect(high.Rd).toBeCloseTo(math.sqrt(60 ^ 2 + reset.RdBoost ^ 2), 1e-9)
			t.expect(high.Volatility).toBe(0.07)
			local low = Season.resetRating({ Rating = 1000, Rd = 340, Volatility = 0.06 })
			t.expect(low.Rating).toBeCloseTo(reset.Mean - 500 * reset.Carry, 1e-9)
			t.expect(low.Rd).toBe(RankedConfig.Rating.MaxRd)
		end)
	end)
end
