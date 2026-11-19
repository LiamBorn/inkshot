--!strict
--[[
	AimSolver — pure aim math (INKWAVE player.js computeAim + _assistTarget):
	* aimStart: the camera ray starts level with the player, so geometry between the camera and the
	  player never blocks the crosshair;
	* crosshair target + bullet magnetism: a hostile capsule under the crosshair (closer than the
	  world hit) pulls the aim point onto its body axis at the crosshair height;
	* aim assist (gamepad by default): best candidate in an angular cone about one body wide, friction
	  on look speed, tracking of the target's angular motion while engaging. Never snaps.
	Targets come from a provider (AimTargets reads the replicated combatant records).
	Owner: Chat 02 (private helper of CameraController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CameraMath = require(script.Parent.CameraMath)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)

export type AimTarget = {
	Id: number, -- CombatantId
	Feet: Vector3,
	Height: number, -- hurtbox height (kid 5.8, squid 2.2)
	Radius: number, -- hurtbox radius
	Squid: boolean,
	Hidden: boolean, -- submerged: ignored by the crosshair and aim assist (GAMEPLAY.md Q4)
	Protected: boolean, -- spawn protected / invulnerable: ignored by aim assist
}

export type AssistPick = {
	Target: AimTarget,
	Yaw: number, -- direction from the camera to the target's aim point
	Pitch: number,
	Closeness: number, -- 0..1
}

export type AssistMemory = {
	Has: boolean,
	TargetId: number?,
	Yaw: number,
	Pitch: number,
}

export type AssistEffect = {
	Closeness: number,
	Strength: number,
	PrevValid: boolean, -- same target as last frame: its angular motion is meaningful
	DeltaYaw: number,
	DeltaPitch: number,
}

export type LineOfSight = (from: Vector3, to: Vector3) -> boolean

local AIM = CameraConfig.Aim
local ASSIST = CameraConfig.AimAssist
local EPSILON = 1e-9

local AimSolver = {}

-- Where the aim ray starts: the camera position moved along the view to be level with feet + StartHeight.
function AimSolver.aimStart(cameraPosition: Vector3, forward: Vector3, subjectFeet: Vector3?): Vector3
	if subjectFeet == nil then
		return cameraPosition
	end
	local chest = subjectFeet + Vector3.yAxis * AIM.StartHeight
	local along = math.max(0, (chest - cameraPosition):Dot(forward))
	return cameraPosition + forward * along
end

--[[
	Closest distance between segment a-b and the vertical capsule axis of a body standing at `feet`
	(axis from feet + radius to feet + max(radius, height - radius)). Returns the distance and the
	parameter 0..1 of the closest point along a-b.
]]
function AimSolver.segmentCapsuleDistance(a: Vector3, b: Vector3, feet: Vector3, radius: number, height: number): (number, number)
	local p2 = feet + Vector3.yAxis * radius
	local q2 = feet + Vector3.yAxis * math.max(radius, height - radius)
	local d1 = b - a
	local d2 = q2 - p2
	local r = a - p2
	local aa = d1:Dot(d1)
	local ee = d2:Dot(d2)
	local ff = d2:Dot(r)
	local s, t = 0, 0
	if aa <= EPSILON and ee <= EPSILON then
		s, t = 0, 0
	elseif aa <= EPSILON then
		s = 0
		t = MathUtil.clamp(ff / ee, 0, 1)
	else
		local cc = d1:Dot(r)
		if ee <= EPSILON then
			t = 0
			s = MathUtil.clamp(-cc / aa, 0, 1)
		else
			local bb = d1:Dot(d2)
			local denominator = aa * ee - bb * bb
			s = if denominator > EPSILON then MathUtil.clamp((bb * ff - cc * ee) / denominator, 0, 1) else 0
			t = (bb * s + ff) / ee
			if t < 0 then
				t = 0
				s = MathUtil.clamp(-cc / aa, 0, 1)
			elseif t > 1 then
				t = 1
				s = MathUtil.clamp((bb - cc) / aa, 0, 1)
			end
		end
	end
	local closest1 = a + d1 * s
	local closest2 = p2 + d2 * t
	return (closest1 - closest2).Magnitude, s
end

--[[
	The visible (non-hidden) target under the crosshair ray, closer than the world hit at
	`worldDistance`: its capsule passes within radius + OnTargetMargin of the ray (tested up to
	OnTargetReach). Returns the target (or nil) and the distance along the ray to it (or worldDistance).
]]
function AimSolver.findCrosshairTarget(
	start: Vector3,
	forward: Vector3,
	worldDistance: number,
	targets: { AimTarget }
): (AimTarget?, number)
	local best = worldDistance
	local found: AimTarget? = nil
	local reach = math.min(worldDistance, AIM.OnTargetReach)
	local stop = start + forward * reach
	for _, target in targets do
		if not target.Hidden then
			local distance, s = AimSolver.segmentCapsuleDistance(start, stop, target.Feet, target.Radius, target.Height)
			if distance < target.Radius + AIM.OnTargetMargin then
				local along = s * reach
				if along < best then
					best = along
					found = target
				end
			end
		end
	end
	return found, best
end

-- Bullet magnetism: the aim point moves onto the target's body axis at the height the crosshair crosses it.
function AimSolver.magnetize(start: Vector3, forward: Vector3, distance: number, target: AimTarget): Vector3
	local crossY = start.Y + forward.Y * distance
	local low = target.Feet.Y + AIM.MagnetFeetMargin
	local high = math.max(low, target.Feet.Y + target.Height - AIM.MagnetHeadMargin)
	return Vector3.new(target.Feet.X, MathUtil.clamp(crossY, low, high), target.Feet.Z)
end

-- Aim-assist range for a weapon whose effective range is `weaponRange` studs.
function AimSolver.assistRange(weaponRange: number): number
	return math.min(ASSIST.MaxRange, weaponRange * ASSIST.RangeScale + ASSIST.RangeExtra)
end

--[[
	Best aim-assist candidate for a camera at `cameraPosition` looking along `forward`, for a player
	standing at `playerFeet`. Skips hidden and protected targets, targets out of range, outside the
	angular cone, or without line of sight (checked last, it is the expensive test).
]]
function AimSolver.pickAssistTarget(
	cameraPosition: Vector3,
	forward: Vector3,
	playerFeet: Vector3,
	targets: { AimTarget },
	weaponRange: number,
	lineOfSight: LineOfSight?
): AssistPick?
	local maxRange = AimSolver.assistRange(weaponRange)
	local coneMin, coneMax = math.rad(ASSIST.ConeMin), math.rad(ASSIST.ConeMax)
	local best: AimTarget? = nil
	local bestScore = math.huge
	local bestDirection = forward
	local bestCloseness = 0
	for _, target in targets do
		if target.Hidden or target.Protected then
			continue
		end
		local aimHeight = if target.Squid then ASSIST.SquidAimHeight else ASSIST.KidAimHeight
		local aimPoint = target.Feet + Vector3.yAxis * aimHeight
		local offset = aimPoint - cameraPosition
		local distance = offset.Magnitude
		if distance > maxRange + ASSIST.CameraRangeExtra or distance < ASSIST.MinDistance then
			continue
		end
		if (playerFeet - target.Feet).Magnitude > maxRange then
			continue
		end
		local direction = offset / distance
		local angle = math.acos(MathUtil.clamp(direction:Dot(forward), -1, 1))
		local cone = MathUtil.clamp(math.atan2(ASSIST.ConeWidth, distance), coneMin, coneMax)
		if angle > cone then
			continue
		end
		if lineOfSight ~= nil and not lineOfSight(cameraPosition, aimPoint) then
			continue
		end
		local score = angle / cone + distance * ASSIST.ScorePerStud
		if score < bestScore then
			bestScore = score
			best = target
			bestDirection = direction
			bestCloseness = 1 - angle / cone
		end
	end
	if best == nil then
		return nil
	end
	local yaw, pitch = CameraMath.yawPitchFromDirection(bestDirection)
	return {
		Target = best,
		Yaw = yaw,
		Pitch = pitch,
		Closeness = MathUtil.clamp(bestCloseness * ASSIST.ClosenessScale, 0, 1),
	}
end

function AimSolver.newMemory(): AssistMemory
	return { Has = false, TargetId = nil, Yaw = 0, Pitch = 0 }
end

-- Remembers this frame's pick and returns its effect (nil when there is no target).
function AimSolver.updateMemory(memory: AssistMemory, pick: AssistPick?, strength: number): AssistEffect?
	if pick == nil then
		memory.Has = false
		memory.TargetId = nil
		return nil
	end
	local prevValid = memory.Has and memory.TargetId == pick.Target.Id
	local deltaYaw = if prevValid then MathUtil.angleDiff(memory.Yaw, pick.Yaw) else 0
	local deltaPitch = if prevValid then pick.Pitch - memory.Pitch else 0
	memory.Has = true
	memory.TargetId = pick.Target.Id
	memory.Yaw = pick.Yaw
	memory.Pitch = pick.Pitch
	return {
		Closeness = pick.Closeness,
		Strength = strength,
		PrevValid = prevValid,
		DeltaYaw = deltaYaw,
		DeltaPitch = deltaPitch,
	}
end

-- Look-speed multiplier near a target: lerp(1, FrictionMin, closeness * strength).
function AimSolver.friction(effect: AssistEffect?): number
	if effect == nil then
		return 1
	end
	return MathUtil.lerp(1, ASSIST.FrictionMin, effect.Closeness * effect.Strength)
end

-- Tracking: a share of the target's angular motion while the player engages (look, move or fire).
function AimSolver.tracking(effect: AssistEffect?, engaged: boolean): (number, number)
	if effect == nil or not effect.PrevValid or not engaged then
		return 0, 0
	end
	local share = ASSIST.TrackingShare * effect.Strength * effect.Closeness
	return effect.DeltaYaw * share, effect.DeltaPitch * share * ASSIST.TrackingPitchScale
end

return AimSolver
