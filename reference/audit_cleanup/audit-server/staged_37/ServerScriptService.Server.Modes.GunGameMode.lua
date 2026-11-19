--!strict
--[[
	GunGameMode — free-for-all up a weapon ladder: main-weapon splats move you to the next weapon;
	the first to finish the ladder wins (Documentation/MODE_API.md §6, Config/GunGameConfig).

	INKWAVE has no gun game, so these are standard rules (decisions recorded in
	Documentation/handoffs/15-modes.md):
	  * Free-for-all (TeamId 0, own ink, per-player paint owners from TeamService), up to 10 players,
	    5:00, no score limit and no overtime.
	  * Everyone starts on step 1 (players joining late too). KillsPerLevel (2) main-weapon splats
	    (EliminationEvent.SourceKind "Weapon") climb one step; FinalLevelKills (1) splat with the last
	    weapon finishes the ladder and wins at once ("Ladder complete"). Bomb, special and credited
	    sea splats count as K/D but do not climb. A splat nobody is credited for (sea, own bomb) costs
	    one step, never below the first; on the first step it costs the progress (SelfSplatDemotes).
	  * Weapons: WeaponRules.Mode "Progression" — MatchService equips nothing; this mode equips the
	    step's weapon through ctx:SetCombatantWeapon (-> WeaponService:Equip) when the match starts,
	    on every step change and again on respawn if an equip failed. A step whose weapon has no
	    archetype implementation yet (Shared/Weapons ArchetypeRegistry) is played with a stand-in:
	    the nearest implemented weapon below it on the ladder, else above it (today every step plays
	    the InkAK until Chat 12 lands). If no weapon can be equipped at all (no WeaponService),
	    the ladder is still tracked and decides the match. Sub weapons and specials stay on (ink
	    keeps charging specials). At the end MatchService hands every participant its own loadout
	    back (loadout snapshot / saved loadout, Chat 09B); the mode no longer restores weapons.
	  * At time: the highest step, then more progress on it, then who got there first ("Highest
	    step" / "First to step"); still equal or nobody climbed = draw ("Tie").
	  * Respawn 3 s, 1.6 s protection, the pad farthest from enemies, 18-stud drop.
	  * Scores shown live: combatant score = ladder steps cleared. Results: Teams = {};
	    Combatants[i].Score = steps cleared (the winner = #Ladder); K/D/A from MatchService; whole
	    TurfPoints; INKWAVE medals ranked with Awards.MVP_OBJECTIVE; ModeData = { Ladder, Weapons
	    (per step, stand-ins resolved, "" = none), KillsPerLevel, FinalLevelKills, Standings = {
	    { CombatantId, Place, Step, Progress, Steps, Finished, WeaponId } } }.
	`GunGameMode.ResolveLadder(isAvailable?)` (not a MatchContext callback) resolves the stand-ins.
	Callbacks never yield and touch the match only through MatchContext.
	Owner: Chat 15.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArchetypeRegistry = require(ReplicatedStorage.Shared.Weapons.ArchetypeRegistry)
local Awards = require(game:GetService("ServerScriptService").Server.Services.ModeService.Awards) -- (audit 2026-11-13, round 4: shared#37) server only
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local GunGameConfig = require(game:GetService("ServerScriptService").Server.Modes.GunGameMode.GunGameConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

type MatchContext = Match.MatchContext
type Combatant = Core.Combatant
type EliminationEvent = Combat.EliminationEvent
type WinnerResult = Match.WinnerResult
type MatchResults = Match.MatchResults

export type Climber = {
	Step: number, -- 1..#Ladder
	Progress: number, -- main-weapon splats on the current step
	Finished: boolean,
	ReachedAt: number, -- elapsed seconds when the current step/progress was reached
	WeaponId: string, -- the weapon this step plays ("" = none available)
	Equipped: boolean, -- SetCombatantWeapon accepted it
}

export type Standing = {
	CombatantId: number,
	Place: number,
	Step: number,
	Progress: number,
	Steps: number, -- steps cleared
	Finished: boolean,
	WeaponId: string,
	ReachedAt: number,
}

export type GunGameState = {
	Weapons: { string }, -- the weapon each step plays (stand-ins resolved)
	Climbers: { [number]: Climber },
	FinisherId: number?,
	Warned: { [string]: boolean },
	Standings: { Standing }?, -- set by DetermineWinner, reused by BuildResults
}

local MODE_ID = "GunGame"
local LADDER = GunGameConfig.Ladder
local STEPS = #LADDER
local NO_TEAMS: { number } = table.freeze({})

local REASON = table.freeze({
	Finished = "Ladder complete",
	Time = "Highest step",
	FirstToStep = "First to step",
	Tie = "Tie",
})

local catalogEntry = ModeCatalog.Get(MODE_ID)
local log = Log.new("GunGameMode")

------------------------------------------------------------------------------------------------
-- Ladder
------------------------------------------------------------------------------------------------

-- A weapon WeaponService can equip: known to WeaponData with an implemented archetype.
local function defaultAvailable(weaponId: string): boolean
	local ok, available = pcall(function(): boolean
		-- (audit 2026-11-13, round 4: shared#23) Exists: the archetype module is there (the server never requires client code)
		local definition = WeaponData.Get(weaponId)
		return definition ~= nil and ArchetypeRegistry.Exists(definition.Archetype)
	end)
	return ok and available == true
end

--[[
	The weapon each ladder step plays: the step's own weapon when available, else the nearest
	available weapon below it on the ladder, else the nearest above it; "" when none is available.
]]
local function resolveLadder(isAvailable: ((string) -> boolean)?): { string }
	local check = isAvailable or defaultAvailable
	local available: { boolean } = {}
	for index, weaponId in LADDER do
		available[index] = check(weaponId)
	end
	local weapons: { string } = {}
	for index, weaponId in LADDER do
		local chosen = ""
		if available[index] then
			chosen = weaponId
		else
			for below = index - 1, 1, -1 do
				if available[below] then
					chosen = LADDER[below]
					break
				end
			end
			if chosen == "" then
				for above = index + 1, STEPS do
					if available[above] then
						chosen = LADDER[above]
						break
					end
				end
			end
		end
		weapons[index] = chosen
	end
	return weapons
end

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function isId(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value > 0 and value < math.huge
end

local function stateOf(ctx: MatchContext): GunGameState?
	local state = ctx.State
	return if type(state) == "table" then state :: GunGameState else nil
end

local function stepsCleared(climber: Climber): number
	return climber.Step - 1 + (if climber.Finished then 1 else 0)
end

local function killsNeeded(step: number): number
	return if step >= STEPS then GunGameConfig.FinalLevelKills else GunGameConfig.KillsPerLevel
end

-- Equips the climber's step weapon through MatchContext (-> WeaponService:Equip).
local function equip(ctx: MatchContext, state: GunGameState, id: number, climber: Climber)
	local weaponId = state.Weapons[climber.Step] or ""
	climber.WeaponId = weaponId
	if weaponId == "" then
		climber.Equipped = false
		return
	end
	local ok = ctx:SetCombatantWeapon(id, weaponId)
	climber.Equipped = ok
	if not ok and not state.Warned[weaponId] then
		state.Warned[weaponId] = true
		log:Warn("could not equip %s for combatant %d; the ladder is still tracked (retried on respawn)", weaponId, id)
	end
end

local function publish(ctx: MatchContext, id: number, climber: Climber)
	ctx:SetCombatantScore(id, stepsCleared(climber))
end

local function addClimber(ctx: MatchContext, state: GunGameState, combatant: Combatant)
	if state.Climbers[combatant.Id] ~= nil then
		return
	end
	local climber: Climber = {
		Step = 1,
		Progress = 0,
		Finished = false,
		ReachedAt = ctx:GetElapsed(),
		WeaponId = "",
		Equipped = false,
	}
	state.Climbers[combatant.Id] = climber
	equip(ctx, state, combatant.Id, climber)
	publish(ctx, combatant.Id, climber)
end

local function setStep(ctx: MatchContext, state: GunGameState, id: number, climber: Climber, step: number)
	local previousWeapon = climber.WeaponId
	climber.Step = step
	climber.Progress = 0
	climber.ReachedAt = ctx:GetElapsed()
	if state.Weapons[step] ~= previousWeapon or not climber.Equipped then
		equip(ctx, state, id, climber)
	else
		climber.WeaponId = state.Weapons[step]
	end
	publish(ctx, id, climber)
end

local function better(a: Standing, b: Standing): boolean
	if a.Steps ~= b.Steps then
		return a.Steps > b.Steps
	elseif a.Progress ~= b.Progress then
		return a.Progress > b.Progress
	elseif a.ReachedAt ~= b.ReachedAt then
		return a.ReachedAt < b.ReachedAt
	end
	return a.CombatantId < b.CombatantId
end

local function sameRecord(a: Standing, b: Standing): boolean
	return a.Steps == b.Steps and a.Progress == b.Progress and a.ReachedAt == b.ReachedAt
end

local function standings(ctx: MatchContext): { Standing }
	local state = stateOf(ctx)
	local list: { Standing } = {}
	for _, combatant in ctx:GetCombatants() do
		local climber = if state ~= nil then state.Climbers[combatant.Id] else nil
		table.insert(list, {
			CombatantId = combatant.Id,
			Place = 0,
			Step = if climber ~= nil then climber.Step else 1,
			Progress = if climber ~= nil then climber.Progress else 0,
			Steps = if climber ~= nil then stepsCleared(climber) else 0,
			Finished = climber ~= nil and climber.Finished,
			WeaponId = if climber ~= nil then climber.WeaponId else "",
			ReachedAt = if climber ~= nil then climber.ReachedAt else math.huge,
		})
	end
	table.sort(list, better)
	for index, entry in list do
		local previous = list[index - 1]
		entry.Place = if previous ~= nil and sameRecord(previous, entry) then previous.Place else index
	end
	return list
end

------------------------------------------------------------------------------------------------
-- Definition
------------------------------------------------------------------------------------------------

local GunGameMode: Match.ModeDefinition = {
	Id = MODE_ID,
	DisplayName = if catalogEntry then catalogEntry.DisplayName else "Gun Game",
	Description = if catalogEntry
		then catalogEntry.Description
		else "Every splat moves you up the weapon ladder. First through the ladder wins.",
	TeamType = "FreeForAll",
	TeamCount = 0,
	MinPlayers = 1, -- 6-10 target; 1 lets a lone tester (and bot fill) start a match
	MaxPlayers = GunGameConfig.MaxPlayers,
	Duration = GunGameConfig.Duration,
	ScoreLimit = nil, -- the ladder is the limit
	FinalPhaseDuration = MatchConfig.DefaultFinalPhaseDuration,
	AllowOvertime = false,
	HideScoreDuringMatch = false,
	UsesTurf = false,
	UsesObjectives = false,
	RespawnRules = {
		Enabled = true,
		Delay = GunGameConfig.RespawnDelay,
		SpawnProtection = PlayerConfig.Respawn.SpawnProtection,
		SuperJumpOnRespawn = false,
	},
	SpawnRules = { Strategy = "FarthestFromEnemies", DropHeight = PlayerConfig.Respawn.DropHeight },
	WeaponRules = { Mode = "Progression", AllowSubWeapons = true, AllowSpecials = true },

	CreateState = function(_ctx: MatchContext): any
		local initial: GunGameState = {
			Weapons = resolveLadder(nil),
			Climbers = {},
			FinisherId = nil,
			Warned = {},
			Standings = nil,
		}
		return initial
	end,

	OnMatchStarted = function(ctx: MatchContext)
		local state = stateOf(ctx)
		if state == nil then
			return
		end
		for _, combatant in ctx:GetCombatants() do
			addClimber(ctx, state, combatant)
		end
	end,

	OnPlayerJoined = function(ctx: MatchContext, combatant: Combatant)
		local state = stateOf(ctx)
		if state ~= nil then
			addClimber(ctx, state, combatant)
		end
	end,

	OnPlayerLeft = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnPlayerKilled = function(ctx: MatchContext, event: EliminationEvent)
		local state = stateOf(ctx)
		if state == nil or type(event) ~= "table" or not isId(event.VictimId) then
			return
		end
		local victimId = event.VictimId
		local killerId = event.KillerId
		local credited = isId(killerId) and killerId ~= victimId

		-- A splat nobody is credited for costs the victim one step.
		if not credited then
			local victim = state.Climbers[victimId]
			if GunGameConfig.SelfSplatDemotes and victim ~= nil and not victim.Finished and ctx:GetCombatant(victimId) ~= nil then
				setStep(ctx, state, victimId, victim, math.max(1, victim.Step - 1))
			end
			return
		end

		local id = killerId :: number
		local climber = state.Climbers[id]
		if
			climber == nil
			or climber.Finished
			or event.SourceKind ~= "Weapon"
			or ctx:GetCombatant(id) == nil
			or ctx:GetCombatant(victimId) == nil
		then
			return
		end
		climber.Progress += 1
		climber.ReachedAt = ctx:GetElapsed()
		if climber.Progress < killsNeeded(climber.Step) then
			return
		end
		if climber.Step >= STEPS then
			climber.Finished = true
			publish(ctx, id, climber)
			if state.FinisherId == nil then
				state.FinisherId = id
			end
			return
		end
		setStep(ctx, state, id, climber, climber.Step + 1)
		if climber.Step == STEPS then
			local combatant = ctx:GetCombatant(id)
			local name = if combatant ~= nil then combatant.DisplayName else tostring(id)
			ctx:Announce("Banner", {
				Id = "FinalWeapon",
				CombatantId = id,
				WeaponId = climber.WeaponId,
				Text = string.upper(name) .. " HAS THE FINAL WEAPON!",
			})
		end
	end,

	-- Retry a failed equip when the combatant comes back (WeaponService may have been busy/missing).
	OnPlayerRespawned = function(ctx: MatchContext, combatant: Combatant)
		local state = stateOf(ctx)
		local climber = if state ~= nil then state.Climbers[combatant.Id] else nil
		if state ~= nil and climber ~= nil and not climber.Equipped and climber.WeaponId ~= "" then
			equip(ctx, state, combatant.Id, climber)
		end
	end,

	OnObjectiveEvent = function(_ctx: MatchContext, _event: Match.ObjectiveEvent) end,

	Update = function(_ctx: MatchContext, _dt: number) end,

	CheckEndCondition = function(ctx: MatchContext): string?
		local state = stateOf(ctx)
		if state ~= nil and state.FinisherId ~= nil then
			return REASON.Finished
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
		local finisher = if state ~= nil then state.FinisherId else nil
		local winner: WinnerResult
		if finisher ~= nil and ctx:GetCombatant(finisher) ~= nil then
			winner = { Kind = "Combatant", CombatantId = finisher, Reason = REASON.Finished }
		else
			local top, second = list[1], list[2]
			if top == nil or (top.Steps == 0 and top.Progress == 0) or (second ~= nil and sameRecord(top, second)) then
				winner = { Kind = "Draw", Reason = REASON.Tie }
			else
				local reason = if second ~= nil and second.Steps == top.Steps and second.Progress == top.Progress
					then REASON.FirstToStep
					else REASON.Time
				winner = { Kind = "Combatant", CombatantId = top.CombatantId, Reason = reason }
			end
		end
		log:Info(
			"match %s on %s: %d climber(s) -> %s",
			ctx.MatchId,
			ctx.MapId,
			#list,
			if winner.Kind == "Combatant" then "combatant " .. tostring(winner.CombatantId) .. " (" .. winner.Reason .. ")" else "draw"
		)
		return winner
	end,

	BuildResults = function(ctx: MatchContext, winner: WinnerResult): MatchResults
		local state = stateOf(ctx)
		local cached = if state ~= nil then state.Standings else nil
		local list: { Standing } = if cached ~= nil then cached else standings(ctx)
		local stepsById: { [number]: number } = {}
		local standingData: { { [string]: any } } = {}
		for _, entry in list do
			stepsById[entry.CombatantId] = entry.Steps
			table.insert(standingData, {
				CombatantId = entry.CombatantId,
				Place = entry.Place,
				Step = entry.Step,
				Progress = entry.Progress,
				Steps = entry.Steps,
				Finished = entry.Finished,
				WeaponId = entry.WeaponId,
			})
		end

		local rows = Awards.collectRows(ctx)
		for _, row in rows do
			row.Score = stepsById[row.CombatantId] or 0
		end
		local medals = Awards.compute(rows, winner, { TeamIds = NO_TEAMS, Mvp = Awards.MVP_OBJECTIVE })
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

		-- Pre-match loadouts come back through MatchService at Resetting (Chat 09B).
		return {
			MatchId = ctx.MatchId,
			ModeId = ctx.ModeId,
			MapId = ctx.MapId,
			DurationPlayed = ctx:GetElapsed(),
			Winner = winner,
			Teams = {},
			Combatants = combatants,
			ModeData = {
				Ladder = table.clone(LADDER),
				Weapons = if state ~= nil then table.clone(state.Weapons) else resolveLadder(nil),
				KillsPerLevel = GunGameConfig.KillsPerLevel,
				FinalLevelKills = GunGameConfig.FinalLevelKills,
				Standings = standingData,
			},
		}
	end,
}

-- Not a MatchContext callback: resolves the per-step weapons (tests pass their own availability).
(GunGameMode :: any).ResolveLadder = resolveLadder

return GunGameMode
