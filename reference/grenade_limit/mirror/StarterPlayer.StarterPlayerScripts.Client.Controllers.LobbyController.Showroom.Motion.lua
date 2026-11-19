--!strict
--[[
	Showroom.Motion — the display character's procedural Draw / Inspect / Reload (weapon showroom, 2026-10-08;
	PLAN.md §5, stream D). No authored animation assets: each motion is a few keyframes of
	  * Weight    0..1: how much the motion's aim overrides the cursor aim,
	  * AimPitch  radians above the horizon, AimYaw radians relative to the body (+ = left): the arm and head pose
	              (PuppetAnimator / KidPoser aim the gun arm along it while the aim is held),
	  * BodyYaw   radians the whole character turns about its feet (+ = left),
	  * Gun       the held gun's pose about its box centre (DisplayPuppet:SetWeaponOffset): pitch / yaw / roll in
	              degrees (roll about the barrel) and a small offset in studs,
	  * Hold      the aim pose is held (PlayAction "AimStart") while true,
	eased between keyframes with smoothstep. Pure: specs sample it.
	  Draw     0.6 s: the gun swings up from low on the right into the aim, then settles to the carry pose.
	  Inspect  3.0 s: lift the gun, turn to show its right side to the camera, flip it over to show the left side,
	           roll it back round and settle.
	  Reload   stretched to the weapon's Magazine.ReloadTime: tilt the magazine toward the camera, mag out (a drop),
	           mag in (a jolt up), a charging-handle snap, back to the aim.

	  Motion.duration(kind, reloadTime?) -> number
	  Motion.sample(kind, u) -> Pose        u = time / duration, clamped to [0, 1]
	  Motion.rest() -> Pose                 no override (Weight 0, Gun = identity)
	  Motion.blend(a, b, w) -> Pose         a -> b by w (fading a cancelled motion out)
]]

local Motion = {}

export type Kind = "Draw" | "Inspect" | "Reload"

export type Pose = {
	Weight: number,
	AimPitch: number,
	AimYaw: number,
	BodyYaw: number,
	Gun: CFrame,
	Hold: boolean,
}

type Key = {
	U: number,
	Weight: number,
	AimPitch: number,
	AimYaw: number,
	BodyYaw: number,
	GunPitch: number, -- degrees
	GunYaw: number,
	GunRoll: number,
	GunPos: Vector3,
}

Motion.Durations = table.freeze({
	Draw = 0.6,
	Inspect = 3.0,
	Reload = 1.6, -- default only: the weapon's Magazine.ReloadTime wins
})

-- The aim pose is held while u is below this (then it relaxes into the carry pose).
Motion.HoldUntil = table.freeze({
	Draw = 0.8,
	Inspect = 0.95,
	Reload = 0.9,
})

local function key(u: number, weight: number, pitch: number, yaw: number, body: number, gunPitch: number, gunYaw: number, gunRoll: number, gunPos: Vector3?): Key
	return table.freeze({
		U = u,
		Weight = weight,
		AimPitch = pitch,
		AimYaw = yaw,
		BodyYaw = body,
		GunPitch = gunPitch,
		GunYaw = gunYaw,
		GunRoll = gunRoll,
		GunPos = gunPos or Vector3.zero,
	})
end

