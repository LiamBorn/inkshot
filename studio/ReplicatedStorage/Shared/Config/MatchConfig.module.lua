--!strict
--[[
	MatchConfig — match flow timings and policies used by MatchService (Documentation/MODE_API.md).

	Phase machine: Waiting -> Lobby -> Loading -> Intro -> Playing -> FinalPhase -> Ended -> Results
	-> Resetting -> Lobby. Playing/FinalPhase lengths come from the mode (Duration,
	FinalPhaseDuration) and MatchSettings; every other phase length lives here.

	AutoStartMatches is FALSE by default: many developers playtest in one shared Studio session and a
	running auto loop would lock their controls. Matches are started explicitly through
	MatchService:StartMatch (tests, dev commands, matchmaking, custom lobbies).

	Values: INKWAVE @ 53b9aa3 (Documentation/Reference/INKWAVE_Systems.md §3–§4): intro 4.2 s,
	180 s default match, final countdown 10 s, "1 minute left" at 60 s, time's up 2.6 s, judge
	reveal 5.1 s, then the results screen opens at once (the judge overlay fades out over it in
	0.6 s) and stays 12 s.
	(match end build, helper A, 2026-10-09; reference/match_end/PLAN.md §8.1) The Results phase is now the round-end
	show (MVP shot, team bars, top-5 line-up): 20.35 s (17.5 before the splat wipe) = MatchEndConfig.Timeline
	MvpLength + JudgeLength + LineupLength. JudgeDuration / ResultsScreenDuration keep timing the old round end (judge, then the results
	board), which still plays when MatchEndConfig.Enabled = false.
	Owner: Chat 09.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)
local BotConfig = require(script.Parent.BotConfig)

export type RotationEntry = { ModeId: string, MapId: string }

export type PhaseDurations = {
	Lobby: number, -- auto-loop countdown before the next match (only when AutoStartMatches)
	Loading: number, -- minimum Loading time (clients fade out, map swap)
	Intro: number, -- fly-in; "READY?" at Callouts.ReadyAt
	Ended: number, -- "TIME'S UP!" hold before judging
	Results: number, -- the round-end show (match end 2026-10-09; was the judge reveal + results screen)
	Resetting: number, -- paint/map/team reset before returning to the lobby
}

export type MatchConfig = {
	AutoStartMatches: boolean,
	PhaseDurations: PhaseDurations,
	JudgeDuration: number,
	JudgeOverlayFade: number,
	ResultsScreenDuration: number,
	DefaultMatchDuration: number,
	DefaultFinalPhaseDuration: number,
	MaxMatchDuration: number,
	-- (admin dashboard live check 2026-10-14) a paused round clock resumes by itself after this many seconds
	MaxClockPause: number?,
	Overtime: { MaxDuration: number },
	Callouts: {
		ReadyAt: number,
		OneMinuteAt: number,
		FinalCountdownFrom: number,
		Text: { [string]: string },
	},
	Lobby: { MinPlayers: number, CheckInterval: number },
	AutoRotation: { RotationEntry },
	AutoRotationFallback: RotationEntry?,
	Map: { LobbyMapId: string?, DefaultMaxPlayers: number, UnloadOnReset: boolean },
	-- (2026-10-12, live fix: slow devices) Loading waits for the players' map confirmations (see the value below)
	MapReady: { Enabled: boolean, MaxWait: number }?,
	-- (Chat 28) The canonical bot difficulty names: BotConfig.DifficultyOrder.
	BotDifficulties: { string },
	Defaults: {
		BotFill: boolean,
		BotDifficulty: string,
		FriendlyFire: boolean,
		TimeOfDay: "Day" | "Dusk",
		Ranked: boolean,
	},
	StatsPollInterval: number,
	ScoreBroadcastInterval: number,
	RotateTeamPalettes: boolean,
	MaxScoreMagnitude: number,
	MaxReasonLength: number,
	QuitResultsRow: boolean?, -- (audit 2026-11-13, round 5: server_match#34) a QUIT MATCH quitter's results row (see the value)
	SettleAtShutdown: boolean?, -- (audit 2026-11-13, round 5: server_match#14) a live match at a server close (see the value)
}

local JUDGE_DURATION = 5.1
local RESULTS_SCREEN_DURATION = 12
-- (match end 2026-10-09) the round-end show: MatchEndConfig.Timeline MvpLength + JudgeLength + LineupLength
-- (6.2 + 6.5 + 7.65 with the splat wipe; Tests/MatchEnd/MatchEndShowcase checks the sum)
local MATCH_END_SHOW = 20.35

local config: MatchConfig = {
	AutoStartMatches = false,

	PhaseDurations = {
		Lobby = 20,
		Loading = 1,
		Intro = 4.2,
		Ended = 2.6,
		Results = MATCH_END_SHOW, -- (match end 2026-10-09; was JUDGE_DURATION + RESULTS_SCREEN_DURATION = 17.1)
		Resetting = 1,
	},
	-- The old round end (MatchEndConfig.Enabled = false): the judge reveal followed by the results screen; the UI
	-- times both from the Results phase start: the screen opens at JudgeDuration while the judge overlay fades
	-- out over it (the fade overlaps the screen, it adds no time). (match end 2026-10-09) The phase itself is the
	-- show's length now (PhaseDurations.Results, 20.35 s >= these 17.1 s).
	JudgeDuration = JUDGE_DURATION,
	JudgeOverlayFade = 0.6,
	ResultsScreenDuration = RESULTS_SCREEN_DURATION,

	-- Mode defaults (each ModeDefinition declares its own Duration/FinalPhaseDuration).
	DefaultMatchDuration = 180,
	DefaultFinalPhaseDuration = 10,
	-- Upper bound for MatchSettings.Duration overrides (custom lobbies).
	MaxMatchDuration = 3600,
	-- (admin dashboard live check 2026-10-14, code review #1) An admin's Pause Timer (MatchService:PauseClock) resumes by
	-- itself after this many seconds (MatchMachine logs it): a Turf War round has no other end, so a pause an admin
	-- forgot (or left) would hold the round forever. nil = MatchMachine's own 600 s.
	MaxClockPause = 600,

	-- Overtime runs until the mode's CheckEndCondition returns a reason, capped here.
	Overtime = { MaxDuration = 300 },

	Callouts = {
		ReadyAt = 1.7, -- seconds into Intro
		OneMinuteAt = 60, -- seconds remaining; only when the match is longer than this
		FinalCountdownFrom = 10, -- 10..1 during the last seconds
		-- Default English text carried in Notify.Text; the UI may localise by Notify.Data.Id.
		Text = {
			Ready = "READY?",
			Go = "GO!",
			OneMinuteLeft = "1 minute left!",
			Countdown = "%d",
			Overtime = "OVERTIME!",
			TimesUp = "TIME'S UP!",
			Finish = "FINISH!",
		},
	},

	-- Waiting <-> Lobby: humans needed before the lobby opens (bots are added by the match).
	Lobby = { MinPlayers = 1, CheckInterval = 0.5 },

	-- Auto loop rotation (AutoStartMatches only). Entries whose mode or map does not exist are
	-- skipped; the fallback runs only when no rotation entry is playable. Also the admin `startround` picks with the
	-- rotation off. (2026-10-18, user request) TidewaterPlaza, was TestArena (removed from play; reference/remove_test_arena).
	AutoRotation = {
		{ ModeId = "TurfWar", MapId = "TidewaterPlaza" },
	},
	-- (audit 2026-11-12, server_match#26 / shared#40) a real mode: the Dummy test mode is Studio only (ModeService)
	AutoRotationFallback = { ModeId = "TurfWar", MapId = "TidewaterPlaza" },

	Map = {
		-- Loaded at boot and after every match so players always stand on a map (single-place
		-- servers: a map doubles as the lobby until Chat 21/27 build one). nil = keep the
		-- place's template baseplate.
		-- (2026-10-18, user request: "Remove the map Test Arena"; reference/remove_test_arena) TidewaterPlaza, was
		-- TestArena (deleted). With the rotation on it is only the boot map until the first round loads (KeepMap).
		-- Studio test runs swap in the specs' arena (DevTools/MapBuilders/SpecArena, MatchService:SetLobbyMapOverride).
		LobbyMapId = "TidewaterPlaza",
		DefaultMaxPlayers = 8, -- when a map has no MaxPlayers attribute
		UnloadOnReset = true, -- a fresh copy of the lobby map is loaded after every match
	},

	-- (2026-10-12, live fix: slow devices; reference/live_fix_mapready) Loading ends once its timer ran out AND every
	-- human player's client confirmed the round's map (MapReady -> RespawnService:HasClientMap; players whose client
	-- never confirmed a map count after Respawn.ClientArea.MapSettle), at most MaxWait seconds after Loading began, so
	-- the intro never flies over an empty sea. Bots never wait. Enabled = false: Loading ends on its timer alone.
	MapReady = { Enabled = true, MaxWait = 6 },

	-- Valid MatchSettings.BotDifficulty values (Chill, Fresh, Fierce): BotConfig's canonical list.
	BotDifficulties = BotConfig.DifficultyOrder,

	-- Resolved values for MatchSettings fields that a ModeDefinition does not define.
	Defaults = {
		BotFill = false,
		BotDifficulty = BotConfig.DefaultDifficulty, -- one of BotDifficulties (INKWAVE names)
		FriendlyFire = false,
		TimeOfDay = "Day",
		Ranked = false,
	},

	StatsPollInterval = 0.25, -- turf points refresh (PaintService) during play
	ScoreBroadcastInterval = 0.1, -- MatchScoreUpdated coalescing
	RotateTeamPalettes = true, -- each match uses the next TeamConfig palette

	-- Sanity bounds for values a mode writes through MatchContext.
	MaxScoreMagnitude = 1e9,
	MaxReasonLength = 64,

	-- (audit 2026-11-13, round 5: server_match#34) true: a player who presses QUIT MATCH gets the same results row as one who
	-- disconnects (Left = true: team, stats, score, played seconds, participation); what that row pays is
	-- ProgressionService's rule for a Left row. false = no row for quitters (today; Chat 27B)
	QuitResultsRow = false,

	-- (audit 2026-11-13, round 5: server_match#14) true: a match still live (Playing / FinalPhase) when its server closes is
	-- settled first, before any service stops (ShutdownChain -> MatchService:SettleForShutdown): it ends at once and
	-- goes straight to its results, so MatchEnded pays the players still on the server before their profiles are saved
	-- (a player the engine already removed keeps a Left row, which pays nothing, as today). false = the match is dropped
	-- with no results and no rewards (today). Turn on only after a live check (a test server shut down mid-match).
	SettleAtShutdown = false,
}

return Immutable.deepFreeze(config)
