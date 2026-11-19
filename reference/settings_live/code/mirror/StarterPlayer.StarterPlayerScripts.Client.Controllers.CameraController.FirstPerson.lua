--!strict
--[[
	FirstPerson — the CameraView setting's first-person view (2026-10-10, user request: "change it from 3rd person
	to 1st person" in SETTINGS > Camera), pure: the one world query goes through the injected Cast
	(CollisionProbe.Cast), like FollowRig, so specs drive it against FakeWorld.

	Per Follow-mode step (CameraController):
	* wanted: CameraView "First" in the kid form. Squid form, swimming, super-jump flights and the boom
	  modifiers listed in CameraConfig.FirstPerson.ThirdPersonBoomKeys (the gun inspect) keep the third person;
	* blend: 0 (third person) .. 1 (first person), damped at BlendRate and snapped at the ends. The rendered pose
	  is the third-person pose lerped to the eye by easeInOutCubic(blend), so the switch (and every squid dive)
	  eases instead of cutting;
	* eye: feet + EyeHeight, EyeForward in front of the head centre, on critically damped springs (Omega) with
	  full velocity feed-forward (no lag at a steady speed, steps and landings smoothed), snapped on teleports
	  (SnapDistance), and kept Clearance studs short of anything between the body and the eye (low ceilings);
	* orientation: exactly the aim (yaw, pitch) plus the visual recoil kick, as in the third person.
	The local puppet is hidden while blend >= HideAt (CharacterVisualController reads
	CameraController:GetFirstPersonBlend()).
	Owner: settings live build (2026-10-10; reference/settings_live/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CameraMath = require(script.Parent.CameraMath)
local CollisionProbe = require(script.Parent.CollisionProbe)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)

type Cast = CollisionProbe.Cast

local FIRST = CameraConfig.FirstPerson

export type State = {
	Blend: number, -- 0 = third person, 1 = first person
	Ready: boolean, -- false: the next StepEye snaps to the body
	X: number,
	VX: number,
	Y: number,
	VY: number,
	Z: number,
	VZ: number,
	Eye: Vector3, -- last eye position (after the clearance test)
}

local FirstPerson = {}

FirstPerson.View = table.freeze({ Third = "Third", First = "First" })

function FirstPerson.new(): State
	return {
		Blend = 0,
		Ready = false,
		X = 0,
		VX = 0,
		Y = 0,
		VY = 0,
		Z = 0,
		VZ = 0,
		Eye = Vector3.zero,
	}
end

-- True when the view should be first person now. `boomModifiers` = CameraController's keyed boom deltas.
function FirstPerson.wanted(view: any, profile: string, flight: boolean, boomModifiers: { [string]: number }): boolean
	if view ~= FirstPerson.View.First or profile ~= "Kid" or flight then
		return false
	end
	for _, key in FIRST.ThirdPersonBoomKeys do
		if boomModifiers[key] ~= nil then
			return false
		end
	end
	return true
end

-- Damps the blend toward 1 (wanted) or 0; returns it.
function FirstPerson.stepBlend(state: State, dt: number, wanted: boolean): number
	local target = if wanted then 1 else 0
	local blend = MathUtil.damp(state.Blend, target, FIRST.BlendRate, dt)
	if math.abs(blend - target) < FIRST.SnapBlend then
		blend = target
	end
	state.Blend = blend
	return blend
end

-- The next StepEye starts on the body (new subject, respawn, leaving first person).
function FirstPerson.reset(state: State)
	state.Ready = false
end

--[[
	The eye this frame. `anchor` = a point inside the body's collider (root centre, free space), `feet` = feet
	position, `velocity` = the body's velocity, `yaw` = the aim yaw (CameraMath convention).
]]
function FirstPerson.stepEye(state: State, dt: number, anchor: Vector3, feet: Vector3, velocity: Vector3, yaw: number, cast: Cast): Vector3
	local base = feet + Vector3.yAxis * FIRST.EyeHeight + CameraMath.forward(yaw, 0) * FIRST.EyeForward
	local current = Vector3.new(state.X, state.Y, state.Z)
	if not state.Ready or (base - current).Magnitude > FIRST.SnapDistance or not (dt > 0) then
		state.X, state.Y, state.Z = base.X, base.Y, base.Z
		state.VX, state.VY, state.VZ = 0, 0, 0
		state.Ready = true
	else
		-- Lead = the critically damped lag (2 / omega) less half a step: the target is the body at the END of the
		-- step and Spring.step holds it for the whole step, which alone would put the eye half a step ahead.
		local omega, vertical = FIRST.Omega, FIRST.VerticalOmega
		local lead = FIRST.FeedForward * 2 / omega - dt / 2
		local leadY = FIRST.FeedForward * 2 / vertical - dt / 2
		state.X, state.VX = Spring.step(state.X, state.VX, base.X + velocity.X * lead, omega, dt)
		state.Y, state.VY = Spring.step(state.Y, state.VY, base.Y + velocity.Y * leadY, vertical, dt)
		state.Z, state.VZ = Spring.step(state.Z, state.VZ, base.Z + velocity.Z * lead, omega, dt)
	end
	local eye = Vector3.new(state.X, state.Y, state.Z)
	-- Nothing between the body and the eye: under a low ceiling (or a wall the springs leaned into) the eye
	-- stays Clearance short of it.
	local offset = eye - anchor
	local length = offset.Magnitude
	if length > 1e-3 then
		local hit = cast(anchor, offset)
		if hit ~= nil then
			eye = anchor + offset * (math.max(0, hit - FIRST.Clearance) / length)
		end
	end
	state.Eye = eye
	return eye
end

-- The rendered pose: the third-person pose eased toward the first-person one by `blend`.
function FirstPerson.compose(third: CFrame, eye: Vector3, yaw: number, pitch: number, recoilKick: number, blend: number): CFrame
	if blend <= 0 then
		return third
	end
	local first = CFrame.new(eye) * CFrame.fromOrientation(pitch + recoilKick, yaw, 0)
	if blend >= 1 then
		return first
	end
	return third:Lerp(first, CameraMath.easeInOutCubic(blend))
end

-- True when the local puppet should be hidden at this blend.
function FirstPerson.hidesBody(blend: number): boolean
	return blend >= FIRST.HideAt
end

return table.freeze(FirstPerson)
