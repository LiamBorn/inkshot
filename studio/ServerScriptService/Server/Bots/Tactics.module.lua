--!strict
--[[
	Tactics — mode-aware positioning for bots (Chat 45; tuning and the reasons: BotConfig.Tactics).

	INKWAVE's brain is a Turf War brain: its paint goals score unpainted / enemy ink plus progress toward the enemy
	pad, and its respawn super jump picks the living teammate closest to the enemy pad. In a mode without turf to
	win that walks the bots to the enemy spawn and keeps them there (measured in a bots-only Team Deathmatch on
	TidewaterPlaza: bot-time in the enemy third of the field rose from 4 % in round minutes 1-4 to 49 % in minute
	4-5, every bot inside the enemy spawn zone in Paint mode; handoff 45). A tactic, per mode
	(BotConfig.Tactics.ByMode), replaces those choices:

	  * the enemy SPAWN ZONE (CampRadius around the enemy pad top, horizontal): never a goal (AvoidRadius: roam,
	    hunt, retreat, refill, super jump landing); a chase may cross into it for at most MaxLinger seconds, then
	    the bot leaves and ignores enemies inside it for LeaveCooldown seconds (StepZone); an enemy standing inside
	    it is engaged only in self-defence or return fire, a spawn-protected enemy never (Engageable);
	  * roam goals (GoalScore): the contested front line, regrouping with teammates in a fight, the own flag's
	    home (Capture the Flag), away from the own pad; ink counts less than in Turf War;
	  * the respawn super jump (PickSuperJump): the teammate nearest the action, outside the enemy spawn zone
	    (CampRadius).
	Modes without a tactic ("Turf": Turf War and the modes outside the rotation) keep INKWAVE's behaviour:
	Profile() returns nil and BotBrain takes its INKWAVE paths unchanged.
	Pure: positions in, decisions out (BotBrain owns the state, BotService the world view).
	Owner: Chat 45.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local BotMath = require(script.Parent.BotMath)
local Perception = require(script.Parent.Perception)
local UtilityAI = require(script.Parent.UtilityAI)

local TACTICS = BotConfig.Tactics
local PAINT = BotConfig.Paint

export type Profile = BotConfig.TacticProfile
export type Candidate = Perception.Candidate

-- What the roam goal score needs besides the goal itself (built once per goal pick).
export type GoalContext = {
	OwnPad: Vector3?,
	EnemyPad: Vector3?,
	Fights: { Vector3 }, -- feet of teammates in a fight
	Defend: Vector3?, -- the own flag's home (Capture the Flag)
}

-- A super jump candidate (BotBrain.Teammate).
export type JumpMate = { Id: number, Feet: Vector3, Alive: boolean, Available: boolean, Fighting: boolean? }

-- One bot's linger state: since when its feet are inside the zone (-1 = outside), until when it leaves.
export type ZoneState = { Since: number, LeaveUntil: number }

local Tactics = {}

Tactics.Turf = "Turf" -- the tactic of every mode BotConfig.Tactics.ByMode does not list (INKWAVE)

-- The tactic name of a mode id ("Turf" for unknown or missing ids).
function Tactics.ForMode(modeId: string?): string
	if type(modeId) ~= "string" then
		return Tactics.Turf
	end
	return TACTICS.ByMode[modeId] or Tactics.Turf
end

-- The tuning of a tactic; nil for "Turf" / unknown names (the INKWAVE behaviour).
function Tactics.Profile(name: string?): Profile?
	if name == nil then
		return nil
	end
	return TACTICS.Profiles[name]
end

-- Horizontal distance from `position` to a pad top (math.huge without a pad).
function Tactics.PadDistance(pad: Vector3?, position: Vector3): number
	if pad == nil then
		return math.huge
	end
	return BotMath.HorizontalDistance(pad, position)
end

-- `position` lies in the enemy spawn zone (the linger and engagement rules).
function Tactics.InZone(profile: Profile, enemyPad: Vector3?, position: Vector3): boolean
	return Tactics.PadDistance(enemyPad, position) < profile.CampRadius
end

-- `position` may not be a goal (roam, hunt, retreat, refill, super jump landing).
function Tactics.Avoided(profile: Profile, enemyPad: Vector3?, position: Vector3): boolean
	return Tactics.PadDistance(enemyPad, position) < profile.AvoidRadius
end

function Tactics.NewZoneState(): ZoneState
	return { Since = -1, LeaveUntil = -math.huge }
end

-- Forget the zone (a new life).
function Tactics.ResetZone(zone: ZoneState)
	zone.Since = -1
	zone.LeaveUntil = -math.huge
end

--[[
	One step of the linger rule. `inZone`: the bot's feet are inside the zone; `exempt`: it follows a mode
	objective (Capture the Flag plans go where the flags are). Returns true on the step the bot must leave: it has
	been inside for more than MaxLinger seconds; it then ignores enemies inside the zone until zone.LeaveUntil. A
	bot still inside MaxLinger seconds later is sent out again.
]]
function Tactics.StepZone(zone: ZoneState, profile: Profile, inZone: boolean, exempt: boolean, now: number): boolean
	if not inZone or exempt then
		zone.Since = -1
		return false
	end
	if zone.Since < 0 then
		zone.Since = now
		return false
	end
	if now - zone.Since > profile.MaxLinger then
		zone.Since = now
		zone.LeaveUntil = now + profile.LeaveCooldown
		return true
	end
	return false
end

-- The bot left the zone less than LeaveCooldown seconds ago (it ignores enemies inside it).
function Tactics.Leaving(zone: ZoneState, now: number): boolean
	return now < zone.LeaveUntil
end

--[[
	Whether the bot may engage `candidate`: never a spawn-protected enemy (shots would do nothing); one standing in
	the enemy spawn zone only in self-defence (closer than SelfDefense) or return fire (the bot was hit within
	ReturnFireWindow seconds), and not at all while the bot is leaving the zone.
]]
function Tactics.Engageable(
	profile: Profile,
	enemyPad: Vector3?,
	feet: Vector3,
	candidate: Candidate,
	lastDamageAge: number,
	leaving: boolean
): boolean
	if candidate.Protected == true then
		return false
	end
	if not Tactics.InZone(profile, enemyPad, candidate.Feet) then
		return true
	end
	if leaving then
		return false
	end
	return (candidate.Feet - feet).Magnitude < profile.SelfDefense or lastDamageAge < profile.ReturnFireWindow
end

-- The engageable candidates, written into `out` (cleared first; the caller reuses it).
function Tactics.Filter(
	out: { Candidate },
	profile: Profile,
	enemyPad: Vector3?,
	feet: Vector3,
	candidates: { Candidate },
	lastDamageAge: number,
	leaving: boolean
): { Candidate }
	table.clear(out)
	for _, candidate in candidates do
		if Tactics.Engageable(profile, enemyPad, feet, candidate, lastDamageAge, leaving) then
			table.insert(out, candidate)
		end
	end
	return out
end

--[[
	Roam goal utility (Paint mode's utility sampling in a mode with a tactic); nil when the goal lies in the
	avoided zone around the enemy pad. Units as UtilityAI.PaintGoalScore (INKWAVE: ink fractions x weight, metres
	x Paint.GoalDistanceWeight, noise x Paint.GoalNoise, Paint.TeammateGoalPenalty per teammate goal nearby):
	  (empty + 1.25 enemy) x InkWeight - 0.18 x metres away + FrontWeight x max(0, 1 - |progress - FrontProgress| /
	  FrontWidth) - HomePenalty (near the own pad) + RegroupWeight (near a teammate in a fight) + DefendWeight (near
	  the own flag's home) + 2.5 U - 4 x crowding.
	`distance` = studs from the bot (horizontal).
]]
function Tactics.GoalScore(
	profile: Profile,
	context: GoalContext,
	position: Vector3,
	distance: number,
	stats: UtilityAI.RegionStats,
	noise: number,
	crowding: number
): number?
	local enemyPad, ownPad = context.EnemyPad, context.OwnPad
	if Tactics.Avoided(profile, enemyPad, position) then
		return nil
	end
	local score = (stats.Empty + stats.Enemy * PAINT.GoalEnemyWeight) * profile.InkWeight
		- BotMath.StudsToMeters(distance) * PAINT.GoalDistanceWeight
		+ noise * PAINT.GoalNoise
		- crowding * PAINT.TeammateGoalPenalty
	if ownPad ~= nil and enemyPad ~= nil then
		local progress = UtilityAI.Progress(position, ownPad, enemyPad)
		score += profile.FrontWeight * math.max(0, 1 - math.abs(progress - profile.FrontProgress) / profile.FrontWidth)
	end
	if Tactics.PadDistance(ownPad, position) < profile.HomeRadius then
		score -= profile.HomePenalty
	end
	local regroup2 = profile.RegroupRadius * profile.RegroupRadius
	for _, fight in context.Fights do
		local dx, dz = fight.X - position.X, fight.Z - position.Z
		if dx * dx + dz * dz < regroup2 then
			score += profile.RegroupWeight
			break
		end
	end
	if Tactics.PadDistance(context.Defend, position) < profile.DefendRadius then
		score += profile.DefendWeight
	end
	return score
end

-- The last sighting of a lost target is still worth walking to: fresh, outside the avoided zone, not reached.
function Tactics.HuntValid(profile: Profile, enemyPad: Vector3?, feet: Vector3, point: Vector3?, untilTime: number, now: number): boolean
	if point == nil or now >= untilTime then
		return false
	end
	if Tactics.Avoided(profile, enemyPad, point) then
		return false
	end
	return BotMath.HorizontalDistance(point, feet) > profile.HuntArrive
end

--[[
	The respawn super jump target: among living, available teammates farther than `minDistance` and outside the
	enemy spawn zone (CampRadius: Team Deathmatch 40 studs, Capture the Flag the pad itself, so attackers at the
	enemy flag can be reinforced), the best by JumpFightingBonus (in a fight) + JumpCarrierBonus (carries the
	enemy flag) - JumpFrontWeight x |progress - FrontProgress|; nil when none qualifies (INKWAVE: the one closest to
	the enemy pad).
]]
function Tactics.PickSuperJump(
	profile: Profile,
	selfId: number,
	feet: Vector3,
	mates: { JumpMate },
	ownPad: Vector3?,
	enemyPad: Vector3?,
	carrierId: number?,
	minDistance: number
): number?
	local best: number? = nil
	local bestScore = -math.huge
	for _, mate in mates do
		if mate.Id == selfId or not mate.Alive or not mate.Available then
			continue
		end
		if (mate.Feet - feet).Magnitude <= minDistance or Tactics.InZone(profile, enemyPad, mate.Feet) then
			continue
		end
		local score = 0
		if mate.Fighting == true then
			score += profile.JumpFightingBonus
		end
		if carrierId ~= nil and mate.Id == carrierId then
			score += profile.JumpCarrierBonus
		end
		if ownPad ~= nil and enemyPad ~= nil then
			score -= profile.JumpFrontWeight * math.abs(UtilityAI.Progress(mate.Feet, ownPad, enemyPad) - profile.FrontProgress)
		end
		if score > bestScore then
			best, bestScore = mate.Id, score
		end
	end
	return best
end

return table.freeze(Tactics)
