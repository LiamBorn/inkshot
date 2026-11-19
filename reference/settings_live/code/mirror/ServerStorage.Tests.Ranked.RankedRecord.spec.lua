--!strict
-- Stored ranked records (RankedService/RankedRecord): repair, placements, rated matches, abandons,
-- idempotency, season soft reset + reward hook data.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local RankedRecord = require(ServerScriptService.Server.Services.RankedService.RankedRecord) :: any

local NOW = 1_790_000_000
local SEASON = 1
local POINTS = RankedConfig.Points

local function summary(matchId: string, outcome: string, extra: { [string]: any }?): any
	local base: { [string]: any } = {
		MatchId = matchId,
		ModeId = "TurfWar",
		Outcome = outcome,
		OwnMean = 1500,
		OppMean = 1500,
		OppRd = 200,
		MarginFactor = 1,
	}
	local more: { [string]: any } = extra or {}
	for key, value in more do
		base[key] = value
	end
	return base
end

-- A placed record at `visible` with a settled rating equal to its visible rating.
local function placedRecord(visible: Tiers.Visible): any
	local record = RankedRecord.new(SEASON, NOW)
	record.Visible = visible
	record.Placement = { Played = 5, Required = 5 }
	record.Rating = { Rating = Tiers.visibleRating(visible) :: number, Rd = 80, Volatility = 0.06 }
	return record
end

