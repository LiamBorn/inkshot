--!strict
-- Visible ranks (Shared/Ranked/Tiers): ladder, visible rating, points, promotion/demotion, ladder score.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Tiers = require(ReplicatedStorage.Shared.Ranked.Tiers)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local POINTS = RankedConfig.Points

local function rank(tier: number, division: number, points: number): Tiers.Visible
	return { Tier = tier, Division = division, Points = points }
end

return function(t: TestKit.Context)
	t.describe("Tiers ladder", function()
		t.it("indexes every division from Splash III to the top tier", function()
			t.expect(Tiers.count()).toBe(6)
			t.expect(Tiers.divisionCount()).toBe(16)
			t.expect(Tiers.index(1, 3)).toBe(0)
			t.expect(Tiers.index(1, 1)).toBe(2)
			t.expect(Tiers.index(3, 2)).toBe(7)
			t.expect(Tiers.index(6, 1)).toBe(15)
			t.expect(Tiers.index(0, 0)).toBeNil()
			t.expect(Tiers.index(6, 2)).toBeNil()
			for index = 0, 15 do
				local tier, division = Tiers.fromIndex(index)
				t.expect(Tiers.index(tier, division)).toBe(index)
			end
			local tier, division = Tiers.fromIndex(99)
			t.expect(tier).toBe(6)
			t.expect(division).toBe(1)
		end)

		t.it("maps visible ranks to ratings", function()
			t.expect(Tiers.visibleRating(rank(1, 3, 0))).toBe(900)
			t.expect(Tiers.visibleRating(rank(3, 2, 50))).toBeCloseTo(1500, 1e-9)
			t.expect(Tiers.visibleRating(rank(6, 1, 100))).toBeCloseTo(900 + 15 * 80 + 80, 1e-9)
			t.expect(Tiers.visibleRating(Tiers.unranked())).toBeNil()
		end)

		t.it("places a rating in its division, capped at the placement tier", function()
			t.expect(Tiers.placeFromRating(1500)).toEqual(rank(3, 2, 50))
			t.expect(Tiers.placeFromRating(500)).toEqual(rank(1, 3, 0))
			t.expect(Tiers.placeFromRating(3000)).toEqual(rank(5, 1, RankedConfig.Placement.MaxPoints))
			t.expect(Tiers.placeFromRating(1179)).toEqual(rank(2, 3, 48))
			t.expect(Tiers.placeFromRating(1019)).toEqual(rank(1, 2, 48))
		end)

		t.it("names ranks for display", function()
			t.expect(Tiers.displayName(rank(3, 2, 50))).toBe("Current II")
			t.expect(Tiers.displayName(rank(6, 1, 240))).toBe("Leviathan 240")
			t.expect(Tiers.displayName(Tiers.unranked())).toBe("Unranked")
			t.expect(Tiers.tierName(0)).toBe("Unranked")
			t.expect(Tiers.divisionName(3)).toBe("III")
		end)
	end)

	t.describe("Tiers points", function()
		t.it("gives base points when the rating matches the visible rank", function()
			local visible = rank(3, 2, 50)
			t.expect(Tiers.pointsDelta(visible, 1500, "Win", 1)).toBe(POINTS.Win)
			t.expect(Tiers.pointsDelta(visible, 1500, "Loss", 1)).toBe(-POINTS.Loss)
			t.expect(Tiers.pointsDelta(visible, 1500, "Draw", 1)).toBe(0)
			t.expect(Tiers.pointsDelta(visible, 1500, "Loss", 1, nil, POINTS.AbandonExtra)).toBe(-(POINTS.Loss + POINTS.AbandonExtra))
		end)

		t.it("converges the visible rank on the rating", function()
			local visible = rank(3, 2, 50)
			local strongWin = Tiers.pointsDelta(visible, 1600, "Win", 1)
			local strongLoss = Tiers.pointsDelta(visible, 1600, "Loss", 1)
			t.expect(strongWin).toBeGreaterThan(POINTS.Win)
			t.expect(-strongLoss).toBeLessThan(POINTS.Loss)
			t.expect(Tiers.pointsDelta(visible, 1600, "Draw", 1)).toBeGreaterThan(0)
			-- clamped factors
			t.expect(Tiers.pointsDelta(visible, 9999, "Win", 1)).toBe(math.floor(POINTS.Win * POINTS.MaxFactor + 0.5))
			t.expect(Tiers.pointsDelta(visible, 9999, "Loss", 1)).toBe(-math.floor(POINTS.Loss * POINTS.MinFactor + 0.5))
			t.expect(Tiers.pointsDelta(visible, 1500, "Win", 1.2)).toBe(24)
		end)

		t.it("promotes with capped carry-over and protection", function()
			local result = Tiers.applyPoints(rank(3, 3, 90), 60, 0)
			t.expect(result.Visible).toEqual(rank(3, 2, POINTS.PromotionCarryCap))
			t.expect(result.Promoted).toBe(true)
			t.expect(result.TierChanged).toBe(false)
			t.expect(result.Protection).toBe(POINTS.PromotionProtection)
			local across = Tiers.applyPoints(rank(3, 1, 95), 10, 0)
			t.expect(across.Visible).toEqual(rank(4, 3, 5))
			t.expect(across.TierChanged).toBe(true)
			local top = Tiers.applyPoints(rank(5, 1, 99), 20, 0)
			t.expect(top.Visible).toEqual(rank(6, 1, 19))
		end)

		t.it("demotes below zero unless protected or on the lowest division", function()
			local demoted = Tiers.applyPoints(rank(3, 2, 5), -20, 0)
			t.expect(demoted.Visible).toEqual(rank(3, 3, POINTS.DemotionPoints))
			t.expect(demoted.Demoted).toBe(true)
			local across = Tiers.applyPoints(rank(3, 3, 5), -20, 0)
			t.expect(across.Visible).toEqual(rank(2, 1, POINTS.DemotionPoints))
			t.expect(across.TierChanged).toBe(true)
			local shielded = Tiers.applyPoints(rank(3, 2, 5), -20, 2)
			t.expect(shielded.Visible).toEqual(rank(3, 2, 0))
			t.expect(shielded.Protected).toBe(true)
			t.expect(shielded.Protection).toBe(1)
			local abandon = Tiers.applyPoints(rank(3, 2, 5), -20, 2, nil, true)
			t.expect(abandon.Demoted).toBe(true)
			local floor = Tiers.applyPoints(rank(1, 3, 5), -20, 0)
			t.expect(floor.Visible).toEqual(rank(1, 3, 0))
			t.expect(floor.Demoted).toBe(false)
			local counted = Tiers.applyPoints(rank(3, 2, 50), 20, 3)
			t.expect(counted.Protection).toBe(2)
		end)

		t.it("keeps the top tier open-ended and demotes it into the tier below", function()
			local up = Tiers.applyPoints(rank(6, 1, 250), 30, 0)
			t.expect(up.Visible).toEqual(rank(6, 1, 280))
			t.expect(up.Promoted).toBe(false)
			local down = Tiers.applyPoints(rank(6, 1, 5), -20, 0)
			t.expect(down.Visible).toEqual(rank(5, 1, POINTS.DemotionPoints))
			t.expect(down.Demoted).toBe(true)
		end)

		t.it("orders leaderboards by an invertible ladder score", function()
			t.expect(Tiers.ladderScore(Tiers.unranked())).toBeNil()
			local previous = -1
			for index = 0, 15 do
				local tier, division = Tiers.fromIndex(index)
				for _, points in { 0, 50, 99 } do
					local visible = rank(tier, division, points)
					local score = Tiers.ladderScore(visible) :: number
					t.expect(score).toBeGreaterThan(previous)
					previous = score
					t.expect(Tiers.fromLadderScore(score)).toEqual(visible)
				end
			end
			t.expect(Tiers.fromLadderScore(Tiers.ladderScore(rank(6, 1, 777)) :: number)).toEqual(rank(6, 1, 777))
		end)
	end)
end
