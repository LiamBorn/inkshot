--!strict
-- MatchFormer (Chat 21): team packing (parties never split), bot fill, search expansion, free-for-all,
-- duels, map choice and the MatchSettings handed to MatchService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local MatchFormer = require(Services.MatchmakingService.MatchFormer)
local QueueTypes = require(Services.QueueService.QueueTypes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type QueueEntry = QueueTypes.QueueEntry

local TURF = QueueConfig.Playlists.QuickTurfWar
local FFA = QueueConfig.Playlists.QuickFreeForAll
local DUEL = QueueConfig.Playlists.Duels1v1
local NOW = 1000

local function entry(id: string, userIds: { number }, enqueuedAt: number, partyId: string?): QueueEntry
	return {
		EntryId = id,
		QueueId = "QuickTurfWar",
		PartyId = partyId,
		LeaderUserId = userIds[1],
		UserIds = userIds,
		EnqueuedAt = enqueuedAt,
		SourceJobId = nil,
	}
end

local function solos(count: number, enqueuedAt: number): { QueueEntry }
	local list: { QueueEntry } = {}
	for userId = 1, count do
		table.insert(list, entry("S:" .. userId, { userId }, enqueuedAt + userId * 0.01))
	end
	return list
end

local function teamSizes(plan: MatchFormer.Plan): { number }
	local sizes: { number } = table.create(plan.TeamCount, 0)
	for _, teamId in plan.Assignments do
		if teamId > 0 then
			sizes[teamId] += 1
		end
	end
	return sizes
end

return function(t: TestKit.Context)
	t.describe("search expansion", function()
		t.it("lowers the humans needed as the oldest search ages", function()
			t.expect(MatchFormer.RequiredHumans(TURF, 0)).toBe(8)
			t.expect(MatchFormer.RequiredHumans(TURF, 14.9)).toBe(8)
			t.expect(MatchFormer.RequiredHumans(TURF, 15)).toBe(4)
			t.expect(MatchFormer.RequiredHumans(TURF, 30)).toBe(1)
			t.expect(MatchFormer.RequiredHumans(DUEL, 0)).toBe(2)
			t.expect(MatchFormer.RequiredHumans(DUEL, 20)).toBe(1)
		end)

		t.it("needs a full lobby when the playlist has no bot fill", function()
			local noBots = table.clone(TURF) :: any
			noBots.BotFill = false
			t.expect(MatchFormer.RequiredHumans(noBots, 9999)).toBe(8)
			t.expect(MatchFormer.SecondsUntilStart(noBots, 9999, 7)).toBeNil()
			t.expect(MatchFormer.SecondsUntilStart(noBots, 0, 8)).toBe(0)
		end)

		t.it("estimates the seconds until a search can start", function()
			t.expect(MatchFormer.SecondsUntilStart(TURF, 0, 1)).toBe(30)
			t.expect(MatchFormer.SecondsUntilStart(TURF, 0, 4)).toBe(15)
			t.expect(MatchFormer.SecondsUntilStart(TURF, 20, 4)).toBe(0)
			t.expect(MatchFormer.SecondsUntilStart(TURF, 5, 8)).toBe(0)
		end)
	end)

	t.describe("formation", function()
		t.it("starts a full 4v4 immediately with evenly split teams and no bots", function()
			local plan = MatchFormer.Form(TURF, solos(8, NOW), NOW) :: MatchFormer.Plan
			t.expect(plan).never.toBeNil()
			t.expect(plan.HumanCount).toBe(8)
			t.expect(plan.BotSlots).toBe(0)
			t.expect(plan.ModeId).toBe("TurfWar")
			t.expect(teamSizes(plan)).toEqual({ 4, 4 })
		end)

		t.it("waits for humans, then fills with bots as the search expands", function()
			local entries = solos(3, NOW)
			t.expect(MatchFormer.Form(TURF, entries, NOW + 10)).toBeNil()
			t.expect(MatchFormer.Form(TURF, entries, NOW + 20)).toBeNil() -- 3 < 4 at the 15 s stage
			local plan = MatchFormer.Form(TURF, entries, NOW + 31) :: MatchFormer.Plan
			t.expect(plan).never.toBeNil()
			t.expect(plan.HumanCount).toBe(3)
			t.expect(plan.BotSlots).toBe(5)
			t.expect(plan.BotFill).toBe(true)
			t.expect(teamSizes(plan)).toEqual({ 2, 1 })
			t.expect(plan.OldestWait).toBeCloseTo(30.99, 1e-6)
		end)

		t.it("starts a half lobby at the middle stage", function()
			local plan = MatchFormer.Form(TURF, solos(4, NOW), NOW + 16) :: MatchFormer.Plan
			t.expect(plan).never.toBeNil()
			t.expect(teamSizes(plan)).toEqual({ 2, 2 })
			t.expect(plan.BotSlots).toBe(4)
		end)

		t.it("never splits parties and keeps them on one team", function()
			local entries = {
				entry("P:A", { 1, 2, 3, 4 }, NOW, "A"),
				entry("P:B", { 5, 6, 7 }, NOW + 1, "B"),
				entry("S:8", { 8 }, NOW + 2),
			}
			local plan = MatchFormer.Form(TURF, entries, NOW + 2) :: MatchFormer.Plan
			t.expect(plan).never.toBeNil()
			for userId = 1, 4 do
				t.expect(plan.Assignments[userId]).toBe(1)
			end
			for userId = 5, 8 do
				t.expect(plan.Assignments[userId]).toBe(2)
			end
		end)

		t.it("takes the oldest groups first and skips a party that does not fit", function()
			local entries = {
				entry("P:A", { 1, 2, 3 }, NOW, "A"),
				entry("P:B", { 4, 5, 6 }, NOW + 1, "B"),
				entry("P:C", { 7, 8 }, NOW + 2, "C"),
				entry("S:9", { 9 }, NOW + 3),
				entry("S:10", { 10 }, NOW + 4),
				entry("S:11", { 11 }, NOW + 5),
			}
			local plan = MatchFormer.Form(TURF, entries, NOW + 5) :: MatchFormer.Plan
			t.expect(plan).never.toBeNil()
			t.expect(plan.EntryIds).toEqual({ "P:A", "P:B", "S:9", "S:10" })
			t.expect(plan.HumanCount).toBe(8)
			t.expect(plan.Assignments[7]).toBeNil()
			t.expect(plan.Assignments[11]).toBeNil()
			t.expect(teamSizes(plan)).toEqual({ 4, 4 })
		end)

		t.it("caps the match at MaxPlayers, oldest first", function()
			local plan = MatchFormer.Form(TURF, solos(10, NOW), NOW) :: MatchFormer.Plan
			t.expect(plan.HumanCount).toBe(8)
			t.expect(plan.Assignments[9]).toBeNil()
			t.expect(plan.Assignments[10]).toBeNil()
		end)

		t.it("puts everyone on TeamId 0 in free-for-all", function()
			local plan = MatchFormer.Form(FFA, solos(8, NOW), NOW) :: MatchFormer.Plan
			t.expect(plan).never.toBeNil()
			t.expect(plan.TeamCount).toBe(0)
			for userId = 1, 8 do
				t.expect(plan.Assignments[userId]).toBe(0)
			end
			t.expect(MatchFormer.Form(FFA, solos(3, NOW), NOW + 1)).toBeNil()
			t.expect((MatchFormer.Form(FFA, solos(3, NOW), NOW + 31) :: MatchFormer.Plan).BotSlots).toBe(5)
		end)

		t.it("forms duels 1v1 and falls back to a bot after the duel expansion", function()
			local plan = MatchFormer.Form(DUEL, solos(2, NOW), NOW) :: MatchFormer.Plan
			t.expect(plan).never.toBeNil()
			t.expect(teamSizes(plan)).toEqual({ 1, 1 })
			t.expect(MatchFormer.Form(DUEL, solos(1, NOW), NOW + 10)).toBeNil()
			local vsBot = MatchFormer.Form(DUEL, solos(1, NOW), NOW + 21) :: MatchFormer.Plan
			t.expect(vsBot.BotSlots).toBe(1)
		end)

		t.it("forms nothing from nothing or from non-queueable playlists", function()
			t.expect(MatchFormer.Form(TURF, {}, NOW)).toBeNil()
			t.expect(MatchFormer.Form(QueueConfig.Playlists.Custom, solos(8, NOW), NOW)).toBeNil()
		end)

		-- Chat 28 (handoff 22 §7): RankedService forms ranked matches, matchmaking's pass skips them.
		t.it("the formation pass forms queueable unranked playlists only (Studio-only ones in Studio)", function()
			local playlists = QueueConfig.Playlists
			t.expect(MatchFormer.Forms(playlists.QuickTurfWar, false)).toBe(true)
			t.expect(MatchFormer.Forms(playlists.Duels1v1, false)).toBe(true)
			t.expect(MatchFormer.Forms(playlists.Custom, true)).toBe(false)
			t.expect(MatchFormer.Forms(playlists.RankedTurfWar, false)).toBe(false)
			t.expect(MatchFormer.Forms(playlists.RankedTeamDeathmatch, true)).toBe(false)
			t.expect(MatchFormer.Forms(playlists.DevRanked, true)).toBe(false)
			t.expect(MatchFormer.Forms(playlists.DevTurfWar, true)).toBe(true)
			t.expect(MatchFormer.Forms(playlists.DevTurfWar, false)).toBe(false)
			for _, playlist in playlists do
				if playlist.Ranked == true then
					t.expect(MatchFormer.Forms(playlist, true)).toBe(false)
				end
			end
		end)
	end)

	t.describe("maps and settings", function()
		t.it("avoids repeating the previous map when there is a choice", function()
			local rng = Random.new(7)
			for _ = 1, 20 do
				t.expect(MatchFormer.PickMap({ "A", "B" }, rng, "A")).toBe("B")
			end
			t.expect(MatchFormer.PickMap({ "A" }, rng, "A")).toBe("A")
			t.expect(MatchFormer.PickMap({}, rng, nil)).toBeNil()
		end)

		t.it("is deterministic for a seed", function()
			local first, second = Random.new(42), Random.new(42)
			local maps = { "A", "B", "C", "D" }
			for _ = 1, 10 do
				t.expect(MatchFormer.PickMap(maps, first, nil)).toBe(MatchFormer.PickMap(maps, second, nil))
			end
		end)

		t.it("builds the MatchSettings for MatchService:StartMatch", function()
			local plan = MatchFormer.Form(TURF, solos(3, NOW), NOW + 31) :: MatchFormer.Plan
			local settings = MatchFormer.BuildSettings(plan, "TestArena", TURF, "Dusk")
			t.expect(settings.ModeId).toBe("TurfWar")
			t.expect(settings.MapId).toBe("TestArena")
			t.expect(settings.BotFill).toBe(true)
			t.expect(settings.BotDifficulty).toBe(TURF.BotDifficulty)
			t.expect(settings.TimeOfDay).toBe("Dusk")
			t.expect(settings.Ranked).toBe(false)
			t.expect(settings.FriendlyFire).toBe(false)
			t.expect(settings.SpecialsEnabled).toBe(true)
			t.expect(settings.Duration).toBeNil()
			t.expect(settings.TeamAssignments).toEqual(plan.Assignments)
			t.expect(settings.TeamAssignments).never.toBe(plan.Assignments) -- a copy
		end)

		t.it("sends no team map for free-for-all (ModeService rejects one)", function()
			local plan = MatchFormer.Form(FFA, solos(8, NOW), NOW) :: MatchFormer.Plan
			local settings = MatchFormer.BuildSettings(plan, "TestArena", FFA, "Day")
			t.expect(settings.ModeId).toBe("FreeForAll")
			t.expect(settings.TeamAssignments).toBeNil()
		end)
	end)
end
