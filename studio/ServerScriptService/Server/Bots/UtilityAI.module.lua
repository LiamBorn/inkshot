--!strict
--[[
	UtilityAI — the bot's decisions as scores (INKWAVE @ 53b9aa3 src/game/bots.js:78-104, 172-194,
	294-308, 364-403), deterministic for a seeded Random.

	Mode selection: every mode gets a utility and the highest wins (the current mode gets a small
	commitment bonus). The utilities reproduce INKWAVE's rule order exactly:
	  Retreat 1.0   active retreat (2.2-3.6 s; ends early above 85 % HP, or above 60 % with no target),
	                or a new retreat: visible target and (HP < 34 %, hit within 0.8 s, not a roller,
	                or HP < 20 %), triggered at rate RateFromPerFrame(0.6) * (1 - RiskTolerance)
	  Refill  0.9   ink < 12 % (unless duelling a visible target with > 5 % ink, rollers excepted),
	                kept until ink >= U(85 %, 95 %)
	  Fight   0.6   a target (+0.05 visible)
	  Paint   0.3   otherwise
	  Objective     mode objectives (ours; INKWAVE has no flags), the utility the brain computes from
	                the objective state (BotConfig.Objectives): carrying the enemy flag home 0.95,
	                returning the own dropped flag 0.7, attackers going for the enemy flag 0.5 or
	                escorting a carrier 0.45
	Candidate scoring (utility sampling): paint goals 12 (empty + 1.25 enemy) - 0.18 d + 4 clamp(progress,
	0, 0.8) + 2.5 U - 4 per teammate goal within 7 m (distances in metres, as INKWAVE); retreat points
	6 own + 0.8 away - 0.15 r + 4 (breaks line of sight); refill: nearest point with > 60 % own ink.
	Action chances are rates (GAMEPLAY Q9, BotMath).
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local BotMath = require(script.Parent.BotMath)

local MODES = BotConfig.Modes
local PAINT = BotConfig.Paint
local RETREAT = BotConfig.Retreat
local ACTIONS = BotConfig.Actions
local FIGHT = BotConfig.Fight
local WEAPONS = BotConfig.Weapons

export type Mode = "Paint" | "Fight" | "Refill" | "Retreat" | "Objective"
export type Profile = BotConfig.DifficultyProfile
-- A thrown sub weapon's bot rules (SubWeaponConfig.Subs.<Id>.Bots + InkCost; Server/Bots/BotActions).
export type BombRules = { MinRange: number, MaxRange: number, MinInk: number, InkCost: number }

export type Context = {
	Now: number,
	Ink: number, -- 0..1
	Health: number, -- 0..1
	HasTarget: boolean,
	TargetVisible: boolean,
	LastDamageAge: number, -- seconds since the last damage taken (math.huge = never)
	Melee: boolean, -- roller-like weapons never retreat on low HP and duel on low ink
	Objective: number?, -- utility of the mode objective (0 / nil = none)
}

export type State = {
	Mode: Mode,
	ModeSince: number,
	RetreatUntil: number,
	RefillUntil: number, -- ink fraction that ends a refill
}

export type Scores = { Paint: number, Fight: number, Refill: number, Retreat: number, Objective: number }

local UtilityAI = {}

local MODE_ORDER: { Mode } = { "Retreat", "Refill", "Objective", "Fight", "Paint" }
UtilityAI.Modes = table.freeze(MODE_ORDER)

function UtilityAI.newState(now: number): State
	return { Mode = "Paint", ModeSince = now, RetreatUntil = -math.huge, RefillUntil = 0 }
end

-- Discipline (INKWAVE fireDiscipline) = 1 - RiskTolerance.
function UtilityAI.Discipline(profile: Profile): number
	return 1 - profile.RiskTolerance
end

-- The retreat trigger holds (a visible threat and a losing duel).
function UtilityAI.RetreatCondition(context: Context): boolean
	if not (context.HasTarget and context.TargetVisible) then
		return false
	end
	if context.Health < MODES.RetreatHealthCritical then
		return true
	end
	return context.Health < MODES.RetreatHealth and not context.Melee and context.LastDamageAge < MODES.RetreatDamageWindow
end

-- Rate (per second) at which a bot meeting the retreat condition starts retreating.
function UtilityAI.RetreatRate(profile: Profile): number
	return BotMath.RateFromPerFrame(MODES.RetreatChancePerFrame60 * UtilityAI.Discipline(profile))
end

-- The low-ink refill trigger (INKWAVE: not while duelling a visible target with some ink left).
function UtilityAI.RefillCondition(context: Context): boolean
	if context.Ink >= MODES.RefillInk then
		return false
	end
	local duelling = context.HasTarget and context.TargetVisible and not context.Melee and context.Ink > MODES.RefillDuelInk
	return not duelling
end

-- Whether an active retreat should end now.
function UtilityAI.RetreatOver(state: State, context: Context): boolean
	return context.Health > MODES.RetreatEndHealth
		or context.Now >= state.RetreatUntil
		or (not context.HasTarget and context.Health > MODES.RetreatEndHealthNoTarget)
end

--[[
	Utilities of every mode for the context, given whether a retreat is (or just became) active and
	whether a refill is active. Pure: no randomness.
]]
function UtilityAI.Score(state: State, context: Context, retreatActive: boolean): Scores
	local scores: Scores = { Paint = MODES.PaintUtility, Fight = 0, Refill = 0, Retreat = 0, Objective = context.Objective or 0 }
	if retreatActive then
		scores.Retreat = MODES.RetreatUtility
	end
	-- A retreat that ends this step counts as paint for the refill rule (INKWAVE runs both in one frame).
	local effective: Mode = if state.Mode == "Retreat" and not retreatActive then "Paint" else state.Mode
	local refilling = effective == "Refill" and context.Ink < state.RefillUntil
	if effective ~= "Retreat" and (refilling or (effective ~= "Refill" and UtilityAI.RefillCondition(context))) then
		scores.Refill = MODES.RefillUtility
	end
	if context.HasTarget then
		scores.Fight = MODES.FightUtility + (if context.TargetVisible then MODES.FightVisibleBonus else 0)
	end
	local current: Mode = state.Mode
	scores[current] = (scores :: any)[current] + (if (scores :: any)[current] > 0 then MODES.CommitmentBonus else 0)
	return scores
end

-- Highest utility; ties go to the earlier mode in Retreat, Refill, Objective, Fight, Paint.
function UtilityAI.Best(scores: Scores): Mode
	local best: Mode = "Retreat"
	local bestScore = scores.Retreat
	if scores.Refill > bestScore then
		best, bestScore = "Refill", scores.Refill
	end
	if scores.Objective > bestScore then
		best, bestScore = "Objective", scores.Objective
	end
	if scores.Fight > bestScore then
		best, bestScore = "Fight", scores.Fight
	end
	if scores.Paint > bestScore then
		best = "Paint"
	end
	return best
end

--[[
	One decision step (every tick): rolls the retreat trigger with its rate over `dt`, scores the modes
	and switches. Returns the chosen mode and whether it changed.
]]
function UtilityAI.Decide(state: State, context: Context, profile: Profile, rng: Random, dt: number): (Mode, boolean)
	local retreatActive = false
	if state.Mode == "Retreat" then
		retreatActive = not UtilityAI.RetreatOver(state, context)
	elseif UtilityAI.RetreatCondition(context) and BotMath.Roll(rng, UtilityAI.RetreatRate(profile), dt) then
		retreatActive = true
		state.RetreatUntil = context.Now + BotMath.Uniform(rng, MODES.RetreatDuration)
	end
	local scores = UtilityAI.Score(state, context, retreatActive)
	local chosen: Mode = UtilityAI.Best(scores)
	local changed = chosen ~= state.Mode
	if changed then
		if chosen == "Refill" then
			state.RefillUntil = BotMath.Uniform(rng, MODES.RefillUntil)
		end
		state.Mode = chosen
		state.ModeSince = context.Now
	end
	return state.Mode, changed
end

--------------------------------------------------------------------------------------------------
-- Mode objectives
--------------------------------------------------------------------------------------------------

-- What a bot knows about a mode objective (ObjectiveService:GetObjectiveState, public knowledge).
export type ObjectiveView = {
	Id: string,
	Kind: string, -- "Flag"
	TeamId: number, -- the owning team
	Status: string, -- "Home" | "Carried" | "Dropped"
	Position: Vector3,
	HomePosition: Vector3,
	CarrierId: number?,
}

export type ObjectivePlan = {
	Kind: "Carry" | "Return" | "Hunt" | "Attack" | "Escort",
	Utility: number,
	Target: Vector3,
	Carrying: boolean, -- carriers stay in kid form (Capture the Flag)
	-- (Chat 45) a carrier whose own flag is away: it cannot capture yet, so it keeps moving near home (BotBrain).
	-- (2026-10-11) only under the classic rule (FlagConfig.RequireOwnFlagHome = true); by default a carrier scores
	-- with its own flag away, so it is never waiting and runs straight onto its stand.
	Waiting: boolean?,
}

--[[
	Capture the Flag: carry the enemy flag home, return the own dropped flag, hunt the own flag's carrier,
	attackers go for the enemy flag or escort the teammate carrying it (utilities: BotConfig.Objectives). nil
	when nothing applies. (Chat 45) Attackers leave the hunt to the defenders and keep attacking, except while
	their team also carries the enemy flag: then everyone hunts (the carrier waits at home for its own flag).
	(2026-10-11, user request: "make it so that they are able to do this even if there flag is gone") That wait
	and the standoff hunt belong to the classic rule only (`requireOwnFlagHome`, default
	FlagConfig.RequireOwnFlagHome). Without it a carrier never waits (straight to its stand, it scores there) and
	in a standoff the attackers escort their carrier while the defenders hunt the enemy one.
]]
function UtilityAI.FlagObjective(
	objectives: { ObjectiveView },
	selfId: number,
	teamId: number,
	attacker: boolean,
	requireOwnFlagHome: boolean?
): ObjectivePlan?
	local OBJ = BotConfig.Objectives
	local requireHome = if requireOwnFlagHome == nil then FlagConfig.RequireOwnFlagHome else requireOwnFlagHome
	local own: ObjectiveView? = nil
	local enemy: ObjectiveView? = nil
	for _, objective in objectives do
		if objective.Kind ~= "Flag" then
			continue
		end
		if objective.TeamId == teamId then
			own = objective
		elseif objective.TeamId ~= 0 and enemy == nil then
			enemy = objective
		end
	end
	if enemy ~= nil and enemy.Status == "Carried" and enemy.CarrierId == selfId then
		if own == nil then
			return nil
		end
		return {
			Kind = "Carry",
			Utility = OBJ.CarryUtility,
			Target = own.HomePosition,
			Carrying = true,
			Waiting = requireHome and own.Status ~= "Home",
		}
	end
	if own ~= nil and own.Status == "Dropped" then
		return { Kind = "Return", Utility = OBJ.ReturnUtility, Target = own.Position, Carrying = false }
	end
	if own ~= nil and own.Status == "Carried" then
		local standoff = requireHome and enemy ~= nil and enemy.Status == "Carried"
		if not attacker or standoff or enemy == nil then
			return { Kind = "Hunt", Utility = OBJ.HuntUtility, Target = own.Position, Carrying = false }
		end
	end
	if attacker and enemy ~= nil then
		if enemy.Status == "Carried" then
			return { Kind = "Escort", Utility = OBJ.EscortUtility, Target = enemy.Position, Carrying = false }
		end
		return { Kind = "Attack", Utility = OBJ.AttackUtility, Target = enemy.Position, Carrying = false }
	end
	return nil
end

--------------------------------------------------------------------------------------------------
-- Candidate scoring
--------------------------------------------------------------------------------------------------

export type RegionStats = { Own: number, Enemy: number, Empty: number, Samples: number }

--[[
	Paint goal utility (INKWAVE bots.js:377-381). `distance` in studs (horizontal), `progress` 0 at the
	own base .. 1 at the enemy base, `crowding` = teammate goals within TeammateGoalRadius.
]]
function UtilityAI.PaintGoalScore(stats: RegionStats, distance: number, progress: number, noise: number, crowding: number): number
	local value = (stats.Empty + stats.Enemy * PAINT.GoalEnemyWeight) * PAINT.GoalEmptyWeight
	local score = value
		- BotMath.StudsToMeters(distance) * PAINT.GoalDistanceWeight
		+ BotMath.Clamp(progress, 0, PAINT.GoalProgressMax) * PAINT.GoalProgressWeight
		+ noise * PAINT.GoalNoise
		- crowding * PAINT.TeammateGoalPenalty
	return score
end

--[[
	Retreat point utility (INKWAVE bots.js:302-303). `radius` = studs from the bot, `gained` = studs of
	horizontal distance gained from the threat, `breaksSight` = the threat cannot see the point.
]]
function UtilityAI.RetreatPointScore(ownFraction: number, gained: number, radius: number, breaksSight: boolean): number
	return ownFraction * RETREAT.OwnWeight
		+ BotMath.StudsToMeters(gained) * RETREAT.AwayWeight
		- BotMath.StudsToMeters(radius) * RETREAT.DistanceWeight
		+ (if breaksSight then RETREAT.CoverBonus else 0)
end

-- Progress of a point along the field: 0 at the own pad, 1 at the enemy pad (INKWAVE bots.js:376).
function UtilityAI.Progress(point: Vector3, ownPad: Vector3, enemyPad: Vector3): number
	local total = BotMath.HorizontalDistance(ownPad, enemyPad)
	if total < 1e-6 then
		return 0
	end
	return 1 - BotMath.HorizontalDistance(point, enemyPad) / total
end

-- Rate (per second) of throwing a bomb while the fight conditions hold (INKWAVE 0.02 x (1 + fd) per frame).
function UtilityAI.BombRate(profile: Profile): number
	return BotMath.RateFromPerFrame(ACTIONS.BombChancePerFrame60 * (1 + UtilityAI.Discipline(profile)))
end

-- Rate of the dodge hop in the window after a hit (INKWAVE 30 % per frame).
function UtilityAI.DodgeRate(): number
	return BotMath.RateFromPerFrame(FIGHT.DodgeChancePerFrame60)
end

-- Rate of using a ready special while painting where the area is not yet ours (INKWAVE 1 % per frame).
function UtilityAI.PaintSpecialRate(): number
	return BotMath.RateFromPerFrame(PAINT.SpecialChancePerFrame60)
end

-- Rate of a dualies dodge roll while its conditions hold (INKWAVE 0.08 per frame).
function UtilityAI.DualiesRollRate(): number
	return BotMath.RateFromPerFrame(WEAPONS.DualiesRollChancePerFrame60)
end

--[[
	Whether a bomb throw makes sense now: the sub weapon's bot rules (SubWeaponConfig.Subs.<Id>.Bots:
	MinRange < distance < MaxRange, ink > MinInk; INKWAVE 5-14 m, ink > 78) and the cooldown.
]]
function UtilityAI.BombWindow(distance: number, ink: number, rules: BombRules?, cooldownOver: boolean): boolean
	return rules ~= nil and cooldownOver and distance > rules.MinRange and distance < rules.MaxRange and ink > rules.MinInk
end

-- Whether a ready special is useful against a target at `distance`: within its Bots.Range
-- (SpecialConfig; INKWAVE Tidal Slam 4.5 m, Ink Tempest 16 m). A range of 0 never is.
function UtilityAI.SpecialUseful(range: number, distance: number): boolean
	return range > 0 and distance < range
end

return table.freeze(UtilityAI)
