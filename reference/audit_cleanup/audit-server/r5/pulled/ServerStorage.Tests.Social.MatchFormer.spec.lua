--!strict
-- MatchFormer (Chat 21): team packing (parties never split), bot fill, search expansion, free-for-all,
-- duels, map choice and the MatchSettings handed to MatchService.
-- (matchmaking 2026-10-20) + the arcade human cap (Playlist.MaxHumans), the Duels' competitive fill switch, and
-- TeamSize in the settings (a queued 1v1 fills to 1v1). The generic expansion cases use playlists built here,
-- because the live Duels / FFA playlists now start at once (QueueConfig COMPETITIVE_FILL / arcade).
-- (real players first 2026-11-06) The live Duels and arcade playlists wait RealPlayerWait s for a real opponent (two
-- sides with a human, or a match full of humans, start at once); the spec-built variants switch that off.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local MatchFormer = require(Services.MatchmakingService.MatchFormer)
local QueueTypes = require(Services.QueueService.QueueTypes)
local FillPlan = require(ServerScriptService.Server.Bots.FillPlan)
local DuelMode = require(ServerScriptService.Server.Modes.DuelMode)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type QueueEntry = QueueTypes.QueueEntry

local TURF = QueueConfig.Playlists.QuickTurfWar
local NOW = 1000

-- (matchmaking 2026-10-20) a playlist like `base` with `changes` applied (the live ones are frozen)
local function variant(base: any, changes: { [string]: any }): any
	local copy = table.clone(base)
	for key, value in changes do
		copy[key] = value
	end
	if changes.MaxHumans == false then
		copy.MaxHumans = nil
	end
	if changes.RealPlayerWait == false then -- (2026-11-06) no wait for a real opponent
		copy.RealPlayerWait = nil
	end
	return copy
end

