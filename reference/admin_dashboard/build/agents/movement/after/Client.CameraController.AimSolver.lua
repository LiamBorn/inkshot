--!strict
--[[
	AimSolver — pure aim math (INKWAVE player.js computeAim + _assistTarget):
	* aimStart: the camera ray starts level with the player, so geometry between the camera and the
	  player never blocks the crosshair;
	* crosshair target + bullet magnetism: a hostile capsule under the crosshair (closer than the
	  world hit) pulls the aim point onto its body axis at the crosshair height;
	* aim assist (gamepad by default): best candidate in an angular cone about one body wide, friction
	  on look speed, tracking of the target's angular motion while engaging. Never snaps.
	(2026-10-11, user request: "Aim Assist to be actually working ... helps u aim while u aimed and u are close to a
	enemy ... slowly follow so it aims better but not too op ... only for console and Mobile Players")
	* deviceStrength: Gamepad / Touch only (0 on mouse and keyboard whatever the saved setting);
	* isAimed: the per-device "aimed" rule (CameraConfig.AimAssist.Aimed: zoom on, fire held, a pad's right stick);
	* magnetism: a slow, capped pull of the aim toward the target's aim point (exponential, MagnetMaxSpeed, a dead
	  zone round the body axis, a ramp on a new target, none while the player steers away). Never a snap or a lock;
	* the pick's AimYaw / AimPitch / Distance are measured from the aim origin (aimStart: the point of the view ray
	  level with the player), which stays put while a third-person camera orbits its pivot. The pull and the tracking
	  use them, so turning the camera no longer reads as target motion (it used to amplify the player's own turns).
	Targets come from a provider (AimTargets reads the replicated combatant records).
	(admin dashboard 2026-10-14, PLAN N5 / D5) The Auto Aim power (`admin` = the server-written AdminAutoAim attribute):
	deviceStrength gives mouse and keyboard the pad's strength (and every device its own) whatever the AimAssist
	setting; isAimed treats mouse and keyboard like a pad (zoom, fire, or the mouse moving). Without it nothing changes.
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
	-- (2026-10-11) direction / distance from the aim origin (aimStart) to the aim point: the yaw / pitch that put the
	-- crosshair on it in first and third person (nil when the target is not ahead of the origin)
	AimYaw: number?,
	AimPitch: number?,
	Distance: number?,
}

export type AssistMemory = {
	Has: boolean,
	TargetId: number?,
	Yaw: number,
	Pitch: number,
	AimBased: boolean, -- (2026-10-11) Yaw / Pitch are the pick's AimYaw / AimPitch
	OnTarget: number, -- (2026-10-11) seconds on this target (updateMemory's dt)
}

export type AssistEffect = {
	Closeness: number,
	Strength: number,
	PrevValid: boolean, -- same target as last frame: its angular motion is meaningful
	DeltaYaw: number,
	DeltaPitch: number,
	OnTarget: number, -- (2026-10-11) seconds on this target (the pull ramps in over MagnetRampTime)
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
	local bestAimPoint = cameraPosition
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
			bestAimPoint = aimPoint
		end
	end
	if best == nil then
		return nil
	end
	local yaw, pitch = CameraMath.yawPitchFromDirection(bestDirection)
	-- (2026-10-11) the same aim point seen from the aim origin (see the header)
	local origin = AimSolver.aimStart(cameraPosition, forward, playerFeet)
	local fromOrigin = bestAimPoint - origin
	local aimYaw: number?, aimPitch: number?, distance: number? = nil, nil, nil
	if fromOrigin:Dot(forward) > ASSIST.MinDistance then
		aimYaw, aimPitch = CameraMath.yawPitchFromDirection(fromOrigin.Unit)
		distance = fromOrigin.Magnitude
	end
	return {
		Target = best,
		Yaw = yaw,
		Pitch = pitch,
		Closeness = MathUtil.clamp(bestCloseness * ASSIST.ClosenessScale, 0, 1),
		AimYaw = aimYaw,
		AimPitch = aimPitch,
		Distance = distance,
	}
end

function AimSolver.newMemory(): AssistMemory
	return { Has = false, TargetId = nil, Yaw = 0, Pitch = 0, AimBased = false, OnTarget = 0 }
end

-- Remembers this frame's pick and returns its effect (nil when there is no target). (2026-10-11) `dt` (optional)
-- counts the seconds on the target; the angular motion is the pick's AimYaw / AimPitch when it has them.
function AimSolver.updateMemory(memory: AssistMemory, pick: AssistPick?, strength: number, dt: number?): AssistEffect?
	if pick == nil then
		memory.Has = false
		memory.TargetId = nil
		memory.OnTarget = 0
		return nil
	end
	local aimYaw, aimPitch = pick.AimYaw, pick.AimPitch
	local aimBased = aimYaw ~= nil and aimPitch ~= nil
	local yaw = if aimYaw ~= nil and aimBased then aimYaw else pick.Yaw
	local pitch = if aimPitch ~= nil and aimBased then aimPitch else pick.Pitch
	local sameTarget = memory.Has and memory.TargetId == pick.Target.Id
	local prevValid = sameTarget and memory.AimBased == aimBased
	local deltaYaw = if prevValid then MathUtil.angleDiff(memory.Yaw, yaw) else 0
	local deltaPitch = if prevValid then pitch - memory.Pitch else 0
	local onTarget = if sameTarget then memory.OnTarget + math.max(0, dt or 0) else 0
	memory.Has = true
	memory.TargetId = pick.Target.Id
	memory.Yaw = yaw
	memory.Pitch = pitch
	memory.AimBased = aimBased
	memory.OnTarget = onTarget
	return {
		Closeness = pick.Closeness,
		Strength = strength,
		PrevValid = prevValid,
		DeltaYaw = deltaYaw,
		DeltaPitch = deltaPitch,
		OnTarget = onTarget,
	}
end

-- (2026-10-11, user request) The assist's strength on `device` with the AimAssist setting `enabled`: Gamepad and
-- Touch only. Mouse and keyboard (or anything else) always get 0, even when the saved setting is on.
function AimSolver.deviceStrength(device: string, enabled: boolean, admin: boolean?): number
	if admin == true then
		-- (admin dashboard 2026-10-14, D5) Auto Aim: the pad's full assist on mouse and keyboard, whatever the setting
		if device == "Gamepad" or device == "KeyboardMouse" then
			return ASSIST.GamepadStrength
		elseif device == "Touch" then
			return ASSIST.TouchStrength
		end
		return 0
	end
	if enabled ~= true then
		return 0
	elseif device == "Gamepad" then
		return ASSIST.GamepadStrength
	elseif device == "Touch" then
		return ASSIST.TouchStrength
	end
	return 0
end

-- (2026-10-11, user request: "helps u aim while u aimed") Whether the player on `device` is aiming now
-- (CameraConfig.AimAssist.Aimed): zoomed in (aim down sights), holding fire, or (pad only) steering with the stick.
function AimSolver.isAimed(device: string, zoomed: boolean, firing: boolean, steering: boolean, admin: boolean?): boolean
	-- (admin dashboard 2026-10-14, D5) Auto Aim: mouse and keyboard use the pad's rule
	local rule = (ASSIST.Aimed :: any)[if admin == true and device == "KeyboardMouse" then "Gamepad" else device]
	if rule == nil then
		return false
	end
	return (zoomed and rule.Zoom == true) or (firing and rule.Fire == true) or (steering and rule.Steer == true)
end

--[[
	(2026-10-11, user request: "slowly follow so it aims better but not too op") The pull of the aim (`yaw`, `pitch`:
	the camera's aim this frame) toward the picked target's aim point, as (yaw, pitch) radians to add:
	* exponential at MagnetRate x strength x closeness (gentle as a target enters the cone, never a snap), the
	  vertical error at MagnetPitchScale, capped at MagnetMaxSpeed degrees/s x strength;
	* nothing inside MagnetDeadZone studs of the body axis (the crosshair is free to pick a spot on the body);
	* ramped in over MagnetRampTime on a new target;
	* x MagnetAgainst while `look` (this frame's look input, radians) steers away from the target: the player wins.
]]
function AimSolver.magnetism(effect: AssistEffect?, pick: AssistPick?, yaw: number, pitch: number, look: Vector2, dt: number): (number, number)
	if effect == nil or pick == nil or not (dt > 0) or effect.Strength <= 0 then
		return 0, 0
	end
	local targetYaw = pick.AimYaw or pick.Yaw
	local targetPitch = pick.AimPitch or pick.Pitch
	local offset = Vector2.new(MathUtil.angleDiff(yaw, targetYaw), (targetPitch - pitch) * ASSIST.MagnetPitchScale)
	local size = offset.Magnitude
	local distance = math.max(pick.Distance or ASSIST.MagnetReferenceDistance, 1)
	local dead = math.atan2(ASSIST.MagnetDeadZone, distance)
	if size <= dead then
		return 0, 0
	end
	local wanted = offset * ((size - dead) / size)
	local weight = effect.Strength * MathUtil.clamp(effect.Closeness, 0, 1)
	if ASSIST.MagnetRampTime > 0 then
		weight *= MathUtil.clamp(effect.OnTarget / ASSIST.MagnetRampTime, 0, 1)
	end
	if look.Magnitude > math.rad(ASSIST.SteerMinSpeed) * dt and look:Dot(offset) < 0 then
		weight *= ASSIST.MagnetAgainst
	end
	if weight <= 0 then
		return 0, 0
	end
	local step = wanted * (1 - math.exp(-ASSIST.MagnetRate * weight * dt))
	local cap = math.rad(ASSIST.MagnetMaxSpeed) * effect.Strength * dt
	if step.Magnitude > cap then
		step = step.Unit * cap
	end
	return step.X, step.Y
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
