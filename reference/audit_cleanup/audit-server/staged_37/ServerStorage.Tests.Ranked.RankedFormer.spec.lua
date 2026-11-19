--!strict
-- Ranked match formation (RankedService/RankedFormer): rating windows, balanced teams, parties,
-- full lobbies (no bots) and Studio DevRanked bot fill.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Search = require(ServerScriptService.Server.Services.RankedService.Search) -- (audit 2026-11-13, round 4: shared#37) server only
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local RankedFormer = require(ServerScriptService.Server.Services.RankedService.RankedFormer) :: any

local NOW = 10_000
local SHAPE = { QueueId = "RankedTurfWar", ModeId = "TurfWar", TeamSize = 4, MaxPlayers = 8 }
local NO_BOTS = { BotFill = false, BotFillAfter = 0, BotRating = 1500 }
local DEV = { BotFill = true, BotFillAfter = 0, BotRating = 1500 }

local nextUser = 0

local function entry(ratings: { number }, waited: number, id: string?): any
	local userIds: { number } = {}
	local byUser: { [number]: number } = {}
	for _, rating in ratings do
		nextUser += 1
		table.insert(userIds, nextUser)
		byUser[nextUser] = rating
	end
	return {
		EntryId = id or ("E" .. tostring(nextUser)),
		UserIds = userIds,
		EnqueuedAt = NOW - waited,
		Rating = Search.partyRating(ratings),
		Ratings = byUser,
	}
end

local function solos(ratings: { number }, waited: number): { any }
	local list = {}
	for index, rating in ratings do
		table.insert(list, entry({ rating }, waited + index * 0.01))
	end
	return list
end

local function teamOf(plan: any, userIds: { number }): { number }
	local teams: { number } = {}
	for _, userId in userIds do
		table.insert(teams, plan.Assignments[userId])
	end
	return teams
end

return function(t: TestKit.Context)
	t.describe("RankedFormer", function()
		t.it("forms a balanced 4v4 from eight close solos", function()
			local list = solos({ 1500, 1520, 1480, 1510, 1490, 1530, 1470, 1500 }, 5)
			local plan = RankedFormer.Form(SHAPE, list, NOW, NO_BOTS)
			t.expect(plan).never.toBeNil()
			t.expect(plan.HumanCount).toBe(8)
			t.expect(plan.BotSlots).toBe(0)
			local counts = { 0, 0 }
			for _, teamId in plan.Assignments do
				counts[teamId] += 1
			end
			t.expect(counts).toEqual({ 4, 4 })
			t.expect(plan.Gap).toBeLessThan(10)
			t.expect(#plan.EntryIds).toBe(8)
		end)

		t.it("never starts a real ranked match without a full lobby of humans", function()
			t.expect(RankedFormer.Form(SHAPE, solos({ 1500, 1500, 1500, 1500, 1500, 1500, 1500 }, 200), NOW, NO_BOTS)).toBeNil()
		end)

		t.it("bot-fills Studio DevRanked matches", function()
			local plan = RankedFormer.Form(SHAPE, solos({ 1500 }, 1), NOW, DEV)
			t.expect(plan).never.toBeNil()
			t.expect(plan.HumanCount).toBe(1)
			t.expect(plan.BotSlots).toBe(7)
			local waiting = RankedFormer.Form(SHAPE, solos({ 1500 }, 1), NOW, { BotFill = true, BotFillAfter = 30, BotRating = 1500 })
			t.expect(waiting).toBeNil()
			-- a strong player cannot be balanced against fixed-rating bots: no team-gap check
			local strong = RankedFormer.Form(SHAPE, solos({ 2100 }, 0), NOW, DEV)
			t.expect(strong).never.toBeNil()
			t.expect(strong.Gap).toBeGreaterThan(Search.teamGap(0))
		end)

		t.it("keeps far-apart ratings apart until the windows have widened", function()
			local fresh = {}
			for _, item in solos({ 1000, 1000, 1000, 1000 }, 1) do
				table.insert(fresh, item)
			end
			for _, item in solos({ 2000, 2000, 2000, 2000 }, 1) do
				table.insert(fresh, item)
			end
			t.expect(RankedFormer.Form(SHAPE, fresh, NOW, NO_BOTS)).toBeNil()
			for _, item in fresh do
				item.EnqueuedAt = NOW - RankedConfig.Search.UnboundedAfter - 1
			end
			local late = RankedFormer.Form(SHAPE, fresh, NOW, NO_BOTS)
			t.expect(late).never.toBeNil()
			-- balanced: two low and two high players on each team
			t.expect(late.Gap).toBeLessThan(1)
		end)

		t.it("matches players within each other's windows", function()
			local list = solos({ 1500, 1540, 1460, 1520, 1480, 1560, 1440, 1500 }, 2)
			t.expect(RankedFormer.Form(SHAPE, list, NOW, NO_BOTS)).never.toBeNil()
			-- one player 400 above the rest waits until their windows reach each other
			local outlier = solos({ 1500, 1500, 1500, 1500, 1500, 1500, 1500 }, 2)
			table.insert(outlier, entry({ 1900 }, 2))
			t.expect(RankedFormer.Form(SHAPE, outlier, NOW, NO_BOTS)).toBeNil()
		end)

		t.it("never splits parties and balances around them", function()
			local party = entry({ 1500, 1520, 1480, 1500 }, 10, "PARTY")
			local list = { party }
			for _, item in solos({ 1500, 1510, 1490, 1500 }, 5) do
				table.insert(list, item)
			end
			local plan = RankedFormer.Form(SHAPE, list, NOW, NO_BOTS)
			t.expect(plan).never.toBeNil()
			local teams = teamOf(plan, party.UserIds)
			t.expect(teams[1]).toBe(teams[2])
			t.expect(teams[1]).toBe(teams[3])
			t.expect(teams[1]).toBe(teams[4])
			local threes = { entry({ 1500, 1500, 1500 }, 9, "A"), entry({ 1500, 1500, 1500 }, 8, "B") }
			for _, item in solos({ 1500, 1500 }, 5) do
				table.insert(threes, item)
			end
			local mixed = RankedFormer.Form(SHAPE, threes, NOW, NO_BOTS)
			t.expect(mixed).never.toBeNil()
			local a, b = teamOf(mixed, threes[1].UserIds), teamOf(mixed, threes[2].UserIds)
			t.expect(a[1]).never.toBe(b[1])
		end)

		t.it("refuses a split whose team means are too far apart for the wait", function()
			-- two full parties 70 apart: inside each other's windows (79 after 1 s), but the only
			-- split (party vs party) is above the 1 s team gap (62)
			local list = { entry({ 1535, 1535, 1535, 1535 }, 1, "HIGH"), entry({ 1465, 1465, 1465, 1465 }, 1, "LOW") }
			t.expect(Search.compatible(list[1].Rating, 1, list[2].Rating, 1)).toBe(true)
			t.expect(Search.teamGap(1)).toBeLessThan(70)
			t.expect(RankedFormer.Form(SHAPE, list, NOW, NO_BOTS)).toBeNil()
			for _, item in list do
				item.EnqueuedAt = NOW - 10
			end
			local plan = RankedFormer.Form(SHAPE, list, NOW, NO_BOTS)
			t.expect(plan).never.toBeNil()
			t.expect(plan.Gap).toBeCloseTo(70, 1e-9)
		end)

		t.it("is deterministic", function()
			local list = solos({ 1500, 1520, 1480, 1510, 1490, 1530, 1470, 1500 }, 5)
			local a = RankedFormer.Form(SHAPE, list, NOW, NO_BOTS)
			local b = RankedFormer.Form(SHAPE, list, NOW, NO_BOTS)
			t.expect(a.Assignments).toEqual(b.Assignments)
			t.expect(a.EntryIds).toEqual(b.EntryIds)
		end)
	end)
end
