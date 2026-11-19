--!strict
--[[
	FreeForAllMode — every inkling for themselves: the first to the splat limit wins, or the most
	splats when time runs out (Documentation/MODE_API.md §6).

	Each combatant's ink is friendly only to them. TeamType "FreeForAll" makes TeamService give every
	combatant TeamId 0 and its own paint owner, so paint, damage, ink relations and spawn barriers
	need nothing from this module.

	INKWAVE has no free-for-all, so these are standard competitive rules (decisions recorded in
	Documentation/handoffs/15-modes.md):
	  * 6-10 players (MaxPlayers 10; a lone tester or bot fill can start), 5:00, splat limit 15.
	    MatchSettings.Duration / ScoreLimit override.
	  * 1 point per splat of another participant (KillerId ~= VictimId). Sea and kill-volume splats
	    that DamageService credits to the last attacker count; self-splats score nothing and cost
	    nothing.
	  * The first combatant to ScoreLimit wins at once ("Score limit").
	  * At time: most splats wins. Ties are broken by fewer deaths ("Fewer deaths"), then by who
	    reached that splat count first ("First to score"). Still equal, or nobody splatted anyone,
	    is a draw ("Tie"). No overtime.
	  * Respawn 3 s (nobody waits for a team), no Super Jump on respawn. Scores are shown live.
	  * (2026-11-07, user request: "when a player wants to play FFA the only map that'll pop up will be
	    Testing Map ... 1. Remove all safe zones 2. ... a 3 second force field so they can't get spawn
	    killed 3. ... multiple different spawn points in and around the map, so it'll be random everytime &
	    when they join for the first time"; picks 11-07: safe zones off in FFA only, firing ends the field,
	    Roblox force-field bubble; notes in reference/ffa_testing_map/CHANGES.md):
	    - 3 s spawn protection (was 1.6) on every spawn, the first deploy included; an attack ends it
	      at once (RespawnRules.ProtectionEndsOnAttack; RespawnService/AttackBreak). The client shows it
	      as a Roblox ForceField (CharacterVisualConfig.Spawn.ForceField).
	    - SpawnRules "Random": a random free-for-all spawn point of the map (Testing Map:
	      Spawns.FreeForAll), away from living enemies, never the same point twice in a row while
	      another is free (PlayerConfig.Respawn.RandomSpawn); a 3-stud drop (was 18 onto a pad).
	    - MapRules.RemoveFolders: the map's TeamForcefields (the team bases' safe zones) are removed
	      when an FFA match loads it (MatchMachine); Team Deathmatch / Capture the Flag keep them.
	    - The FFA map is Testing Map only (TidewaterPlaza's SupportedModes leave FreeForAll out,
	      RotationConfig.Maps, QueueConfig QuickFreeForAll.MapPool).
	  * Results: Teams = {}; Combatants[i].Score = splats; K/D/A from MatchService; whole
	    TurfPoints; INKWAVE medals ranked with Awards.MVP_SPLATS (free-for-all: no TopInker, only the
	    winner can be MVP, everyone competes on a draw); ModeData = { ScoreLimit, Standings = {
	    { CombatantId, Place, Splats, Deaths } } } in finishing order (equal records share a place).
	Callbacks never yield and touch the match only through MatchContext.
	Owner: Chat 15.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Awards = require(game:GetService("ServerScriptService").Server.Services.ModeService.Awards) -- (audit 2026-11-13, round 4: shared#37) server only
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)

type MatchContext = Match.MatchContext
type Combatant = Core.Combatant
type EliminationEvent = Combat.EliminationEvent
type WinnerResult = Match.WinnerResult
type MatchResults = Match.MatchResults

export type Standing = {
	CombatantId: number,
	Place: number,
	Splats: number,
	Deaths: number,
	ReachedAt: number, -- elapsed seconds when the splat count was reached (math.huge = never scored)
}

export type FreeForAllState = {
	ReachedAt: { [number]: number }, -- CombatantId -> elapsed time of their last scoring splat
	Standings: { Standing }?, -- set by DetermineWinner, reused by BuildResults
}

local MODE_ID = "FreeForAll"

local RULES = table.freeze({
	Duration = 300, -- seconds (5:00)
	ScoreLimit = 15, -- splats
	MaxPlayers = 10,
	RespawnDelay = 3, -- seconds
	SpawnProtection = 3, -- (2026-11-07) seconds; was PlayerConfig.Respawn.SpawnProtection (1.6)
	DropHeight = 3, -- (2026-11-07) studs above a random spawn point; was PlayerConfig.Respawn.DropHeight (18)
})

local REASON = table.freeze({
	ScoreLimit = "Score limit",
	Time = "Most splats",
	FewerDeaths = "Fewer deaths",
	FirstToScore = "First to score",
	Tie = "Tie",
})

local NO_TEAMS: { number } = table.freeze({})

local catalogEntry = ModeCatalog.Get(MODE_ID)
local log = Log.new("FreeForAllMode")

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function isId(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value > 0 and value < math.huge
end

local function stateOf(ctx: MatchContext): FreeForAllState?
	local state = ctx.State
	return if type(state) == "table" then state :: FreeForAllState else nil
end

local function scoreLimit(ctx: MatchContext): number?
	local settings = ctx.Settings
	local limit = if type(settings) == "table" then settings.ScoreLimit else nil
	if type(limit) == "number" and limit == limit and limit > 0 and limit < math.huge then
		return limit
	end
	return nil
end

local function splatsOf(ctx: MatchContext, id: number): number
	return Awards.roundPoints(Awards.count(ctx:GetCombatantScore(id)))
end

-- Better record first: more splats, fewer deaths, reached earlier; the id only orders the list.
local function sameRecord(a: Standing, b: Standing): boolean
	return a.Splats == b.Splats and a.Deaths == b.Deaths and a.ReachedAt == b.ReachedAt
end

local function better(a: Standing, b: Standing): boolean
	if a.Splats ~= b.Splats then
		return a.Splats > b.Splats
	elseif a.Deaths ~= b.Deaths then
		return a.Deaths < b.Deaths
	elseif a.ReachedAt ~= b.ReachedAt then
		return a.ReachedAt < b.ReachedAt
	end
	return a.CombatantId < b.CombatantId
end

-- Present combatants in finishing order; equal records share a place.
local function standings(ctx: MatchContext): { Standing }
	local state = stateOf(ctx)
	local list: { Standing } = {}
	for _, combatant in ctx:GetCombatants() do
		local id = combatant.Id
		local reached = if state ~= nil then state.ReachedAt[id] else nil
		table.insert(list, {
			CombatantId = id,
			Place = 0,
			Splats = splatsOf(ctx, id),
			Deaths = Awards.count(ctx:GetStat(id, "Deaths")),
			ReachedAt = if type(reached) == "number" then reached else math.huge,
		})
	end
	table.sort(list, better)
	for index, entry in list do
		local previous = list[index - 1]
		entry.Place = if previous ~= nil and sameRecord(previous, entry) then previous.Place else index
	end
	return list
end

local function currentStandings(ctx: MatchContext): { Standing }
	local state = stateOf(ctx)
	if state ~= nil and state.Standings ~= nil then
		return state.Standings
	end
	return standings(ctx)
end

------------------------------------------------------------------------------------------------
-- Definition
------------------------------------------------------------------------------------------------

local FreeForAllMode: Match.ModeDefinition = {
	Id = MODE_ID,
	DisplayName = if catalogEntry then catalogEntry.DisplayName else "Free-for-all",
	Description = if catalogEntry then catalogEntry.Description else "Every inkling for themselves. Your ink is friendly only to you.",
	TeamType = "FreeForAll",
	TeamCount = 0,
	MinPlayers = 1, -- 6-10 target; 1 lets a lone tester (and bot fill) start a match
	MaxPlayers = RULES.MaxPlayers,
	Duration = RULES.Duration,
	ScoreLimit = RULES.ScoreLimit,
	FinalPhaseDuration = MatchConfig.DefaultFinalPhaseDuration,
	AllowOvertime = false,
	HideScoreDuringMatch = false,
	UsesTurf = false,
	UsesObjectives = false,
	RespawnRules = {
		Enabled = true,
		Delay = RULES.RespawnDelay,
		SpawnProtection = RULES.SpawnProtection,
		SuperJumpOnRespawn = false,
		ProtectionEndsOnAttack = true, -- (2026-11-07) firing / throwing / a special / a swing ends it
	},
	-- (2026-11-07) was { Strategy = "FarthestFromEnemies", DropHeight = PlayerConfig.Respawn.DropHeight }
	SpawnRules = { Strategy = "Random", DropHeight = RULES.DropHeight },
	WeaponRules = { Mode = "Loadout", AllowSubWeapons = true, AllowSpecials = true },
	-- (2026-11-07) no team bases in free-for-all: the safe zones (base forcefields) are taken off the map
	MapRules = { RemoveFolders = { "TeamForcefields" } },

	CreateState = function(_ctx: MatchContext): any
		local initial: FreeForAllState = { ReachedAt = {}, Standings = nil }
		return initial
	end,

	OnMatchStarted = function(_ctx: MatchContext) end,

	OnPlayerJoined = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnPlayerLeft = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnPlayerKilled = function(ctx: MatchContext, event: EliminationEvent)
		if type(event) ~= "table" or not isId(event.VictimId) or not isId(event.KillerId) then
			return
		end
		local killerId = event.KillerId :: number
		if killerId == event.VictimId or ctx:GetCombatant(killerId) == nil or ctx:GetCombatant(event.VictimId) == nil then
			return
		end
		ctx:AddCombatantScore(killerId, 1)
		local state = stateOf(ctx)
		if state ~= nil then
			state.ReachedAt[killerId] = ctx:GetElapsed()
		end
	end,

	OnPlayerRespawned = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnObjectiveEvent = function(_ctx: MatchContext, _event: Match.ObjectiveEvent) end,

	Update = function(_ctx: MatchContext, _dt: number) end,

	CheckEndCondition = function(ctx: MatchContext): string?
		local limit = scoreLimit(ctx)
		if limit == nil then
			return nil
		end
		for _, combatant in ctx:GetCombatants() do
			if splatsOf(ctx, combatant.Id) >= limit then
				return REASON.ScoreLimit
			end
		end
		return nil
	end,

	ShouldEnterOvertime = function(_ctx: MatchContext): boolean
		return false
	end,

	DetermineWinner = function(ctx: MatchContext): WinnerResult
		local list = standings(ctx)
		local state = stateOf(ctx)
		if state ~= nil then
			state.Standings = list
		end
		local top, second = list[1], list[2]
		local winner: WinnerResult
		if top == nil or top.Splats <= 0 or (second ~= nil and sameRecord(top, second)) then
			winner = { Kind = "Draw", Reason = REASON.Tie }
		else
			local limit = scoreLimit(ctx)
			local reason = REASON.Time
			if limit ~= nil and top.Splats >= limit then
				reason = REASON.ScoreLimit
			elseif second ~= nil and second.Splats == top.Splats then
				reason = if second.Deaths ~= top.Deaths then REASON.FewerDeaths else REASON.FirstToScore
			end
			winner = { Kind = "Combatant", CombatantId = top.CombatantId, Reason = reason }
		end
		log:Info(
			"match %s on %s: %d combatants, top %s -> %s",
			ctx.MatchId,
			ctx.MapId,
			#list,
			if top ~= nil then string.format("%d with %d splats", top.CombatantId, top.Splats) else "none",
			if winner.Kind == "Combatant" then "combatant " .. tostring(winner.CombatantId) .. " (" .. winner.Reason .. ")" else "draw"
		)
		return winner
	end,

	BuildResults = function(ctx: MatchContext, winner: WinnerResult): MatchResults
		local list = currentStandings(ctx)
		local splatsById: { [number]: number } = {}
		local standingData: { { [string]: number } } = {}
		for _, entry in list do
			splatsById[entry.CombatantId] = entry.Splats
			table.insert(standingData, {
				CombatantId = entry.CombatantId,
				Place = entry.Place,
				Splats = entry.Splats,
				Deaths = entry.Deaths,
			})
		end

		local rows = Awards.collectRows(ctx)
		for _, row in rows do
			row.Score = splatsById[row.CombatantId] or splatsOf(ctx, row.CombatantId)
		end
		local medals = Awards.compute(rows, winner, { TeamIds = NO_TEAMS, Mvp = Awards.MVP_SPLATS })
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
			Teams = {},
			Combatants = combatants,
			ModeData = {
				ScoreLimit = scoreLimit(ctx),
				Standings = standingData,
			},
		}
	end,
}

return FreeForAllMode
