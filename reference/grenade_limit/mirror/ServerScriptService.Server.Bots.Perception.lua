--!strict
--[[
	Perception — which enemy a bot is aware of (INKWAVE @ 53b9aa3 src/game/bots.js:317-350), with the
	timers in seconds instead of INKWAVE's fixed 0.2 steps per perception tick (GAMEPLAY Q9):

	  * candidates: living enemies in the match within the difficulty's Awareness; enemies submerged
	    in their ink are invisible beyond 12 studs unless moving faster than 28 studs/s within 36;
	    line of sight from the eye (feet + 5.2) to the target (feet + 4 kid / 1.2 squid);
	  * score = distance - 16 for the current target (stickiness); lowest wins;
	  * a new target: reaction Reaction * U(0.7, 1.3) (first shot after reaction - 0.2 s), and the
	    caller starts the aim acquisition error (AimModel.Acquire);
	  * "visible" for SeeMemory (1.2 s) after the last sighting; dropped after LoseAfter (2.5 s) unseen,
	    at once when farther than Awareness + 24 on a tick that sees nobody, or when dead / gone.
	Fairness: the bot tracks a target live only while its last perception tick saw it; otherwise it
	uses the last seen position (extrapolated at most ExtrapolateMax), never the hidden true position.
	Pure: the line-of-sight test and the target lookup are injected.
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local AimModel = require(script.Parent.AimModel)

local P = BotConfig.Perception

export type Profile = BotConfig.DifficultyProfile

-- What a bot may know about another combatant.
export type Candidate = {
	Id: number,
	Feet: Vector3,
	Velocity: Vector3,
	Squid: boolean, -- squid form (lower aim point)
	Submerged: boolean, -- swimming in own ink (hidden unless close / fast)
	Alive: boolean,
	Protected: boolean?, -- (Chat 45) spawn-protected (shots do nothing); Tactics skips it, Perception ignores it
}

export type State = {
	TargetId: number?,
	AcquiredAt: number,
	Reaction: number,
	ReadyAt: number, -- first allowed shot
	SeenAt: number, -- -math.huge = never
	SeenOnLastThink: boolean,
	LastThinkAt: number,
	LastSeenFeet: Vector3,
	LastSeenVelocity: Vector3,
	LastSeenSquid: boolean,
	LostSince: number?,
}

export type LineOfSight = (from: Vector3, to: Vector3) -> boolean
export type Lookup = (id: number) -> Candidate?

local Perception = {}

function Perception.new(): State
	return {
		TargetId = nil,
		AcquiredAt = -math.huge,
		Reaction = 0,
		ReadyAt = math.huge,
		SeenAt = -math.huge,
		SeenOnLastThink = false,
		LastThinkAt = -math.huge,
		LastSeenFeet = Vector3.zero,
		LastSeenVelocity = Vector3.zero,
		LastSeenSquid = false,
		LostSince = nil,
	}
end

function Perception.Clear(state: State)
	state.TargetId = nil
	state.AcquiredAt = -math.huge
	state.ReadyAt = math.huge
	state.SeenAt = -math.huge
	state.SeenOnLastThink = false
	state.LostSince = nil
end

-- Whether `candidate` can be noticed from `selfFeet` (awareness, swim concealment); nil distance when not.
function Perception.Noticeable(profile: Profile, selfFeet: Vector3, candidate: Candidate): number?
	if not candidate.Alive then
		return nil
	end
	local distance = (candidate.Feet - selfFeet).Magnitude
	if distance > profile.Awareness then
		return nil
	end
	if candidate.Submerged and distance > P.SwimHiddenBeyond then
		local v = candidate.Velocity
		local speed = math.sqrt(v.X * v.X + v.Z * v.Z)
		if not (speed > P.SwimFastSpeed and distance < P.SwimFastDistance) then
			return nil
		end
	end
	return distance
end

function Perception.TargetPoint(candidate: Candidate): Vector3
	local height = if candidate.Squid then P.TargetHeightSquid else P.TargetHeightKid
	return candidate.Feet + Vector3.new(0, height, 0)
end

--[[
	One perception tick. Returns true when a NEW target was acquired (the caller starts the aim
	acquisition error and replans). `lookup` gives the live snapshot of the current target (for the
	death / distance drop tests).
]]
function Perception.Think(
	state: State,
	profile: Profile,
	selfFeet: Vector3,
	candidates: { Candidate },
	lineOfSight: LineOfSight,
	lookup: Lookup,
	now: number,
	rng: Random
): boolean
	state.LastThinkAt = now
	local eye = selfFeet + Vector3.new(0, P.EyeHeight, 0)
	local best: Candidate? = nil
	local bestScore = math.huge
	for _, candidate in candidates do
		local distance = Perception.Noticeable(profile, selfFeet, candidate)
		if distance == nil then
			continue
		end
		local score = distance - (if candidate.Id == state.TargetId then P.TargetStickiness else 0)
		if score >= bestScore then
			continue -- cannot win: skip the line-of-sight ray
		end
		if not lineOfSight(eye, Perception.TargetPoint(candidate)) then
			continue
		end
		bestScore = score
		best = candidate
	end

	if best ~= nil then
		local acquired = best.Id ~= state.TargetId
		if acquired then
			state.TargetId = best.Id
			state.AcquiredAt = now
			state.Reaction = AimModel.SampleReaction(profile, rng)
			state.ReadyAt = now + AimModel.ReactionDelay(state.Reaction)
		end
		state.SeenAt = now
		state.SeenOnLastThink = true
		state.LastSeenFeet = best.Feet
		state.LastSeenVelocity = best.Velocity
		state.LastSeenSquid = best.Squid
		state.LostSince = nil
		return acquired
	end

	state.SeenOnLastThink = false
	local targetId = state.TargetId
	if targetId ~= nil then
		local live = lookup(targetId)
		if live == nil or not live.Alive then
			Perception.Clear(state)
			return false
		end
		state.LostSince = state.LostSince or now
		local lostFor = now - (state.LostSince :: number)
		if lostFor > P.LoseAfter or (live.Feet - selfFeet).Magnitude > profile.Awareness + P.DropBeyondAwareness then
			Perception.Clear(state)
		end
	end
	return false
end

-- Drops a target that died or left (checked every tick, INKWAVE `if (tgt && !tgt.alive)`).
function Perception.Validate(state: State, lookup: Lookup)
	local targetId = state.TargetId
	if targetId == nil then
		return
	end
	local live = lookup(targetId)
	if live == nil or not live.Alive then
		Perception.Clear(state)
	end
end

-- The target counts as visible (INKWAVE seeTimer > 0).
function Perception.IsVisible(state: State, now: number): boolean
	return state.TargetId ~= nil and now - state.SeenAt < P.SeeMemory
end

-- The reaction time has passed since acquisition.
function Perception.ReactionReady(state: State, now: number): boolean
	return state.TargetId ~= nil and now >= state.ReadyAt
end

--[[
	Where the bot believes its target is: the live snapshot while the last perception tick saw it,
	else the last seen position extrapolated (horizontally) for at most ExtrapolateMax seconds.
	Returns (feet, velocity, squid) or nil without a target.
]]
function Perception.Believed(state: State, lookup: Lookup, now: number): (Vector3?, Vector3, boolean)
	local targetId = state.TargetId
	if targetId == nil then
		return nil, Vector3.zero, false
	end
	if state.SeenOnLastThink then
		local live = lookup(targetId)
		if live ~= nil and live.Alive then
			return live.Feet, live.Velocity, live.Squid
		end
	end
	local age = math.clamp(now - state.SeenAt, 0, P.ExtrapolateMax)
	local v = state.LastSeenVelocity
	local feet = state.LastSeenFeet + Vector3.new(v.X * age, 0, v.Z * age)
	return feet, Vector3.new(v.X, 0, v.Z), state.LastSeenSquid
end

return table.freeze(Perception)
