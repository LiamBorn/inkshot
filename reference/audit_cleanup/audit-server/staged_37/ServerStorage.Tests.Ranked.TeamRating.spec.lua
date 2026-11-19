--!strict
-- Team adaptation of Glicko-2 (Shared/Ranked/TeamRating): composite opponent, margin, caps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local TeamRating = require(game:GetService("ServerScriptService").Server.Services.RankedService.TeamRating) -- (audit 2026-11-13, round 4: shared#37) server only
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function options(overrides: { [string]: any }?): TeamRating.RateOptions
	local rating = RankedConfig.Rating
	local base: { [string]: any } = {
		Tau = rating.Tau,
		GainFactor = 1,
		LossFactor = 1,
		MaxDelta = 1000,
		MinRd = rating.MinRd,
		MaxRd = rating.MaxRd,
		MinRating = rating.MinRating,
		MaxRating = rating.MaxRating,
	}
	local extra: { [string]: any } = overrides or {}
	for key, value in extra do
		base[key] = value
	end
	return base :: any
end

return function(t: TestKit.Context)
	t.describe("TeamRating", function()
		t.it("builds the composite opponent from the team means", function()
			local rating, rd = TeamRating.compositeOpponent(1700, 1600, 1500, 80)
			t.expect(rating).toBe(1600)
			t.expect(rd).toBe(80)
			local team = { { Rating = 1400, Rd = 60 }, { Rating = 1600, Rd = 80 } }
			t.expect(TeamRating.mean(team)).toBe(1500)
			t.expect(TeamRating.rmsRd(team)).toBeCloseTo(math.sqrt((60 ^ 2 + 80 ^ 2) / 2), 1e-9)
			t.expect(TeamRating.mean({})).toBe(0)
		end)

		t.it("moves winners up and losers down for even teams", function()
			local player = { Rating = 1500, Rd = 100, Volatility = 0.06 }
			local won, gain = TeamRating.rate(player, 1500, 1500, 100, 1, options())
			local lost, loss = TeamRating.rate(player, 1500, 1500, 100, 0, options())
			t.expect(gain).toBeGreaterThan(0)
			t.expect(gain).toBeCloseTo(-loss, 1e-6)
			t.expect(won.Rating).toBeCloseTo(1500 + gain, 1e-9)
			t.expect(lost.Rd).toBeLessThan(100)
		end)

		t.it("pays the underdog team more for a win", function()
			local player = { Rating = 1500, Rd = 100, Volatility = 0.06 }
			local _, underdog = TeamRating.rate(player, 1400, 1600, 100, 1, options())
			local _, favourite = TeamRating.rate(player, 1600, 1400, 100, 1, options())
			t.expect(underdog).toBeGreaterThan(favourite)
		end)

		t.it("scales gains and losses separately and caps the change", function()
			local player = { Rating = 1500, Rd = 300, Volatility = 0.06 }
			local _, full = TeamRating.rate(player, 1500, 1500, 300, 0, options())
			local _, forgiven = TeamRating.rate(player, 1500, 1500, 300, 0, options({ LossFactor = 0.5 }))
			t.expect(forgiven).toBeCloseTo(full * 0.5, 1e-6)
			local _, capped = TeamRating.rate(player, 1500, 1500, 300, 1, options({ MaxDelta = 10 }))
			t.expect(capped).toBe(10)
			local settled = { Rating = 1500, Rd = 46, Volatility = 0.06 }
			local after = TeamRating.rate(settled, 1500, 1500, 50, 1, options())
			t.expect(after.Rd).toBeGreaterThanOrEqual(RankedConfig.Rating.MinRd)
			local ceiling = { Rating = 3895, Rd = 350, Volatility = 0.06 }
			t.expect((TeamRating.rate(ceiling, 1500, 1500, 350, 1, options())).Rating).toBe(RankedConfig.Rating.MaxRating)
		end)

		t.it("normalises margins per mode", function()
			t.expect(TeamRating.marginOf({ ModeData = { Margin = 12 }, Teams = {} })).toBeCloseTo(0.12, 1e-9)
			t.expect(TeamRating.marginOf({ Teams = { { TeamId = 1, Score = 10 }, { TeamId = 2, Score = 4 } } })).toBeCloseTo(0.6, 1e-9)
			t.expect(TeamRating.marginOf({ Teams = { { TeamId = 1, Score = 7 }, { TeamId = 2, Score = 7 } } })).toBe(0)
			t.expect(TeamRating.marginOf({ Teams = { { TeamId = 1, Score = 0 }, { TeamId = 2, Score = 0 } } })).toBe(0)
			t.expect(TeamRating.marginOf(nil)).toBe(0)
			local margin = RankedConfig.Margin
			t.expect(TeamRating.marginFactor(0, "TurfWar", margin)).toBe(margin.MinFactor)
			t.expect(TeamRating.marginFactor(0.25, "TurfWar", margin)).toBeCloseTo(margin.MaxFactor, 1e-9)
			t.expect(TeamRating.marginFactor(0.9, "TurfWar", margin)).toBeCloseTo(margin.MaxFactor, 1e-9)
			t.expect(TeamRating.marginFactor(0.25, "TeamDeathmatch", margin)).toBeCloseTo(1, 1e-9)
			t.expect(TeamRating.marginFactor(0.25, "SomethingElse", margin)).toBeCloseTo(1, 1e-9)
		end)
	end)
end
