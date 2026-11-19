SRC = "../before/specs/Social.MatchFormer.spec.lua"
OUT = "../after/specs/Social.MatchFormer.spec.lua"

EDITS = [
    (
        """			t.expect(MatchFormer.Forms(playlists.DevTurfWar, false)).toBe(false)
""",
        """			t.expect(MatchFormer.Forms(playlists.DevTurfWar, false)).toBe(false)
			t.expect(MatchFormer.Forms(playlists.DevSolo, true)).toBe(false) -- (matchmaking 2026-10-20) the solo pass's
""",
    ),
    (
        """-- MatchFormer (Chat 21): team packing (parties never split), bot fill, search expansion, free-for-all,
-- duels, map choice and the MatchSettings handed to MatchService.
""",
        """-- MatchFormer (Chat 21): team packing (parties never split), bot fill, search expansion, free-for-all,
-- duels, map choice and the MatchSettings handed to MatchService.
-- (matchmaking 2026-10-20) + the arcade human cap (Playlist.MaxHumans), the Duels' competitive fill switch, and
-- TeamSize in the settings (a queued 1v1 fills to 1v1). The generic expansion cases use playlists built here,
-- because the live Duels / FFA playlists now start at once (QueueConfig COMPETITIVE_FILL / arcade).
""",
    ),
    (
        """local MatchFormer = require(Services.MatchmakingService.MatchFormer)
local QueueTypes = require(Services.QueueService.QueueTypes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type QueueEntry = QueueTypes.QueueEntry

local TURF = QueueConfig.Playlists.QuickTurfWar
local FFA = QueueConfig.Playlists.QuickFreeForAll
local DUEL = QueueConfig.Playlists.Duels1v1
local NOW = 1000
""",
        """local MatchFormer = require(Services.MatchmakingService.MatchFormer)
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
	return copy
end

-- Free-for-all without the arcade cap (8 humans, the quick-play expansion), and the duel with plan D4's expansion
-- (humans only for 20 s, then bots): the cases below were written for these rules.
local FFA = variant(QueueConfig.Playlists.QuickFreeForAll, {
	MaxHumans = false,
	JoinInProgress = false,
	SearchExpansion = {
		{ After = 0, MinHumansFraction = 1 },
		{ After = 15, MinHumansFraction = 0.5 },
		{ After = 30, MinHumansFraction = 0 },
	},
})
local DUEL = variant(QueueConfig.Playlists.Duels1v1, {
	SearchExpansion = { { After = 0, MinHumansFraction = 1 }, { After = 20, MinHumansFraction = 0 } },
	BotFill = true,
})
""",
    ),
    (
        """			t.expect(MatchFormer.Form(TURF, {}, NOW)).toBeNil()
			t.expect(MatchFormer.Form(QueueConfig.Playlists.Custom, solos(8, NOW), NOW)).toBeNil()
		end)
""",
        """			t.expect(MatchFormer.Form(TURF, {}, NOW)).toBeNil()
			t.expect(MatchFormer.Form(QueueConfig.Playlists.Custom, solos(8, NOW), NOW)).toBeNil()
		end)

		-- (matchmaking 2026-10-20) CONTRACT.md: CompetitiveFill "Bots" for now
		t.it("starts the live Duels at once with bots, and two humans in the same pass still meet", function()
			t.expect(QueueConfig.Matchmaking.CompetitiveFill).toBe("Bots")
			for teamSize, id in { "Duels1v1", "Duels2v2", "Duels3v3", "Duels4v4" } do
				local playlist = QueueConfig.Playlists[id]
				t.expect(playlist.BotFill).toBe(true)
				t.expect(MatchFormer.RequiredHumans(playlist, 0)).toBe(1)
				local alone = MatchFormer.Form(playlist, solos(1, NOW), NOW) :: MatchFormer.Plan
				t.expect(alone).never.toBeNil()
				t.expect(alone.BotSlots).toBe(2 * teamSize - 1)
			end
			local pair = MatchFormer.Form(QueueConfig.Playlists.Duels1v1, solos(2, NOW), NOW) :: MatchFormer.Plan
			t.expect(teamSizes(pair)).toEqual({ 1, 1 })
			t.expect(pair.BotSlots).toBe(0)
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
				SearchExpansion = { { After = 0, MinHumansFraction = 1 }, { After = gather, MinHumansFraction = 0 } },
			})
			t.expect(MatchFormer.Form(playlist, solos(3, NOW), NOW + gather - 1)).toBeNil()
			t.expect((MatchFormer.Form(playlist, solos(4, NOW), NOW) :: MatchFormer.Plan).HumanCount).toBe(4)
			t.expect((MatchFormer.Form(playlist, solos(3, NOW), NOW + gather + 0.1) :: MatchFormer.Plan).BotSlots).toBe(5)
		end)
""",
    ),
    (
        """			t.expect(settings.TeamAssignments).toEqual(plan.Assignments)
			t.expect(settings.TeamAssignments).never.toBe(plan.Assignments) -- a copy
		end)
""",
        """			t.expect(settings.TeamAssignments).toEqual(plan.Assignments)
			t.expect(settings.TeamAssignments).never.toBe(plan.Assignments) -- a copy
			t.expect(settings.TeamSize).toBe(4) -- (matchmaking 2026-10-20)
		end)

		-- (matchmaking 2026-10-20, BACKEND A3 / F1) a queued 1v1 used to be filled to 2v2 (the mode's MaxPlayers)
		t.it("carries the team size, so a queued Duels 1v1 holds two players, not the mode's eight", function()
			for teamSize, id in { "Duels1v1", "Duels2v2", "Duels3v3", "Duels4v4" } do
				local playlist = QueueConfig.Playlists[id]
				local plan = MatchFormer.Form(playlist, solos(1, NOW), NOW) :: MatchFormer.Plan
				local settings = MatchFormer.BuildSettings(plan, "TidewaterPlaza", playlist, "Day")
				t.expect(settings.TeamSize).toBe(teamSize)
				t.expect(FillPlan.Capacity(DuelMode :: any, settings.TeamSize, 8)).toBe(2 * teamSize)
			end
			t.expect(FillPlan.Capacity(DuelMode :: any, nil, 8)).toBe(8) -- what a missing TeamSize gives
		end)
""",
    ),
    (
        """			local settings = MatchFormer.BuildSettings(plan, "SpecArena", FFA, "Day")
			t.expect(settings.ModeId).toBe("FreeForAll")
			t.expect(settings.TeamAssignments).toBeNil()
""",
        """			local settings = MatchFormer.BuildSettings(plan, "SpecArena", FFA, "Day")
			t.expect(settings.ModeId).toBe("FreeForAll")
			t.expect(settings.TeamAssignments).toBeNil()
			t.expect(settings.TeamSize).toBeNil() -- (matchmaking 2026-10-20) no teams, no team size
""",
    ),
]
