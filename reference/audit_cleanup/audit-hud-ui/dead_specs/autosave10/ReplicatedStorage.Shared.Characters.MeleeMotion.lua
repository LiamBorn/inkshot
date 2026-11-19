--!strict
--[[
	MeleeMotion — Quick Melee's gun-butt swing, pure (GameplayNew melee, 2026-10-14; timing from Shared/Config/MeleeConfig:
	WindUp, then Motion.Strike / Hold / Recover). PuppetAnimator plays it on "Melee" { Elapsed } and adds it to the
	gun-turn channels CharacterVisualController already applies (Kid.InspectGun in the hand for the third-person rig,
	Kid.InspectView for the first-person ViewGun), so both views swing the gun the puppet holds.

	The swing: the gun is drawn back and up with the barrel raised (the wind-up), snaps forward and down so the stock
	and the side lead into the target (the strike, on the hit), holds a beat and settles back into the hold.
	Each key holds
	  * Weight     0..1: how much the arm is held up in the aim pose (PuppetAnimator: AimBlend at least this much),
	  * Pitch/Yaw  radians ADDED to the aim (the chest and arm twist: + yaw = to the left, + pitch = up),
	  * Gun        the held gun's turn about the grip (degrees about the gun's own axes, like InspectMotion: the guns sit
	               InspectMotion.GunYaw inside their models) and a lift in studs (the grip's axes: -Z = forward),
	  * View       the first-person gun's offset in its Grip frame: Move (studs, X right, Y up, -Z forward, where the
	               gun's middle goes), then Yaw (+ = barrel left), Pitch (+ = barrel up), Roll (+ = top to the left).
	Segments ease: the wind-up and the recovery smoothly, the strike fast out of the wind-up (ease-out cubic).

		MeleeMotion.sample(elapsed) -> Pose     elapsed in seconds; the hold (rest) before 0 and from Duration on
		MeleeMotion.rest() -> Pose
		MeleeMotion.Duration, MeleeMotion.StrikeAt (= WindUp), MeleeMotion.Keys (specs)
	Owner: GameplayNew melee session.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeleeConfig = require(ReplicatedStorage.Shared.Config.MeleeConfig)
local InspectMotion = require(script.Parent.InspectMotion)

export type Pose = {
	Weight: number,
	Pitch: number,
	Yaw: number,
	Gun: CFrame,
	View: CFrame,
}

export type Ease = "Smooth" | "Out" | "Hold"

export type Key = {
	T: number,
	Ease: Ease, -- how the segment that ENDS at this key moves
	Weight: number,
	Pitch: number,
	Yaw: number,
	GunPitch: number,
	GunYaw: number,
	GunRoll: number,
	Lift: Vector3,
	Move: Vector3,
	ViewYaw: number,
	ViewPitch: number,
	ViewRoll: number,
}

local MOTION = MeleeConfig.Motion
local WIND_UP = MeleeConfig.WindUp
local STRIKE_END = WIND_UP + MOTION.Strike
local HOLD_END = STRIKE_END + MOTION.Hold
local DURATION = HOLD_END + MOTION.Recover

local GUN_YAW = CFrame.Angles(0, InspectMotion.GunYaw, 0)
local GUN_YAW_INVERSE = GUN_YAW:Inverse()

local MeleeMotion = {}

MeleeMotion.Duration = DURATION
MeleeMotion.StrikeAt = WIND_UP

local function key(
	t: number,
	ease: Ease,
	weight: number,
	pitch: number,
	yaw: number,
	gun: { number },
	lift: Vector3,
	move: Vector3,
	view: { number }
): Key
	return table.freeze({
		T = t,
		Ease = ease,
		Weight = weight,
		Pitch = pitch,
		Yaw = yaw,
		GunPitch = gun[1],
		GunYaw = gun[2],
		GunRoll = gun[3],
		Lift = lift,
		Move = move,
		ViewYaw = view[1],
		ViewPitch = view[2],
		ViewRoll = view[3],
	})
end

-- stylua: ignore
local KEYS: { Key } = {
	-- the hold
	key(0, "Smooth", 0, 0, 0, { 0, 0, 0 }, Vector3.zero, Vector3.zero, { 0, 0, 0 }),
	-- the wind-up: drawn back and up to the right, barrel raised, the chest turned away a little
	key(WIND_UP, "Smooth", 1, 0.12, -0.3, { 32, -18, -22 }, Vector3.new(0.15, 0.25, 0.4),
		Vector3.new(0.3, -0.05, 0.45), { -18, 16, 24 }),
	-- the strike: forward and down across the body, the stock and the side leading into the target
	key(STRIKE_END, "Out", 1, -0.08, 0.28, { -38, 26, 34 }, Vector3.new(-0.2, 0.15, -0.9),
		Vector3.new(-0.5, 0.12, -1.05), { 38, -24, -48 }),
	-- a beat on the hit
	key(HOLD_END, "Hold", 1, -0.08, 0.28, { -38, 26, 34 }, Vector3.new(-0.2, 0.15, -0.9),
		Vector3.new(-0.5, 0.12, -1.05), { 38, -24, -48 }),
	-- settled back into the hold
	key(DURATION, "Smooth", 0, 0, 0, { 0, 0, 0 }, Vector3.zero, Vector3.zero, { 0, 0, 0 }),
}

MeleeMotion.Keys = table.freeze(KEYS)

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function eased(ease: Ease, s: number): number
	if ease == "Hold" then
		return 1
	elseif ease == "Out" then
		local u = 1 - s
		return 1 - u * u * u
	end
	return s * s * (3 - 2 * s)
end

local function gunFrame(pitch: number, yaw: number, roll: number, lift: Vector3): CFrame
	return CFrame.new(lift) * GUN_YAW * CFrame.fromOrientation(math.rad(pitch), math.rad(yaw), math.rad(roll)) * GUN_YAW_INVERSE
end

function MeleeMotion.rest(): Pose
	return { Weight = 0, Pitch = 0, Yaw = 0, Gun = CFrame.identity, View = CFrame.identity }
end

function MeleeMotion.sample(elapsed: number): Pose
	if elapsed ~= elapsed or elapsed <= 0 or elapsed >= DURATION then
		return MeleeMotion.rest()
	end
	local index = #KEYS - 1
	for candidate = 1, #KEYS - 1 do
		if elapsed <= KEYS[candidate + 1].T then
			index = candidate
			break
		end
	end
	local a, b = KEYS[index], KEYS[index + 1]
	local span = b.T - a.T
	local w = eased(b.Ease, if span > 0 then math.clamp((elapsed - a.T) / span, 0, 1) else 1)
	local function at(name: string): number
		return lerp((a :: any)[name], (b :: any)[name], w)
	end
	local lift = a.Lift:Lerp(b.Lift, w)
	local move = a.Move:Lerp(b.Move, w)
	return {
		Weight = math.clamp(at("Weight"), 0, 1),
		Pitch = at("Pitch"),
		Yaw = at("Yaw"),
		Gun = gunFrame(at("GunPitch"), at("GunYaw"), at("GunRoll"), lift),
		View = CFrame.new(move) * CFrame.fromOrientation(math.rad(at("ViewPitch")), math.rad(at("ViewYaw")), math.rad(at("ViewRoll"))),
	}
end

return table.freeze(MeleeMotion)