local KEYS: { [Kind]: { Key } } = {
	-- from low on the right (barrel toward the floor) up into the aim, a small overshoot, then the cursor aim
	Draw = {
		key(0, 1, -1.0, -0.35, 0, -60, 10, -25, Vector3.new(0.15, -0.3, 0.3)),
		key(0.55, 0.65, -0.12, -0.08, 0, 8, 0, -4, Vector3.new(0, 0.05, 0)),
		key(1, 0, 0, 0, 0, 0, 0, 0),
	},
	-- lift, turn left so the gun's right side faces the camera, sway, flip it over (left side), roll it round, settle
	Inspect = {
		key(0, 0, 0, 0, 0, 0, 0, 0),
		key(0.12, 1, 0.3, 0.25, 1.15, 0, 0, -15, Vector3.new(0, 0.1, 0)),
		key(0.38, 1, 0.34, 0.2, 1.1, 5, 8, -10, Vector3.new(0, 0.12, 0)),
		key(0.52, 1, 0.3, 0.25, 1.15, 0, 0, -185, Vector3.new(0, 0.15, 0)),
		key(0.78, 1, 0.28, 0.22, 1.1, -5, -6, -175, Vector3.new(0, 0.12, 0)),
		key(0.9, 0.6, 0.1, 0.1, 0.4, 0, 0, -330, Vector3.new(0, 0.05, 0)),
		key(1, 0, 0, 0, 0, 0, 0, -360),
	},
	-- tilt the magazine toward the camera, mag out (drop), mag in (jolt up), handle snap, back
	Reload = {
		key(0, 0, 0, 0, 0, 0, 0, 0),
		key(0.15, 1, -0.35, 0.25, 0.25, -8, 6, -55),
		key(0.3, 1, -0.38, 0.25, 0.25, -10, 6, -60, Vector3.new(0, -0.16, 0)),
		key(0.45, 1, -0.36, 0.25, 0.25, -8, 6, -58, Vector3.new(0, -0.1, 0)),
		key(0.62, 1, -0.32, 0.25, 0.25, -2, 6, -55, Vector3.new(0, 0.12, 0)),
		key(0.7, 1, -0.3, 0.22, 0.22, -6, 4, -50),
		key(0.82, 0.8, -0.2, 0.15, 0.15, 10, 0, -20),
		key(1, 0, 0, 0, 0, 0, 0, 0),
	},
}

local function smooth(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function gunFrame(pitch: number, yaw: number, roll: number, offset: Vector3): CFrame
	-- the gun's frame: barrel along -Z, so roll is about Z; applied about the gun's centre (DisplayPuppet)
	return CFrame.new(offset) * CFrame.fromOrientation(math.rad(pitch), math.rad(yaw), math.rad(roll))
end

function Motion.rest(): Pose
	return { Weight = 0, AimPitch = 0, AimYaw = 0, BodyYaw = 0, Gun = CFrame.identity, Hold = false }
end

function Motion.duration(kind: Kind, reloadTime: number?): number
	if kind == "Reload" and reloadTime ~= nil and reloadTime == reloadTime and reloadTime > 0 then
		return reloadTime
	end
	return Motion.Durations[kind]
end

function Motion.sample(kind: Kind, u: number): Pose
	local keys = KEYS[kind]
	local x = if u == u then math.clamp(u, 0, 1) else 0
	local a, b = keys[1], keys[#keys]
	for index = 1, #keys - 1 do
		if x <= keys[index + 1].U then
			a, b = keys[index], keys[index + 1]
			break
		end
	end
	local span = b.U - a.U
	local t = if span > 0 then smooth((x - a.U) / span) else 1
	local pose: Pose = {
		Weight = lerp(a.Weight, b.Weight, t),
		AimPitch = lerp(a.AimPitch, b.AimPitch, t),
		AimYaw = lerp(a.AimYaw, b.AimYaw, t),
		BodyYaw = lerp(a.BodyYaw, b.BodyYaw, t),
		Gun = gunFrame(lerp(a.GunPitch, b.GunPitch, t), lerp(a.GunYaw, b.GunYaw, t), lerp(a.GunRoll, b.GunRoll, t), a.GunPos:Lerp(b.GunPos, t)),
		Hold = x < Motion.HoldUntil[kind],
	}
	if x >= 1 then
		pose.Gun = CFrame.identity -- exact: a full roll (-360) ends where it started
		pose.Hold = false
	end
	return pose
end

-- `a` blended toward `b` by w (0 = a, 1 = b): used to fade a cancelled motion out over a few frames.
function Motion.blend(a: Pose, b: Pose, w: number): Pose
	local t = math.clamp(w, 0, 1)
	return {
		Weight = lerp(a.Weight, b.Weight, t),
		AimPitch = lerp(a.AimPitch, b.AimPitch, t),
		AimYaw = lerp(a.AimYaw, b.AimYaw, t),
		BodyYaw = lerp(a.BodyYaw, b.BodyYaw, t),
		Gun = a.Gun:Lerp(b.Gun, t),
		Hold = if t < 1 then a.Hold or b.Hold else b.Hold,
	}
end

return table.freeze(Motion)