return function(t: TestKit.Context)
	t.describe("RankedRecord repair", function()
		t.it("creates a fresh record for missing or garbage data", function()
			local fresh, repaired = RankedRecord.reconcile(nil, SEASON, NOW)
			t.expect(repaired).toBe(true)
			t.expect(fresh.SeasonId).toBe(SEASON)
			t.expect(fresh.Rating.Rating).toBe(RankedConfig.Rating.Initial.Rating)
			t.expect(fresh.Visible.Tier).toBe(0)
			t.expect(fresh.Placement.Required).toBe(RankedConfig.Placement.Matches)
			local _, garbage = RankedRecord.reconcile("oops", SEASON, NOW)
			t.expect(garbage).toBe(true)
		end)

		t.it("clamps bad fields and drops unknown ones", function()
			local record = RankedRecord.reconcile({
				SeasonId = 1,
				Rating = { Rating = 0 / 0, Rd = 9999, Volatility = -1 },
				Visible = { Tier = 3, Division = 9, Points = 250 },
				Placement = { Played = 5, Required = 5 },
				Protection = 99,
				Season = { Matches = -3, Wins = 2.7 },
				RecentMatchIds = { "a", 5 :: any, "b" },
				Hacked = true,
			}, SEASON, NOW)
			t.expect(record.Rating.Rating).toBe(RankedConfig.Rating.Initial.Rating)
			t.expect(record.Rating.Rd).toBe(RankedConfig.Rating.MaxRd)
			t.expect(record.Rating.Volatility).toBeGreaterThan(0)
			t.expect(record.Visible).toEqual({ Tier = 3, Division = 3, Points = POINTS.PerDivision - 1 })
			t.expect(record.Protection).toBe(POINTS.PromotionProtection)
			t.expect(record.Season.Matches).toBe(0)
			t.expect(record.Season.Wins).toBe(2)
			t.expect(record.RecentMatchIds).toEqual({ "a", "b" })
			t.expect((record :: any).Hacked).toBeNil()
		end)

		t.it("re-opens placements for a placed record without a rank", function()
			local record = RankedRecord.reconcile({ Visible = { Tier = 0 }, Placement = { Played = 5, Required = 5 } }, SEASON, NOW)
			t.expect(record.Placement.Played).toBe(0)
			t.expect(record.Placement.Required).toBe(RankedConfig.Placement.ReturningMatches)
		end)
	end)

	t.describe("RankedRecord matches", function()
		t.it("plays placements, then shows the placed rank", function()
			local record = RankedRecord.new(SEASON, NOW)
			local change: any
			for index = 1, RankedConfig.Placement.Matches do
				record, change = RankedRecord.applyMatch(record, summary("m" .. index, "Win"), NOW + index * 600)
				t.expect(change).never.toBeNil()
				t.expect(change.PointsDelta).toBe(0)
			end
			t.expect(change.JustPlaced).toBe(true)
			t.expect(change.Before.Tier).toBe(0)
			t.expect(change.After.Tier).toBeGreaterThan(0)
			t.expect(record.Visible).toEqual(change.After)
			t.expect(record.Visible).toEqual(Tiers.placeFromRating(record.Rating.Rating))
			t.expect(record.Rating.Rating).toBeGreaterThan(RankedConfig.Rating.Initial.Rating)
			t.expect(record.Protection).toBe(POINTS.PromotionProtection)
			t.expect(record.Season.Wins).toBe(RankedConfig.Placement.Matches)
			t.expect(record.Season.PeakLadder).toBe(Tiers.ladderScore(record.Visible))
		end)

		t.it("applies a MatchId only once", function()
			local record = RankedRecord.new(SEASON, NOW)
			local once, change = RankedRecord.applyMatch(record, summary("same", "Win"), NOW)
			local twice, again = RankedRecord.applyMatch(once, summary("same", "Win"), NOW + 5)
			t.expect(change).never.toBeNil()
			t.expect(again).toBeNil()
			t.expect(twice.Season.Matches).toBe(1)
			t.expect(twice.Rating.Rating).toBe(once.Rating.Rating)
			local capped = once
			for index = 1, RankedConfig.AntiFarm.RecentMatchMemory + 5 do
				capped = RankedRecord.applyMatch(capped, summary("x" .. index, "Draw"), NOW + index)
			end
			t.expect(#capped.RecentMatchIds).toBe(RankedConfig.AntiFarm.RecentMatchMemory)
		end)

		t.it("moves rank points after placements and promotes", function()
			local record = placedRecord({ Tier = 3, Division = 2, Points = 90 })
			local won, change = RankedRecord.applyMatch(record, summary("w1", "Win"), NOW)
			t.expect(change.PointsDelta).toBeGreaterThanOrEqual(POINTS.Win)
			t.expect(change.Promoted).toBe(true)
			t.expect(won.Visible.Division).toBe(1)
			t.expect(won.Protection).toBe(POINTS.PromotionProtection)
			t.expect(won.Season.Wins).toBe(1)
			t.expect(won.Career.Wins).toBe(1)
			local lost, lossChange = RankedRecord.applyMatch(placedRecord({ Tier = 3, Division = 2, Points = 50 }), summary("l1", "Loss"), NOW)
			t.expect(lossChange.PointsDelta).toBeLessThan(0)
			t.expect(lost.Visible.Points).toBe(50 + lossChange.PointsDelta)
			t.expect(lost.Rating.Rating).toBeLessThan(Tiers.visibleRating({ Tier = 3, Division = 2, Points = 50 }) :: number)
		end)

		t.it("forgives losses and withholds gains when asked", function()
			local base = placedRecord({ Tier = 3, Division = 2, Points = 50 })
			local _, full = RankedRecord.applyMatch(base, summary("f", "Loss"), NOW)
			local _, forgiven = RankedRecord.applyMatch(base, summary("g", "Loss", { LossFactor = 0.5 }), NOW)
			t.expect(forgiven.LossForgiven).toBe(true)
			t.expect(math.abs(forgiven.PointsDelta)).toBeLessThan(math.abs(full.PointsDelta))
			t.expect(math.abs(forgiven.RatingAfter - forgiven.RatingBefore)).toBeLessThan(math.abs(full.RatingAfter - full.RatingBefore))
			local noGain, flagged = RankedRecord.applyMatch(base, summary("h", "Win", { GainFactor = 0 }), NOW)
			t.expect(flagged.PointsDelta).toBe(0)
			t.expect(noGain.Rating.Rating).toBeCloseTo(base.Rating.Rating, 1e-9)
		end)

		t.it("rates an abandon as a loss with extra points, no protection and a lockout", function()
			local record = placedRecord({ Tier = 3, Division = 2, Points = 5 })
			record.Protection = 3
			local after, change = RankedRecord.applyMatch(record, summary("a1", "Win", { Abandon = true }), NOW)
			t.expect(change.Outcome).toBe("Loss")
			t.expect(change.Abandon).toBe(true)
			t.expect(change.Demoted).toBe(true)
			t.expect(change.PenaltySeconds).toBe(RankedConfig.Abandon.Cooldowns[1])
			t.expect(after.Penalty.Until).toBe(NOW + RankedConfig.Abandon.Cooldowns[1])
			t.expect(after.Season.Abandons).toBe(1)
			t.expect(after.Career.Abandons).toBe(1)
			t.expect(after.Season.Losses).toBe(1)
			local _, normal = RankedRecord.applyMatch(placedRecord({ Tier = 3, Division = 2, Points = 50 }), summary("n", "Loss"), NOW)
			local _, left = RankedRecord.applyMatch(placedRecord({ Tier = 3, Division = 2, Points = 50 }), summary("n", "Loss", { Abandon = true }), NOW)
			t.expect(left.PointsDelta).toBeLessThan(normal.PointsDelta)
		end)

		t.it("grows the deviation of an inactive player before rating them", function()
			local active = placedRecord({ Tier = 3, Division = 2, Points = 50 })
			active.LastMatchAt = NOW - 3600
			local idle = placedRecord({ Tier = 3, Division = 2, Points = 50 })
			idle.LastMatchAt = NOW - 120 * 86400
			local _, activeChange = RankedRecord.applyMatch(active, summary("i1", "Win"), NOW)
			local _, idleChange = RankedRecord.applyMatch(idle, summary("i2", "Win"), NOW)
			t.expect(idleChange.RatingAfter - idleChange.RatingBefore).toBeGreaterThan(activeChange.RatingAfter - activeChange.RatingBefore)
		end)
	end)

	t.describe("RankedRecord seasons", function()
		t.it("stamps new records and leaves the current season alone", function()
			local fresh = RankedRecord.new(0, NOW)
			local stamped, info = RankedRecord.prepare(fresh, 2, NOW)
			t.expect(stamped.SeasonId).toBe(2)
			t.expect(info.RolledOver).toBe(false)
			local same, sameInfo = RankedRecord.prepare(stamped, 2, NOW)
			t.expect(sameInfo.Changed).toBe(false)
			t.expect(same).toEqual(stamped)
		end)

		t.it("soft-resets into a new season, archives it and queues the peak-tier reward", function()
			local record = placedRecord({ Tier = 5, Division = 2, Points = 40 })
			record.Rating.Rating = 2100
			record.Season.Matches = 30
			record.Season.Wins = 18
			record.Season.PeakLadder = Tiers.ladderScore({ Tier = 5, Division = 1, Points = 10 }) :: number
			record.Career.Matches = 30
			local rolled, info = RankedRecord.prepare(record, 2, NOW)
			t.expect(info.RolledOver).toBe(true)
			t.expect(info.Reward).toEqual({ SeasonId = 1, Tier = 5 })
			t.expect(rolled.SeasonId).toBe(2)
			t.expect(rolled.Visible.Tier).toBe(0)
			t.expect(rolled.Protection).toBe(0)
			t.expect(rolled.Placement).toEqual({ Played = 0, Required = RankedConfig.Placement.ReturningMatches })
			t.expect(rolled.Season.Matches).toBe(0)
			t.expect(rolled.Career.Matches).toBe(30)
			local reset = RankedConfig.SoftReset
			t.expect(rolled.Rating.Rating).toBeCloseTo(reset.Mean + (2100 - reset.Mean) * reset.Carry, 1e-9)
			t.expect(#rolled.History).toBe(1)
			t.expect(rolled.History[1].SeasonId).toBe(1)
			t.expect(rolled.History[1].Final).toEqual({ Tier = 5, Division = 2, Points = 40 })
			t.expect(#rolled.PendingRewards).toBe(1)
			local claimed = RankedRecord.claimRewards(rolled, { 1 })
			t.expect(#claimed.PendingRewards).toBe(0)
		end)

		t.it("gives no reward to players who never placed", function()
			local record = RankedRecord.new(SEASON, NOW)
			record.Season.Matches = 2
			local rolled, info = RankedRecord.prepare(record, 2, NOW)
			t.expect(info.Reward).toBeNil()
			t.expect(#rolled.PendingRewards).toBe(0)
			t.expect(rolled.Placement.Required).toBe(RankedConfig.Placement.ReturningMatches)
			local idle, idleInfo = RankedRecord.prepare(RankedRecord.new(SEASON, NOW), 2, NOW)
			t.expect(idleInfo.RolledOver).toBe(true)
			t.expect(idle.Placement.Required).toBe(RankedConfig.Placement.Matches)
			t.expect(#idle.History).toBe(0)
		end)
	end)
end
