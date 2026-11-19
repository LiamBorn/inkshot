--!strict
--[[
	DummyMode — the framework test mode (Documentation/MODE_API.md §7).

	Two teams. Every splat of an enemy scores 1 point for the killer's team (and the killer). The
	first team to reach the score limit (ctx.Settings.ScoreLimit, default 3) wins early; otherwise the
	team with more splats when time runs out wins, and an exact tie is a draw. No overtime.

	Like every mode it only talks to the match through MatchContext: MatchService runs the clock and
	the phases but never knows these rules.
	Owner: Chat 09.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Match = require(ReplicatedStorage.Shared.Types.Match)

type MatchContext = Match.MatchContext
type Combatant = Core.Combatant
type EliminationEvent = Combat.EliminationEvent
type WinnerResult = Match.WinnerResult
type MatchResults = Match.MatchResults

export type DummyState = {
	ScoringSplats: number, -- splats that scored a point this match
}

local TEAM_IDS = { 1, 2 }

local function state(ctx: MatchContext): DummyState
	return ctx.State :: DummyState
end

local DummyMode: Match.ModeDefinition = {
	Id = "Dummy",
	DisplayName = "Dummy",
	Description = "Framework test mode: team splats to a score limit, or most splats when time runs out.",
	TeamType = "Teams",
	TeamCount = 2,
	MinPlayers = 1,
	MaxPlayers = 8,
	Duration = 30,
	ScoreLimit = 3,
	FinalPhaseDuration = 5,
	AllowOvertime = false,
	HideScoreDuringMatch = false,
	UsesTurf = false,
	UsesObjectives = false,
	RespawnRules = { Enabled = true, Delay = 2, SpawnProtection = 1, SuperJumpOnRespawn = false },
	SpawnRules = { Strategy = "TeamBase", DropHeight = 0 },
	WeaponRules = { Mode = "Loadout", AllowSubWeapons = true, AllowSpecials = true },

	CreateState = function(_ctx: MatchContext): any
		local initial: DummyState = { ScoringSplats = 0 }
		return initial
	end,

	OnMatchStarted = function(_ctx: MatchContext) end,

	OnPlayerJoined = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnPlayerLeft = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnPlayerKilled = function(ctx: MatchContext, event: EliminationEvent)
		local killerId = event.KillerId
		if killerId == nil or killerId == event.VictimId then
			return -- environment and self splats score nothing
		end
		local killer = ctx:GetCombatant(killerId)
		if killer == nil or killer.TeamId == 0 then
			return
		end
		local victim = ctx:GetCombatant(event.VictimId)
		if victim ~= nil and victim.TeamId == killer.TeamId then
			return -- friendly fire never scores
		end
		ctx:AddTeamScore(killer.TeamId, 1)
		ctx:AddCombatantScore(killerId, 1)
		state(ctx).ScoringSplats += 1
	end,

	OnPlayerRespawned = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnObjectiveEvent = function(_ctx: MatchContext, _event: Match.ObjectiveEvent) end,

	Update = function(_ctx: MatchContext, _dt: number) end,

	CheckEndCondition = function(ctx: MatchContext): string?
		local limit = ctx.Settings.ScoreLimit
		if limit == nil then
			return nil
		end
		for _, teamId in TEAM_IDS do
			if ctx:GetTeamScore(teamId) >= limit then
				return "Score limit"
			end
		end
		return nil
	end,

	ShouldEnterOvertime = function(_ctx: MatchContext): boolean
		return false
	end,

	DetermineWinner = function(ctx: MatchContext): WinnerResult
		local alpha, bravo = ctx:GetTeamScore(1), ctx:GetTeamScore(2)
		if alpha == bravo then
			return { Kind = "Draw", Reason = "Tie" }
		end
		local limit = ctx.Settings.ScoreLimit
		local reason = if limit ~= nil and math.max(alpha, bravo) >= limit then "Score limit" else "Most splats"
		return { Kind = "Team", TeamId = if alpha > bravo then 1 else 2, Reason = reason }
	end,

	BuildResults = function(ctx: MatchContext, winner: WinnerResult): MatchResults
		local teams: { Match.TeamResult } = {}
		for _, teamId in TEAM_IDS do
			table.insert(teams, { TeamId = teamId, Score = ctx:GetTeamScore(teamId) })
		end
		local combatants: { Match.CombatantResult } = {}
		for _, combatant in ctx:GetCombatants() do
			table.insert(combatants, {
				CombatantId = combatant.Id,
				TeamId = combatant.TeamId,
				Score = ctx:GetCombatantScore(combatant.Id),
				Kills = ctx:GetStat(combatant.Id, "Kills"),
				Deaths = ctx:GetStat(combatant.Id, "Deaths"),
				Assists = ctx:GetStat(combatant.Id, "Assists"),
				TurfPoints = ctx:GetStat(combatant.Id, "TurfPoints"),
				Medals = {},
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
			ModeData = { ScoringSplats = state(ctx).ScoringSplats },
		}
	end,
}

return DummyMode
