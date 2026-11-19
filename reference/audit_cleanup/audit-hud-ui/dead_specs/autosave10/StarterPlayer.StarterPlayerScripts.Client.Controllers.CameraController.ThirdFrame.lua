--!strict
--[[
	ThirdFrame — the 3RD PERSON match view's framing (2026-11-11, user: "Raise the camera a little more" and "When the
	player wants to fire make it so that they can see the weapon of the gun"; reference/camera_view_setting/build/
	CHANGES.md). Pure: CameraController steps it on every Follow frame and feeds FollowRig three numbers:
	  Shoulder  studs the lens sits right of the player (over the right shoulder, so the player stands left of the
	            crosshair and the gun in their right hand shows),
	  Lower     studs the look point sits lower (kid form only): the player stands higher on screen, above the HUD's
	            ability cards,
	  Boom      studs added to the boom.
	* active: the player picked 3RD PERSON for matches (FirstPerson.allowedView answered "Third" while forced, with
	  CameraConfig.FirstPerson.MatchViewChoice) and CameraConfig.MatchThird.Enabled. Anything else (first person,
	  emotes in first person, the lobby, Enabled = false) eases back to 0, the plain follow camera of 2026-11-10.
	* fire: 0 .. 1. While the player fires or aims (Fire or Zoom held, or zoomed in) and for FireHold seconds after,
	  it rises at InRate; then it falls at OutRate. At 1 the camera is FireBoom studs closer and FireShoulder studs
	  over the shoulder, so the gun is in full view.
	(2026-11-11, third-person polish; reference/tps_polish) With MatchThird.FireSpring = { In, Out } (rad/s) the fire view
	moves on a critically damped spring instead of the two plain eases: it starts from rest (measured: the dolly's top
	acceleration 363 -> under 150 studs/s^2 for the same 7 studs) and never overshoots. Without it: InRate / OutRate.
	`cfg` (optional) replaces CameraConfig.MatchThird, so specs can drive Enabled = false and other numbers.
	Owner: camera view setting build (2026-11-11).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring) -- (2026-11-11, third-person polish) the fire view's ease

export type Frame = {
	Shoulder: number,
	Lower: number,
	Boom: number,
}

export type State = {
	On: number, -- 0 .. 1: the 3P match framing eased in
	Fire: number, -- 0 .. 1: the fire view eased in
	FireV: number?, -- (2026-11-11) its speed (1/s) on the FireSpring
	FireUntil: number, -- the fire view holds until this clock
	Frame: Frame, -- the last step's result (reused)
}

local ThirdFrame = {}

local SNAP = 0.002

-- The MatchThird numbers (nil when the section is missing, e.g. after an older CameraConfig was restored).
function ThirdFrame.config(): any
	return (CameraConfig :: any).MatchThird
end

function ThirdFrame.new(): State
	return { On = 0, Fire = 0, FireUntil = -math.huge, Frame = { Shoulder = 0, Lower = 0, Boom = 0 } }
end

local function ease(value: number, target: number, rate: number, dt: number): number
	local nextValue = MathUtil.damp(value, target, rate, dt)
	if math.abs(nextValue - target) < SNAP then
		return target
	end
	return nextValue
end

--[[
	One frame. `active` = the 3P match view is on; `firing` = Fire or Zoom held (or zoomed in) now; `now` = a clock in
	seconds (os.clock()); `profile` = the camera form profile ("Kid" | "Squid" | "Submerged").
]]
function ThirdFrame.step(state: State, dt: number, active: boolean, firing: boolean, now: number, profile: string, cfg: any?): Frame
	local c = if cfg ~= nil then cfg else ThirdFrame.config()
	local frame = state.Frame
	if c == nil then
		state.On, state.Fire, state.FireUntil = 0, 0, -math.huge
		state.FireV = 0
		frame.Shoulder, frame.Lower, frame.Boom = 0, 0, 0
		return frame
	end
	local step = if dt > 0 then dt else 0
	local on = active and c.Enabled == true
	if on and firing then
		state.FireUntil = now + c.FireHold
	end
	local wantFire = on and now <= state.FireUntil
	state.On = ease(state.On, if on then 1 else 0, c.InRate, step)
	-- (2026-11-11, third-person polish) the fire view on a spring (FireSpring), else the plain eases
	local spring = c.FireSpring
	if type(spring) == "table" and step > 0 then
		local target = if wantFire then 1 else 0
		local value, speed = Spring.step(state.Fire, state.FireV or 0, target, if wantFire then spring.In else spring.Out, step)
		if math.abs(value - target) < SNAP and math.abs(speed) < SNAP * 10 then
			value, speed = target, 0
		end
		state.Fire, state.FireV = math.clamp(value, 0, 1), speed
	else
		state.Fire = ease(state.Fire, if wantFire then 1 else 0, if wantFire then c.InRate else c.OutRate, step)
		state.FireV = 0
	end
	local onShare, fire = state.On, state.Fire
	frame.Shoulder = onShare * (c.Shoulder + (c.FireShoulder - c.Shoulder) * fire)
	frame.Lower = if profile == "Kid" then onShare * c.Lower else 0
	frame.Boom = onShare * (c.Boom + c.FireBoom * fire)
	return frame
end

return table.freeze(ThirdFrame)
