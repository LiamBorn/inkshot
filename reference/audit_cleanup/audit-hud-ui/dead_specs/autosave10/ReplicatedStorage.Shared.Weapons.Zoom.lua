--!strict
--[[
	Zoom — aiming down the sights (2026-10-07, the user's request: "zoom in on a gun for a more accurate aim;
	zooming in makes the shooting more accurate"). Pure rules shared by the client prediction (WeaponClient,
	the Shooter / Blaster archetypes), the server (WeaponService and its Shooter / Blaster behaviours) and the
	specs, so both sides give every shot the same cone.

	A weapon zooms when its WeaponConfig entry has a `Zoom` block (WeaponData.ZoomParams):
		FovKick       camera FOV kick while zoomed (INKWAVE kick units: vertical degrees x0.8; < 0 narrows)
		Boom          studs added to the camera boom (< 0: the camera moves in, over the shoulder)
		SpreadScale   the spread cone x this once fully zoomed (the aim error of Shooters and Blasters)
		PelletScale   optional: the pellet cone x this once fully zoomed (Pellets weapons; default 1)
		InTime        seconds from the zoom press to full accuracy (the cone shrinks linearly)
		MoveSpeed     kid top speed while zoomed (studs/s; the lower of it and the firing speed wins)

	Timing: a zoom starts at its BeginZoom action's ClientTime (the server bounds it by the measured latency,
	like every timing anchor) and ends at EndZoom. A shot's zoom is the ramp at the shot's own ClientTime:
	factor = clamp((shotTime - since) / InTime, 0, 1), so a quick tap of the zoom never gives a precise shot.

		Zoom.Params(definition): ZoomParams?
		Zoom.Factor(params?, since?, time): number          0..1 (0 without a zoom)
		Zoom.SpreadScale(params?, factor): number           spread cone multiplier
		Zoom.PelletScale(params?, factor): number           pellet cone multiplier
		Zoom.MoveSpeed(params?, base?): number?             kid top speed while zoomed (base nil = run speed)
		Zoom.CameraEffects(params?, fovScale?): (number?, number?)   FOV kick (x fovScale), boom delta (nil, nil without a zoom)
		Zoom.Combine(a?, b?): number?                       the stronger (lower) of two camera values
		Zoom.ScaleKick(kick, scale?): number                (2026-10-15) a FOV kick x the player's Aiming FOV Scale

	(2026-10-15, InkShot Settings AimFovScale; reference/settings_inkshot/build/zoom) The camera's share of the zoom kick
	is the player's: fovScale 0..1 (nil = 1, the gun's own kick; 0 = no narrowing). Camera only: Factor, SpreadScale,
	PelletScale and MoveSpeed (the shots' accuracy on both sides) never read it, and the boom is unchanged.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

export type Params = WeaponData.ZoomParams

local Zoom = {}

function Zoom.Params(definition: WeaponData.WeaponDefinition?): Params?
	if definition == nil then
		return nil
	end
	return definition.Zoom
end

-- How far the zoom has come at `time` (0 when not zoomed or before it started, 1 once InTime passed).
function Zoom.Factor(params: Params?, since: number?, time: number): number
	if params == nil or since == nil then
		return 0
	end
	local elapsed = time - since
	if elapsed <= 0 then
		return 0
	end
	if params.InTime <= 0 then
		return 1
	end
	return math.clamp(elapsed / params.InTime, 0, 1)
end

function Zoom.SpreadScale(params: Params?, factor: number): number
	if params == nil then
		return 1
	end
	return 1 + (params.SpreadScale - 1) * math.clamp(factor, 0, 1)
end

function Zoom.PelletScale(params: Params?, factor: number): number
	if params == nil or params.PelletScale == nil then
		return 1
	end
	return 1 + (params.PelletScale - 1) * math.clamp(factor, 0, 1)
end

-- The kid top speed while zoomed: the zoom's MoveSpeed, or `base` (the firing speed) when it is lower.
function Zoom.MoveSpeed(params: Params?, base: number?): number?
	if params == nil then
		return base
	end
	if base == nil then
		return params.MoveSpeed
	end
	return math.min(base, params.MoveSpeed)
end

-- (2026-10-15, InkShot Settings) A FOV kick x the player's share of each gun's zoom (`scale` 0..1, nil = 1).
function Zoom.ScaleKick(kick: number, scale: number?): number
	if scale == nil or scale ~= scale or scale >= 1 then
		return kick
	end
	if scale <= 0 then
		return 0
	end
	return kick * scale
end

function Zoom.CameraEffects(params: Params?, fovScale: number?): (number?, number?)
	if params == nil then
		return nil, nil
	end
	return Zoom.ScaleKick(params.FovKick, fovScale), params.Boom
end

-- Two optional camera values (FOV kicks or boom deltas, negative = in): the stronger one. A charging
-- sniper that is also zoomed keeps the deeper of the two zooms instead of adding them up.
function Zoom.Combine(a: number?, b: number?): number?
	if a == nil then
		return b
	elseif b == nil then
		return a
	end
	return math.min(a, b)
end

return table.freeze(Zoom)