-- Free-for-all without the arcade cap (8 humans, the quick-play expansion), and the duel with plan D4's expansion
-- (humans only for 20 s, then bots): the cases below were written for these rules.
local FFA = variant(QueueConfig.Playlists.QuickFreeForAll, {
	MaxHumans = false,
	JoinInProgress = false,
	RealPlayerWait = false,
	SearchExpansion = {
		{ After = 0, MinHumansFraction = 1 },
		{ After = 15, MinHumansFraction = 0.5 },
		{ After = 30, MinHumansFraction = 0 },
	},
})
local DUEL = variant(QueueConfig.Playlists.Duels1v1, {
	SearchExpansion = { { After = 0, MinHumansFraction = 1 }, { After = 20, MinHumansFraction = 0 } },
	BotFill = true,
	RealPlayerWait = false,
})
-- (real players first 2026-11-06) the live wait for a real opponent (the Duels and the arcade cards)
local WAIT = QueueConfig.Matchmaking.RealPlayerWait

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

		-- (matchmaking 2026-10-20) CONTRACT.md: CompetitiveFill "Bots" for now. (real players first 2026-11-06) now
		-- "RealFirst": a lone search waits WAIT s for a real opponent, then bots fill every empty seat
		t.it("waits the live Duels for a real opponent, then fills with bots; two humans meet at once", function()
			t.expect(QueueConfig.Matchmaking.CompetitiveFill).toBe("RealFirst")
			for teamSize, id in { "Duels1v1", "Duels2v2", "Duels3v3", "Duels4v4" } do
				local playlist = QueueConfig.Playlists[id]
				t.expect(playlist.BotFill).toBe(true)
				t.expect(MatchFormer.RequiredHumans(playlist, 0)).toBe(1)
				t.expect(MatchFormer.Form(playlist, solos(1, NOW), NOW)).toBeNil()
				t.expect(MatchFormer.Form(playlist, solos(1, NOW), NOW + WAIT - 0.5)).toBeNil()
				local alone = MatchFormer.Form(playlist, solos(1, NOW), NOW + WAIT + 0.02) :: MatchFormer.Plan
				t.expect(alone).never.toBeNil()
				t.expect(alone.BotSlots).toBe(2 * teamSize - 1)
				t.expect(alone.Sides).toBe(1)
				local pair = MatchFormer.Form(playlist, solos(2, NOW), NOW + 0.02) :: MatchFormer.Plan
				t.expect(pair).never.toBeNil() -- no waiting once a second real player searches
				t.expect(teamSizes(pair)).toEqual({ 1, 1 }) -- on opposite sides
				t.expect(pair.Sides).toBe(2)
				t.expect(pair.BotSlots).toBe(2 * teamSize - 2)
			end
		end)

		t.it("caps an arcade match at MaxHumans humans and leaves the rest of MaxPlayers to bots", function()
			for _, id in { "QuickTeamDeathmatch", "QuickCaptureTheFlag", "QuickFreeForAll" } do
				local playlist = QueueConfig.Playlists[id]
				t.expect(playlist.MaxHumans).toBe(4)
				t.expect(MatchFormer.HumanCap(playlist)).toBe(4)
				local plan = MatchFormer.Form(playlist, solos(7, NOW), NOW) :: MatchFormer.Plan
				t.expect(plan).never.toBeNil()
				t.expect(plan.HumanCount).toBe(4)
				t.expect(plan.BotSlots).toBe(4)
				t.expect(plan.Assignments[5]).toBeNil() -- the fifth searcher waits for the next match
				if playlist.TeamCount > 0 then
					t.expect(teamSizes(plan)).toEqual({ 2, 2 })
				end
				t.expect(MatchFormer.RequiredHumans(playlist, 9999) <= 4).toBe(true)
			end
			t.expect(MatchFormer.HumanCap(TURF)).toBe(8) -- no MaxHumans: the whole lobby
		end)

		-- (2026-11-06) a party that fills the human cap starts at once: no real opponent could ever join its match
		t.it("keeps a party of four together in an arcade match and adds nobody past the cap", function()
			local entries = { entry("P:A", { 1, 2, 3, 4 }, NOW, "A"), entry("S:5", { 5 }, NOW + 1) }
			local plan = MatchFormer.Form(QueueConfig.Playlists.QuickTeamDeathmatch, entries, NOW + 1) :: MatchFormer.Plan
			t.expect(plan.EntryIds).toEqual({ "P:A" })
			t.expect(teamSizes(plan)).toEqual({ 4, 0 })
			t.expect(plan.BotSlots).toBe(4)
		end)

		t.it("arcade without join-in-progress gathers for the gather window or MaxHumans humans", function()
			local gather = QueueConfig.Matchmaking.ArcadeGather
			local playlist = variant(QueueConfig.Playlists.QuickTeamDeathmatch, {
				JoinInProgress = false,
				RealPlayerWait = false,
				SearchExpansion = { { After = 0, MinHumansFraction = 1 }, { After = gather, MinHumansFraction = 0 } },
			})
			t.expect(MatchFormer.Form(playlist, solos(3, NOW), NOW + gather - 1)).toBeNil()
			t.expect((MatchFormer.Form(playlist, solos(4, NOW), NOW) :: MatchFormer.Plan).HumanCount).toBe(4)
			t.expect((MatchFormer.Form(playlist, solos(3, NOW), NOW + gather + 0.1) :: MatchFormer.Plan).BotSlots).toBe(5)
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
			t.expect(MatchFormer.Forms(playlists.DevSolo, true)).toBe(false) -- (matchmaking 2026-10-20) the solo pass's
			for _, playlist in playlists do
				if playlist.Ranked == true then
					t.expect(MatchFormer.Forms(playlist, true)).toBe(false)
				end
			end
		end)
	end)

	-- (real players first 2026-11-06; the user: "prioritize playing an actual player first", "about 10-15 seconds",
	-- "if there is another player that queues up ... get paired with the real player" without waiting)
	t.describe("real players first", function()
		t.it("waits about 10-15 s on the Duels (and the arcade cards under ArcadeRealPlayerFirst) only", function()
			t.expect(WAIT >= 10 and WAIT <= 15).toBe(true)
			-- (2026-11-07) the arcade cards wait only under ArcadeRealPlayerFirst (off: an ongoing match, else at once)
			local arcade = QueueConfig.Matchmaking.ArcadeRealPlayerFirst == true
			local waiting = {
				Duels1v1 = true,
				Duels2v2 = true,
				Duels3v3 = true,
				Duels4v4 = true,
				QuickTeamDeathmatch = arcade,
				QuickCaptureTheFlag = arcade,
				QuickFreeForAll = arcade,
			}
			for id, playlist in QueueConfig.Playlists do
				if waiting[id] then
					t.expect(MatchFormer.RealPlayerWait(playlist)).toBe(WAIT)
				else
					t.expect(MatchFormer.RealPlayerWait(playlist)).toBeNil()
				end
			end
			t.expect(MatchFormer.RealPlayerWait(variant(QueueConfig.Playlists.Duels1v1, { BotFill = false }))).toBeNil()
		end)

		t.it("a party alone waits for an opponent; a party and a solo meet at once on opposite sides", function()
			local duo = QueueConfig.Playlists.Duels2v2
			local party = { entry("P:A", { 1, 2 }, NOW, "A") }
			t.expect(MatchFormer.Form(duo, party, NOW + 1)).toBeNil() -- two humans, one side: no real opponent yet
			local later = MatchFormer.Form(duo, party, NOW + WAIT) :: MatchFormer.Plan
			t.expect(later).never.toBeNil()
			t.expect(teamSizes(later)).toEqual({ 2, 0 })
			t.expect(later.BotSlots).toBe(2)
			local meet = MatchFormer.Form(duo, { party[1], entry("S:3", { 3 }, NOW + 1) }, NOW + 1) :: MatchFormer.Plan
			t.expect(meet).never.toBeNil()
			t.expect(teamSizes(meet)).toEqual({ 2, 1 })
			t.expect(meet.Sides).toBe(2)
			t.expect(meet.BotSlots).toBe(1)
		end)

		t.it("an arcade search waits for another player (or, since 11-07, starts at once), two searchers start together", function()
			local arcadeWait = QueueConfig.Matchmaking.ArcadeRealPlayerFirst == true
			for _, id in { "QuickTeamDeathmatch", "QuickCaptureTheFlag", "QuickFreeForAll" } do
				local playlist = QueueConfig.Playlists[id]
				local startAt = NOW + 0.02 -- (2026-11-07) ArcadeRealPlayerFirst off: a lone search starts at once
				if arcadeWait then
					t.expect(MatchFormer.Form(playlist, solos(1, NOW), NOW + WAIT - 1)).toBeNil()
					startAt = NOW + WAIT + 0.02
				end
				local alone = MatchFormer.Form(playlist, solos(1, NOW), startAt) :: MatchFormer.Plan
				t.expect(alone).never.toBeNil()
				t.expect(alone.HumanCount).toBe(1)
				t.expect(alone.BotSlots).toBe(7)
				local pair = MatchFormer.Form(playlist, solos(2, NOW), NOW + 0.5) :: MatchFormer.Plan
				t.expect(pair).never.toBeNil()
				t.expect(pair.HumanCount).toBe(2)
				t.expect(pair.Sides).toBe(2)
				if playlist.TeamCount > 0 then
					t.expect(teamSizes(pair)).toEqual({ 1, 1 })
				end
			end
		end)

		t.it("estimates the wait: a lone searcher waits for the real opponent, two start now", function()
			local arcadeWait = QueueConfig.Matchmaking.ArcadeRealPlayerFirst == true
			for _, id in { "Duels1v1", "Duels4v4", "QuickTeamDeathmatch", "QuickFreeForAll" } do
				local playlist = QueueConfig.Playlists[id]
				if playlist.Kind == "Duels" or arcadeWait then
					t.expect(MatchFormer.SecondsUntilStart(playlist, 0, 1)).toBe(WAIT)
					t.expect(MatchFormer.SecondsUntilStart(playlist, 5, 1)).toBe(WAIT - 5)
					t.expect(MatchFormer.SecondsUntilStart(playlist, WAIT, 1)).toBe(0)
				else
					t.expect(MatchFormer.SecondsUntilStart(playlist, 0, 1)).toBe(0) -- (2026-11-07) arcade: at once
				end
				t.expect(MatchFormer.SecondsUntilStart(playlist, 0, 2)).toBe(0)
			end
			t.expect(MatchFormer.SecondsUntilStart(TURF, 0, 1)).toBe(30) -- no wait set: the search expansion alone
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
			local settings = MatchFormer.BuildSettings(plan, "SpecArena", TURF, "Dusk")
			t.expect(settings.ModeId).toBe("TurfWar")
			t.expect(settings.MapId).toBe("SpecArena")
			t.expect(settings.BotFill).toBe(true)
			t.expect(settings.BotDifficulty).toBe(TURF.BotDifficulty)
			t.expect(settings.TimeOfDay).toBe("Dusk")
			t.expect(settings.Ranked).toBe(false)
			t.expect(settings.FriendlyFire).toBe(false)
			t.expect(settings.SpecialsEnabled).toBe(true)
			t.expect(settings.Duration).toBeNil()
			t.expect(settings.TeamAssignments).toEqual(plan.Assignments)
			t.expect(settings.TeamAssignments).never.toBe(plan.Assignments) -- a copy
			t.expect(settings.TeamSize).toBe(4) -- (matchmaking 2026-10-20)
		end)

		-- (matchmaking 2026-10-20, BACKEND A3 / F1) a queued 1v1 used to be filled to 2v2 (the mode's MaxPlayers)
		t.it("carries the team size, so a queued Duels 1v1 holds two players, not the mode's eight", function()
			for teamSize, id in { "Duels1v1", "Duels2v2", "Duels3v3", "Duels4v4" } do
				local playlist = QueueConfig.Playlists[id]
				-- (2026-11-06) alone: formed once the wait for a real opponent ran out
				local plan = MatchFormer.Form(playlist, solos(1, NOW), NOW + (MatchFormer.RealPlayerWait(playlist) or 0) + 0.02) :: MatchFormer.Plan
				local settings = MatchFormer.BuildSettings(plan, "TidewaterPlaza", playlist, "Day")
				t.expect(settings.TeamSize).toBe(teamSize)
				t.expect(FillPlan.Capacity(DuelMode :: any, settings.TeamSize, 8)).toBe(2 * teamSize)
			end
			t.expect(FillPlan.Capacity(DuelMode :: any, nil, 8)).toBe(8) -- what a missing TeamSize gives
		end)

		t.it("sends no team map for free-for-all (ModeService rejects one)", function()
			local plan = MatchFormer.Form(FFA, solos(8, NOW), NOW) :: MatchFormer.Plan
			local settings = MatchFormer.BuildSettings(plan, "SpecArena", FFA, "Day")
			t.expect(settings.ModeId).toBe("FreeForAll")
			t.expect(settings.TeamAssignments).toBeNil()
			t.expect(settings.TeamSize).toBeNil() -- (matchmaking 2026-10-20) no teams, no team size
		end)
	end)
end
