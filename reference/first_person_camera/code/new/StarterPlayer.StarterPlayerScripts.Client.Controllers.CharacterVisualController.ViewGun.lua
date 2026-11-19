--!strict
--[[
	ViewGun — the held gun in first person (2026-10-10, user request: "add the gun to first person view"), pure: where
	the local puppet's held gun model sits in front of the first-person camera this frame. The model convention is
	ReplicatedStorage.WeaponModels': PrimaryPart "Grip" at the palm, -Z = barrel forward, +Y = top, Grip.Muzzle at
	the barrel tip. CharacterVisualController places the puppet's own gun parts at the returned Grip right after the
	camera is written (CameraController.Rendered), so the model the puppet holds (its skin, slot swaps, the grenade)
	is the one on screen, and its Muzzle - where muzzle FX and shot trails start - is the visible barrel tip.

	* position: camera position + camera rotation * Offset (bottom right), eased to ZoomOffset (centred under the
	  crosshair) while aiming down sights;
	* rotation: follows the view at SwayRate and is never more than SwayMax degrees behind (weight when turning);
	* walking bobs it (BobAmount, BobFrequency cycles per stud, full at BobSpeed; less while aiming down sights);
	* reloading drops and tilts it (ReloadDrop studs, ReloadTilt / ReloadRoll degrees), eased;
	* (2026-10-10, the user's reference video) at the hip it is turned toward the crosshair and canted in (HipAngles),
	  straightened while aiming down sights;
	* `Clearance` (the free distance in front of the eye) pulls it back so the barrel stays WallGap short of a wall,
	  at most PullMax studs;
	* (2026-10-10, gun inspect: first person) `Inspect`, the gun inspect's offset in the Grip frame (InspectMotion
	  Pose.View, from the local puppet's animator), is applied last: the gun comes up, flips and turns in front of
	  the eye like the reference video, with the sway and the bob still on top.
	Numbers: CameraConfig.FirstPerson.Gun.
	Owner: settings live build (2026-10-10; reference/settings_live/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)

local GUN = CameraConfig.FirstPerson.Gun
local TAU = 2 * math.pi

export type State = {
	Rotation: CFrame?, -- the gun's lagged rotation (nil = start on the view)
	Phase: number, -- bob phase (radians)
	Bob: number, -- 0..1 bob strength
	Zoom: number, -- 0..1 toward ZoomOffset
	Reload: number, -- 0..1 reload pose
	Pull: number, -- studs pulled back from a wall
}

export type Input = {
	Camera: CFrame, -- the rendered first-person camera
	Speed: number, -- the body's horizontal speed (studs/s)
	Grounded: boolean,
	Zoomed: boolean, -- aiming down sights
	Reloading: boolean,
	Length: number, -- grip -> muzzle along the barrel (studs)
	Clearance: number?, -- free distance in front of the eye along the view (nil = open)
	Inspect: CFrame?, -- (2026-10-10, gun inspect) the inspect's offset in the Grip frame (nil = none)
}

local ViewGun = {}

function ViewGun.new(): State
	return { Rotation = nil, Phase = 0, Bob = 0, Zoom = 0, Reload = 0, Pull = 0 }
end

-- The next step starts on the view (leaving first person, a new gun).
function ViewGun.reset(state: State)
	state.Rotation = nil
	state.Bob = 0
	state.Zoom = 0
	state.Reload = 0
	state.Pull = 0
end

-- How far in front of the eye the barrel reaches (grip forward offset + barrel + the wall gap): the probe length.
function ViewGun.reach(length: number): number
	return math.max(-GUN.Offset.Z, -GUN.ZoomOffset.Z) + length + GUN.WallGap
end

-- The gun's Grip CFrame this frame.
function ViewGun.step(state: State, dt: number, input: Input): CFrame
	local camera = input.Camera
	local rotation = camera.Rotation
	local step = if dt > 0 then dt else 0

	-- Sway: the rotation trails the view a little, never more than SwayMax.
	local lagged = state.Rotation
	if lagged == nil or step <= 0 then
		lagged = rotation
	else
		lagged = (lagged :: CFrame):Lerp(rotation, 1 - math.exp(-GUN.SwayRate * step))
		local axis, angle = rotation:ToObjectSpace(lagged):ToAxisAngle()
		local limit = math.rad(GUN.SwayMax)
		if angle > limit then
			lagged = rotation * CFrame.fromAxisAngle(axis, limit)
		end
	end
	state.Rotation = lagged

	state.Zoom = MathUtil.damp(state.Zoom, if input.Zoomed then 1 else 0, GUN.ZoomRate, step)
	state.Reload = MathUtil.damp(state.Reload, if input.Reloading then 1 else 0, GUN.ReloadRate, step)
	local moving = if input.Grounded then math.clamp(input.Speed / GUN.BobSpeed, 0, 1) else 0
	state.Bob = MathUtil.damp(state.Bob, moving, GUN.BobRate, step)
	state.Phase = (state.Phase + input.Speed * step * GUN.BobFrequency * TAU) % TAU

	local zoom = state.Zoom * state.Zoom * (3 - 2 * state.Zoom) -- smoothstep
	local offset = GUN.Offset:Lerp(GUN.ZoomOffset, zoom)
	-- Pull back from a wall in front of the eye so the barrel stays out of it.
	local need = -offset.Z + input.Length + GUN.WallGap
	local clearance = input.Clearance
	local wantPull = if clearance ~= nil then math.clamp(need - clearance, 0, GUN.PullMax) else 0
	state.Pull = MathUtil.damp(state.Pull, wantPull, GUN.PullRate, step)
	local bobScale = state.Bob * (1 - 0.7 * zoom)
	local bob = Vector3.new(
		math.sin(state.Phase) * GUN.BobAmount.X,
		-math.abs(math.cos(state.Phase)) * GUN.BobAmount.Y,
		0
	) * bobScale
	offset += bob + Vector3.new(0, -GUN.ReloadDrop * state.Reload, state.Pull)
	local tilt = CFrame.Angles(math.rad(GUN.ReloadTilt * state.Reload), 0, math.rad(GUN.ReloadRoll * state.Reload))
	-- (2026-10-10, reference video) hip fire: turned toward the crosshair and canted in; straight while aiming
	local hipK = 1 - zoom
	local hip = CFrame.Angles(math.rad(GUN.HipAngles.X * hipK), math.rad(GUN.HipAngles.Y * hipK), math.rad(GUN.HipAngles.Z * hipK))
	local grip = CFrame.new(camera.Position + rotation * offset) * lagged * hip * tilt
	local inspect = input.Inspect
	if inspect ~= nil then
		grip *= inspect -- (2026-10-10, gun inspect: first person)
	end
	return grip
end

return table.freeze(ViewGun)
