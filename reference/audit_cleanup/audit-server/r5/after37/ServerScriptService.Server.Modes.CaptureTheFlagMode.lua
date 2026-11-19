--!strict
--[[
	CaptureTheFlagMode — steal the enemy flag and bring it to your own base (Documentation/MODE_API.md §6).
	(2026-10-11, user request: "make it so that they are able to do this even if there flag is gone") The
	capture counts even while your own flag is carried or dropped (FlagRules, FlagConfig.RequireOwnFlagHome =
	false; true = the classic "your flag must be home" rule).

	The flags themselves are ObjectiveService's (UsesObjectives = true: MatchService calls
	ObjectiveService:Setup(map, "CaptureTheFlag") in Loading and Clear() at Resetting); the rules of
	touching, carrying, dropping, returning and capturing are Shared/Objectives/FlagRules. This mode
	only scores the events MatchService forwards to OnObjectiveEvent.

	INKWAVE has no flags, so these are standard competitive rules (decisions recorded in
	Documentation/handoffs/15-modes.md):
	  * 4v4, 5:00 (Playing 4:50 + FinalPhase 10 s), 3 captures win. MatchSettings.Duration /
	    ScoreLimit override.
	  * "FlagCaptured" scores 1 for the capturing team and the capturer. The first team to ScoreLimit
	    wins at once ("Capture limit"). (2026-10-11) A capturer's own flag may be away (FlagRules).
	    Captures outside the live phases are never scored (ObjectiveService ticks the rules only while
	    live; MatchMachine.HandleObjectiveEvent drops events outside them or with frozen scores).
	  * At time, more captures wins ("Most captures"). A tie goes to sudden-death overtime: the next
	    capture wins ("Sudden death"); if MatchConfig.Overtime.MaxDuration runs out still tied, the
	    match is a draw ("Tie").
	  * Flag events are announced to everyone (Notify "Banner" with Data.Id FlagTaken / FlagDropped /
	    FlagReturned / FlagCaptured, TeamId = the acting team, FlagTeamId).
	  * Respawns after 5 s (wave H, Chat 40: the death cam watches the killer meanwhile; (2026-10-11) RESPAWN NOW
	    from 5 s, a player who doesn't press it 5 s later, PlayerConfig.Respawn.RespawnNow), 1.6 s spawn protection, team pads, 18-stud drop, Super
	    Jump from the pad. Scores are shown live.
	  * Results: Teams[i].Score = captures; Combatants[i].Score = that combatant's captures; K/D/A
	    from MatchService; whole TurfPoints; INKWAVE medals ranked with Awards.MVP_OBJECTIVE
	    (captures first); ModeData = { CaptureLimit, Captures = { alpha, bravo }, Overtime,
	    Players = { { CombatantId, Captures, Returns, Pickups } } }.
	  * (Chat 31, wave H) MaxPlayers = RotationConfig.MaxPlayers: the server rotation fills both teams with
	    bots to RotationConfig.MinTeamSize (5 v 5) and grows them with humans; it passes
	    RotationConfig.Modes.CaptureTheFlag (10:00, 10 captures) as MatchSettings. Playlists and custom
	    lobbies keep their own TeamSize / roster caps.
	Callbacks never yield and touch the match only through MatchContext.
	Owner: Chat 15.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Awards = require(game:GetService("ServerScriptService").Server.Services.ModeService.Awards) -- (audit 2026-11-13, round 4: shared#37) server only
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local FlagRules = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagRules) -- (audit 2026-11-13, round 4: shared#37) server only
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)

type MatchContext = Match.MatchContext
type Combatant = Core.Combatant
type EliminationEvent = Combat.EliminationEvent
type ObjectiveEvent = Match.ObjectiveEvent
type WinnerResult = Match.WinnerResult
type MatchResults = Match.MatchResults

export type PlayerStats = { Captures: number, Returns: number, Pickups: number }

export type Judge = {
	Captures: { number }, -- index = TeamId
	CaptureLimit: number?,
	Overtime: boolean,
}

export type CaptureTheFlagState = {
	Players: { [number]: PlayerStats },
	Judge: Judge?,
}

local MODE_ID = "CaptureTheFlag"
local TEAM_IDS = table.freeze({ 1, 2 })
local KINDS = FlagRules.Kinds

local RULES = table.freeze({
	Duration = 300, -- seconds (5:00)
	ScoreLimit = 3, -- captures
	RespawnDelay = 5, -- seconds (wave H rotation mode; Chat 40)
})

local REASON = table.freeze({
	CaptureLimit = "Capture limit",
	Time = "Most captures",
	SuddenDeath = "Sudden death",
	Tie = "Tie",
})

local BANNER_TEXT = table.freeze({
	[KINDS.Taken] = "FLAG TAKEN!",
	[KINDS.Dropped] = "FLAG DROPPED!",
	[KINDS.Returned] = "FLAG RETURNED!",
	[KINDS.Captured] = "FLAG CAPTURED!",
})

local catalogEntry = ModeCatalog.Get(MODE_ID)
local log = Log.new("CaptureTheFlagMode")

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function isId(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value > 0 and value < math.huge
end

local function isTeam(value: any): boolean
	return type(value) == "number" and table.find(TEAM_IDS, value) ~= nil
end

local function stateOf(ctx: MatchContext): CaptureTheFlagState?
	local state = ctx.State
	return if type(state) == "table" then state :: CaptureTheFlagState else nil
end

local function captureLimit(ctx: MatchContext): number?
	local settings = ctx.Settings
	local limit = if type(settings) == "table" then settings.ScoreLimit else nil
	if type(limit) == "number" and limit == limit and limit > 0 and limit < math.huge then
		return limit
	end
	return nil
end

local function statsFor(state: CaptureTheFlagState, id: number): PlayerStats
	local stats = state.Players[id]
	if stats == nil then
		stats = { Captures = 0, Returns = 0, Pickups = 0 }
		state.Players[id] = stats
	end
	return stats
end

local function captures(ctx: MatchContext): { number }
	local list: { number } = {}
	for index, teamId in TEAM_IDS do
		list[index] = Awards.count(ctx:GetTeamScore(teamId))
	end
	return list
end

local function leader(list: { number }): number?
	if list[1] == list[2] then
		return nil
	end
	return if list[1] > list[2] then TEAM_IDS[1] else TEAM_IDS[2]
end

local function judge(ctx: MatchContext): Judge
	return { Captures = captures(ctx), CaptureLimit = captureLimit(ctx), Overtime = ctx:IsOvertime() }
end

local function currentJudge(ctx: MatchContext): Judge
	local state = stateOf(ctx)
	if state ~= nil and state.Judge ~= nil then
		return state.Judge
	end
	return judge(ctx)
end

-- The acting participant of an event, when it is a match participant on a real team.
local function actor(ctx: MatchContext, event: ObjectiveEvent): Combatant?
	if not isId(event.CombatantId) then
		return nil
	end
	local combatant = ctx:GetCombatant(event.CombatantId :: number)
	if combatant == nil or not isTeam(combatant.TeamId) then
		return nil
	end
	return combatant
end

local function announce(ctx: MatchContext, event: ObjectiveEvent)
	local text = BANNER_TEXT[event.Kind]
	if text == nil then
		return
	end
	local data: { [string]: any } = if type(event.Data) == "table" then event.Data else {}
	ctx:Announce("Banner", {
		Id = event.Kind,
		Text = text,
		ObjectiveId = event.ObjectiveId,
		TeamId = event.TeamId,
		CombatantId = event.CombatantId,
		FlagTeamId = data.FlagTeamId,
	})
end

------------------------------------------------------------------------------------------------
-- Definition
------------------------------------------------------------------------------------------------

local CaptureTheFlagMode: Match.ModeDefinition = {
	Id = MODE_ID,
	DisplayName = if catalogEntry then catalogEntry.DisplayName else "Capture the Flag",
	Description = if catalogEntry then catalogEntry.Description else "Steal the enemy flag and bring it to your base to score.",
	TeamType = "Teams",
	TeamCount = #TEAM_IDS,
	MinPlayers = 1, -- 4v4 target; 1 lets a lone tester (and bot fill) start a match
	MaxPlayers = RotationConfig.MaxPlayers, -- (Chat 31) the wave H rotation's server size (5 v 5 bots and up)
	Duration = RULES.Duration,
	ScoreLimit = RULES.ScoreLimit,
	FinalPhaseDuration = MatchConfig.DefaultFinalPhaseDuration,
	AllowOvertime = true, -- sudden death on a tie at time
	HideScoreDuringMatch = false,
	UsesTurf = false,
	UsesObjectives = true,
	RespawnRules = {
		Enabled = true,
		Delay = RULES.RespawnDelay,
		SpawnProtection = PlayerConfig.Respawn.SpawnProtection,
		SuperJumpOnRespawn = true,
	},
	SpawnRules = { Strategy = "TeamBase", DropHeight = PlayerConfig.Respawn.DropHeight },
	WeaponRules = { Mode = "Loadout", AllowSubWeapons = true, AllowSpecials = true },

	CreateState = function(_ctx: MatchContext): any
		local initial: CaptureTheFlagState = { Players = {}, Judge = nil }
		return initial
	end,

	OnMatchStarted = function(_ctx: MatchContext) end,

	OnPlayerJoined = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnPlayerLeft = function(_ctx: MatchContext, _combatant: Combatant) end,

	-- Splats only matter through ObjectiveService (a splatted carrier drops the flag).
	OnPlayerKilled = function(_ctx: MatchContext, _event: EliminationEvent) end,

	OnPlayerRespawned = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnObjectiveEvent = function(ctx: MatchContext, event: ObjectiveEvent)
		if type(event) ~= "table" or type(event.Kind) ~= "string" then
			return
		end
		local state = stateOf(ctx)
		local combatant = actor(ctx, event)
		if event.Kind == KINDS.Captured then
			-- A capture must name a participant of the capturing team.
			if combatant == nil or combatant.TeamId ~= event.TeamId then
				log:Warn("ignored a capture without a valid capturer: %s", tostring(event.CombatantId))
				return
			end
			ctx:AddTeamScore(combatant.TeamId, 1)
			ctx:AddCombatantScore(combatant.Id, 1)
			if state ~= nil then
				statsFor(state, combatant.Id).Captures += 1
			end
		elseif event.Kind == KINDS.Taken then
			if combatant ~= nil and state ~= nil then
				statsFor(state, combatant.Id).Pickups += 1
			end
		elseif event.Kind == KINDS.Returned then
			if combatant ~= nil and state ~= nil then
				statsFor(state, combatant.Id).Returns += 1
			end
		elseif event.Kind ~= KINDS.Dropped then
			return -- not a flag event
		end
		announce(ctx, event)
	end,

	Update = function(_ctx: MatchContext, _dt: number) end,

	CheckEndCondition = function(ctx: MatchContext): string?
		local list = captures(ctx)
		local limit = captureLimit(ctx)
		if limit ~= nil and math.max(list[1], list[2]) >= limit then
			return REASON.CaptureLimit
		end
		if ctx:IsOvertime() and leader(list) ~= nil then
			return REASON.SuddenDeath
		end
		return nil
	end,

	ShouldEnterOvertime = function(ctx: MatchContext): boolean
		return leader(captures(ctx)) == nil
	end,

	DetermineWinner = function(ctx: MatchContext): WinnerResult
		local judged = judge(ctx)
		local state = stateOf(ctx)
		if state ~= nil then
			state.Judge = judged
		end
		local list = judged.Captures
		local lead = leader(list)
		local winner: WinnerResult
		if lead == nil then
			winner = { Kind = "Draw", Reason = REASON.Tie }
		else
			local limit = judged.CaptureLimit
			local reason = if limit ~= nil and math.max(list[1], list[2]) >= limit
				then REASON.CaptureLimit
				elseif judged.Overtime then REASON.SuddenDeath
				else REASON.Time
			winner = { Kind = "Team", TeamId = lead, Reason = reason }
		end
		log:Info(
			"match %s on %s: team 1 %d vs team 2 %d captures -> %s",
			ctx.MatchId,
			ctx.MapId,
			list[1],
			list[2],
			if winner.Kind == "Team" then "team " .. tostring(winner.TeamId) .. " (" .. winner.Reason .. ")" else "draw"
		)
		return winner
	end,

	BuildResults = function(ctx: MatchContext, winner: WinnerResult): MatchResults
		local judged = currentJudge(ctx)
		local state = stateOf(ctx)
		local teams: { Match.TeamResult } = {}
		for index, teamId in TEAM_IDS do
			local count = judged.Captures[index]
			ctx:SetTeamScore(teamId, count)
			table.insert(teams, { TeamId = teamId, Score = count })
		end

		local rows = Awards.collectRows(ctx)
		local players: { { [string]: number } } = {}
		for _, row in rows do
			local stats = if state ~= nil then state.Players[row.CombatantId] else nil
			row.Score = if stats ~= nil then stats.Captures else 0
			table.insert(players, {
				CombatantId = row.CombatantId,
				Captures = if stats ~= nil then stats.Captures else 0,
				Returns = if stats ~= nil then stats.Returns else 0,
				Pickups = if stats ~= nil then stats.Pickups else 0,
			})
		end
		local medals = Awards.compute(rows, winner, { TeamIds = TEAM_IDS, Mvp = Awards.MVP_OBJECTIVE })
		local combatants: { Match.CombatantResult } = {}
		for _, row in rows do
			local score = row.Score or 0
			ctx:SetCombatantScore(row.CombatantId, score)
			table.insert(combatants, {
				CombatantId = row.CombatantId,
				TeamId = row.TeamId,
				Score = score,
				Kills = row.Kills,
				Deaths = row.Deaths,
				Assists = row.Assists,
				TurfPoints = row.TurfPoints,
				Medals = medals[row.CombatantId] or {},
			})
		end

		return {
			MatchId = ctx.MatchId,
			ModeId = ctx.ModeId,
			MapId = ctx.MapId,
			DurationPlayed = ctx:GetElapsed(),
			Winner = winner,
			Teams = teams,
			Combatants = combatants,
			ModeData = {
				CaptureLimit = judged.CaptureLimit,
				Captures = table.clone(judged.Captures),
				Overtime = judged.Overtime,
				Players = players,
			},
		}
	end,
}

return CaptureTheFlagMode
