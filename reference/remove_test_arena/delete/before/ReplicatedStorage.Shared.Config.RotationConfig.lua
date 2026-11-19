--!strict
--[[
	RotationConfig — the wave H server rotation (Documentation/WAVE_H.md §1, §3, §4.1): a server runs one
	round after another on maps from Maps (each with the modes it may host), already filled with bots to
	MinTeamSize per team; humans deploy from the lobby into the running round. Round end -> results
	(ResultsDuration) -> map vote (VoteDuration, VoteOptions maps; no votes = random) -> the chosen map
	picks a mode it supports -> the next round.

	Skeleton values by Chat 30 (contract shape); RotationService and MatchService (Chat 31) consume it and
	may tune the numbers (record them in the Chat 31 handoff). Names and shapes are contracts.

	Chat 31 values: both maps host both modes (each has a spawn pad and a FlagBase marker per team; the
	rotation also checks the pads at runtime, Server/Services/RotationService/MapSupport). Teams are filled
	with bots to MinTeamSize; humans grow a team above it (ceil(humans / 2) per team) up to MaxPlayers in
	total. ResultsDuration is the results screen before the vote; MatchService's Results phase lasts
	ResultsDuration + VoteDuration while the rotation runs.
	(2026-10-04, user decision, Chat 39) MinTeamSize 5 (was 8) for performance: 5 v 5 bots (10
	combatants); each deploying human replaces one bot of the team it joins, a leaver's slot is refilled
	by a bot, and from 11 humans on the teams grow up to MaxPlayers in total (20: 10 v 10).
	(map bots 2026-10-09, user request) A map entry may set its own MinTeamSize: TestingMap rounds are 10 v 10 (20
	combatants, bots fill both teams; humans replace bots), the other maps keep MinTeamSize.
	(match end build, helper A, 2026-10-09; reference/match_end/PLAN.md §8.1) ResultsDuration 12 -> 17.5: the round-end
	show (MVP shot, team bars, top-5 line-up) = MatchEndConfig.Timeline MvpLength + JudgeLength + LineupLength.
	(match end build, lead, 2026-10-09) -> 20.35 with the splat wipe between the parts (the user's choice: 1.4 s covers).
	(2026-10-11, user request: "when voting it skips the actuall time like from example 8 seconds goes to 1 second. so
	it shouldnt do that") VoteLockWhenAllVoted = false: the map vote always runs its full VoteDuration, also once
	every human has voted (Chat 39's early lock moved Vote.EndsAt to 1.5 s after the last ballot, so a solo voter's
	countdown jumped from 8 s to 2 s / 1 s). true brings the early lock back (notes in reference/vote_timer).
	(2026-10-18, user request: "Remove the map Test Arena") TestArena left the rotation: rounds and the map vote use
	TidewaterPlaza and TestingMap only (2 maps < VoteOptions 3, so every vote offers both). The model stays in
	ServerStorage.Maps as MatchConfig.Map.LobbyMapId (loaded at boot, replaced by the first round) and as the live
	specs' fixture; putting the line back restores it (notes in reference/remove_test_arena).
	Owner: Chat 31 (created by Chat 30).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type RotationMap = {
	MapId: string, -- ServerStorage.Maps.<MapId>
	Modes: { string }, -- ModeIds this map may host in the rotation (the map must also support them)
	MinTeamSize: number?, -- (map bots 2026-10-09) this map's bot fill per team (nil = RotationConfig.MinTeamSize)
}

export type RotationModeSettings = {
	Duration: number, -- seconds of play
	ScoreLimit: number, -- first team to reach it wins (TDM kills, CTF captures)
	-- (Chat 39) sudden-death cap of a rotation round tied at time (the next splat / capture wins within
	-- it, else a draw); nil = MatchConfig.Overtime.MaxDuration (300 s). Bots rarely capture: CTF 0-0 ran
	-- 315-387 s of sudden death before this cap.
	OvertimeMax: number?,
}

export type RotationConfig = {
	Enabled: boolean, -- rotation mode (no queue / menus reach Queue, Party, Matchmaking or Ranked)
	Maps: { RotationMap },
	Modes: { [string]: RotationModeSettings },
	VoteDuration: number, -- seconds the map vote stays open
	-- (Chat 39) the reveal's read time: with VoteLockWhenAllVoted, once every human present has voted the vote
	-- locks this many seconds later (Vote.EndsAt moves up, never back; the reveal still reads); an admin
	-- SkipVote also ends MatchService's Results this long after its lock; nil = no early lock
	VoteEarlyLock: number?,
	-- (2026-10-11, user request) true = Chat 39's early lock (every human voted: the lock comes VoteEarlyLock
	-- later); false / nil = the vote always runs its full VoteDuration (Vote.EndsAt never moves)
	VoteLockWhenAllVoted: boolean?,
	VoteOptions: number, -- maps offered when the rotation has at least this many (else all of them)
	ResultsDuration: number, -- seconds of results before the vote opens
	MinTeamSize: number, -- bots fill every team up to this many combatants
	MaxPlayers: number, -- server size: teams grow above MinTeamSize up to this many combatants in total
}

local config: RotationConfig = {
	Enabled = true,
	Maps = {
		{ MapId = "TidewaterPlaza", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },
		{ MapId = "TestingMap", Modes = { "TeamDeathmatch", "CaptureTheFlag" }, MinTeamSize = 10 }, -- 10 v 10 (user request 2026-10-09)
	},
	Modes = {
		-- (user decisions 2026-10-04) first TEAM to 100 splats (500 at first, then 250: rounds ran to the clock at 5 v 5)
		TeamDeathmatch = { Duration = 600, ScoreLimit = 100, OvertimeMax = 60 },
		CaptureTheFlag = { Duration = 600, ScoreLimit = 10, OvertimeMax = 60 },
	},
	VoteDuration = 10,
	VoteEarlyLock = 1.5,
	VoteLockWhenAllVoted = false, -- (2026-10-11, user request) the full vote time, always: the countdown never jumps
	VoteOptions = 3,
	-- (match end 2026-10-09) the round-end show before the vote: MatchEndConfig.Timeline MvpLength + JudgeLength +
	-- LineupLength (5.25 + 5.55 + 6.7; Tests/MatchEnd/MatchEndShowcase checks the sum). Was 12 (judge + results board).
	ResultsDuration = 20.35,
	MinTeamSize = 5,
	MaxPlayers = 20,
}

return Immutable.deepFreeze(config)
