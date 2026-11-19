--!strict
-- Search expansion (Shared/Ranked/Search), party rank-spread rules (PartyRules), abandon penalties (Penalty).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartyRules = require(game:GetService("ServerScriptService").Server.Services.RankedService.PartyRules) -- (audit 2026-11-13, round 4: shared#37) server only
local Penalty = require(game:GetService("ServerScriptService").Server.Services.RankedService.Penalty) -- (audit 2026-11-13, round 4: shared#37) server only
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Search = require(game:GetService("ServerScriptService").Server.Services.RankedService.Search) -- (audit 2026-11-13, round 4: shared#37) server only
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SEARCH = RankedConfig.Search
local REASONS = RankedConfig.Reasons

local function placed(tier: number, division: number, rating: number): PartyRules.MemberRank
	return { Placed = true, Tier = tier, Division = division, Rating = rating }
end

local function placing(rating: number): PartyRules.MemberRank
	return { Placed = false, Tier = 0, Division = 0, Rating = rating }
end

return function(t: TestKit.Context)
	t.describe("Search expansion", function()
		t.it("widens the rating window with waiting time", function()
			t.expect(Search.window(0)).toBe(SEARCH.InitialWindow)
			t.expect(Search.window(10)).toBe(SEARCH.InitialWindow + 10 * SEARCH.GrowthPerSecond)
			t.expect(Search.window(-5)).toBe(SEARCH.InitialWindow)
			t.expect(Search.window(SEARCH.UnboundedAfter - 1)).toBe(SEARCH.MaxWindow)
			t.expect(Search.window(SEARCH.UnboundedAfter)).toBe(math.huge)
			local previous = -1
			for waited = 0, 400, 10 do
				local window = Search.window(waited)
				t.expect(window >= previous).toBe(true)
				previous = window
			end
			t.expect(Search.teamGap(0)).toBe(SEARCH.InitialTeamGap)
			t.expect(Search.teamGap(SEARCH.UnboundedAfter - 1)).toBe(SEARCH.MaxTeamGap)
			t.expect(Search.teamGap(SEARCH.UnboundedAfter)).toBe(math.huge)
		end)

		t.it("matches two searches only when each accepts the other", function()
			t.expect(Search.compatible(1500, 0, 1560, 0)).toBe(true)
			t.expect(Search.compatible(1500, 0, 1600, 0)).toBe(false)
			-- an old low search does not drag a fresh high one down
			t.expect(Search.compatible(1300, 120, 1700, 0)).toBe(false)
			t.expect(Search.compatible(1300, 120, 1700, 90)).toBe(true)
			t.expect(Search.compatible(900, SEARCH.UnboundedAfter, 2500, SEARCH.UnboundedAfter)).toBe(true)
		end)

		t.it("rates parties a little above their mean", function()
			t.expect(Search.partyRating({ 1500 })).toBe(1500)
			local party = RankedConfig.Party
			t.expect(Search.partyRating({ 1500, 1700 })).toBeCloseTo(1600 + 100 * party.MaxWeight + party.PremadeBonus, 1e-9)
		end)
	end)

	t.describe("Party rank-spread rules", function()
		t.it("accepts solos and close parties", function()
			t.expect((PartyRules.check({ placed(6, 1, 2400) }))).toBe(true)
			t.expect((PartyRules.check({ placed(3, 2, 1500), placed(3, 1, 1560), placed(2, 3, 1150) }))).toBe(true)
		end)

		t.it("refuses parties spread over more than two tiers", function()
			-- Ripple III (index 3) + Tsunami III (index 12): 9 divisions apart
			local ok, reason = PartyRules.check({ placed(2, 3, 1150), placed(5, 3, 1880) })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe(REASONS.RankSpread)
			-- exactly MaxDivisionSpread is fine
			t.expect((PartyRules.check({ placed(2, 3, 1150), placed(4, 3, 1620) }))).toBe(true)
		end)

		t.it("uses the rating spread while someone is in placements", function()
			t.expect((PartyRules.check({ placing(1500), placed(3, 2, 1500) }))).toBe(true)
			local ok, reason = PartyRules.check({ placing(1000), placed(4, 1, 1700) })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe(REASONS.RankSpread)
		end)

		t.it("limits party sizes, especially at the top tier", function()
			local ok, reason = PartyRules.check({ placed(3, 2, 1500), placed(3, 2, 1500), placed(3, 2, 1500), placed(3, 2, 1500), placed(3, 2, 1500) })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe(REASONS.PartyTooLarge)
			t.expect((PartyRules.check({ placed(6, 1, 2200), placed(5, 1, 2050) }))).toBe(true)
			local topOk, topReason = PartyRules.check({ placed(6, 1, 2200), placed(5, 1, 2050), placed(5, 2, 1980) })
			t.expect(topOk).toBe(false)
			t.expect(topReason).toBe(REASONS.PartyTooLarge)
		end)
	end)

	t.describe("Abandon penalties", function()
		local HOUR = 3600
		local cooldowns = RankedConfig.Abandon.Cooldowns

		t.it("escalates the queue lockout with recent abandons", function()
			local state = Penalty.new()
			local lockout: number
			state, lockout = Penalty.apply(state, 1000)
			t.expect(lockout).toBe(cooldowns[1])
			t.expect(state.Until).toBe(1000 + cooldowns[1])
			t.expect(Penalty.remaining(state, 1000 + 60)).toBe(cooldowns[1] - 60)
			state, lockout = Penalty.apply(state, 1000 + 10)
			t.expect(lockout).toBe(cooldowns[2])
			for _ = 1, 10 do
				state, lockout = Penalty.apply(state, 1000 + 20)
			end
			t.expect(lockout).toBe(cooldowns[#cooldowns])
			t.expect(state.Total).toBe(12)
		end)

		t.it("forgives old abandons and never shortens a lockout", function()
			local state = Penalty.new()
			state = Penalty.apply(state, 0)
			state = Penalty.apply(state, 10)
			local halfLives = 10 * RankedConfig.Abandon.HalfLifeHours * HOUR
			t.expect(Penalty.recent(state, halfLives)).toBeLessThan(0.01)
			local later, lockout = Penalty.apply(state, halfLives)
			t.expect(lockout).toBe(cooldowns[1])
			t.expect(later.Until).toBe(halfLives + cooldowns[1])
			local long = { Until = 50000, Recent = 0, LastAt = 0, Total = 0 }
			t.expect((Penalty.apply(long, 100)).Until).toBe(50000)
			t.expect(Penalty.remaining(later, later.Until + 5)).toBe(0)
		end)
	end)
end
