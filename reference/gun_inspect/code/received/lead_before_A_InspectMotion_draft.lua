--!strict
--[[
	InspectMotion — the mid-match gun inspect's procedural motion (gun inspect build, stream A, 2026-10-10;
	reference/gun_inspect/PLAN.md §3 and WORKPLAN.md). The character lifts the held gun above the right shoulder, shows
	one side to the camera, flips it over fast, turns it slowly to show the other side and swings it back into the hold:
	InspectConfig.Duration (3 s), keys on InspectConfig.Beats, timed on the user's reference video. Pure: specs sample it.

	The key format, the smoothstep sampler and the blend are copied from LobbyController.Showroom.Motion (weapon
	showroom, 2026-10-08; that module is unchanged). Each key holds
	  * Weight    0..1: how much the motion takes over the arm and head: PuppetAnimator holds the arm up in KidPoser's
	              aim pose at least this much and blends the aim toward the key's angles,
	  * AimPitch  radians above the horizon, AimYaw radians relative to the body facing (+ = left): the gun arm,
	  * Gun       the held gun's turn about its box centre (CharacterVisualController applies it like the showroom's
	              gun pose): pitch / yaw / roll in degrees about the gun's OWN axes (barrel = -Z; the guns sit GunYaw
	              inside their models, so a roll turns about the barrel) and a lift in studs (the grip's axes, scaled
	              per gun by Lift),
	eased between keys with smoothstep. No whole-body turn (the showroom's BodyYaw): in a match the legs keep matching
	the movement; the chest twists through the aim pose instead (KidPoser gives the chest 55 % of the aim yaw).

	  InspectMotion.sample(elapsed, weaponId?) -> Pose   elapsed in seconds, clamped to [0, Duration]
	  InspectMotion.rest() -> Pose                       no override (Weight 0, Gun = identity): the hold
	  InspectMotion.blend(a, b, w) -> Pose               a -> b by w (fading a cancelled inspect into the hold)
	  InspectMotion.lift(weaponId?) -> number            the per-gun lift scale (Lift, default 1)
	  InspectMotion.withLift(gun, weaponId?) -> CFrame   a sampled Gun with that gun's lift (the animator samples
	                                                     without a weapon; the controller knows the held model)
	  InspectMotion.Keys                                 the keys (specs)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)

local InspectMotion = {}

export type Pose = {
	Weight: number,
	AimPitch: number,
	AimYaw: number,
	Gun: CFrame,
}

export type Key = {
	T: number, -- seconds from the start
	Weight: number,
	AimPitch: number,
	AimYaw: number,
	GunPitch: number, -- degrees, about the gun's own axes
	GunYaw: number,
	GunRoll: number,
	Lift: Vector3, -- studs, in the grip's axes
}

local BEATS = InspectConfig.Beats
local DURATION = InspectConfig.Duration

InspectMotion.Duration = DURATION

-- The arsenal guns sit yawed this much inside their models, the barrel toward the grip's -X side (measured by the
-- weapon showroom's stream A: Showroom.Character.GunYaw).
InspectMotion.GunYaw = math.rad(16)

-- Per-gun lift scale (decision I5 = A: one motion for every gun; the long sniper and RPG lift a little more).
InspectMotion.Lift = table.freeze({
	InkSniper = 1.35,
	InkRPG = 1.35,
} :: { [string]: number })

local function key(
	t: number,
	weight: number,
	pitch: number,
	yaw: number,
	gunPitch: number,
	gunYaw: number,
	gunRoll: number,
	lift: Vector3?
): Key
	return table.freeze({
		T = t,
		Weight = weight,
		AimPitch = pitch,
		AimYaw = yaw,
		GunPitch = gunPitch,
		GunYaw = gunYaw,
		GunRoll = gunRoll,
		Lift = lift or Vector3.zero,
	})
end

-- stylua: ignore
local KEYS: { Key } = {
	-- rest: the hold
	key(0, 0, 0, 0, 0, 0, 0),
	-- up above the right shoulder, the first side toward the camera ...
	key(BEATS.FirstSide, 1, 0.85, 0.35, 10, 40, -95, Vector3.new(0, 0.35, 0.1)),
	-- ... held with a slow drift
	key(BEATS.Flip, 1, 0.9, 0.3, 14, 44, -85, Vector3.new(0, 0.4, 0.1)),
	-- the fast flip: dropped a little and rolled over, the second side
	key(BEATS.SecondSide, 1, 0.75, 0.4, 4, 34, -265, Vector3.new(0, 0.3, 0.1)),
	-- the slow turn: the barrel rises, the top shows
	key(BEATS.Return, 1, 0.95, 0.3, 18, 40, -280, Vector3.new(0, 0.42, 0.1)),
	-- the quick swing back into the hold
	key(BEATS.Settle, 0.15, 0.05, 0.05, 0, 0, -355),
	-- settled: a full roll ends where it started
	key(DURATION, 0, 0, 0, 0, 0, -360),
}

InspectMotion.Keys = table.freeze(KEYS)

local GUN_YAW = CFrame.Angles(0, InspectMotion.GunYaw, 0)
local GUN_YAW_INVERSE = GUN_YAW:Inverse()

local function smooth(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- The gun's turn about its centre (in the grip's frame): the angles about the gun's own axes, then the lift.
local function gunFrame(pitch: number, yaw: number, roll: number, lift: Vector3): CFrame
	return CFrame.new(lift)
		* GUN_YAW
		* CFrame.fromOrientation(math.rad(pitch), math.rad(yaw), math.rad(roll))
		* GUN_YAW_INVERSE
end

function InspectMotion.rest(): Pose
	return { Weight = 0, AimPitch = 0, AimYaw = 0, Gun = CFrame.identity }
end

function InspectMotion.lift(weaponId: string?): number
	local scale = if weaponId ~= nil then InspectMotion.Lift[weaponId] else nil
	return if scale ~= nil then scale else 1
end

function InspectMotion.withLift(gun: CFrame, weaponId: string?): CFrame
	local scale = InspectMotion.lift(weaponId)
	if scale == 1 then
		return gun
	end
	return CFrame.new(gun.Position * scale) * gun.Rotation
end

function InspectMotion.sample(elapsed: number, weaponId: string?): Pose
	local x = if elapsed == elapsed then math.clamp(elapsed, 0, DURATION) else 0
	if x >= DURATION then
		return InspectMotion.rest() -- exact: the full roll (-360) ends where it started
	end
	local a, b = KEYS[1], KEYS[#KEYS]
	for index = 1, #KEYS - 1 do
		if x <= KEYS[index + 1].T then
			a, b = KEYS[index], KEYS[index + 1]
			break
		end
	end
	local span = b.T - a.T
	local t = if span > 0 then smooth((x - a.T) / span) else 1
	local gun = gunFrame(lerp(a.GunPitch, b.GunPitch, t), lerp(a.GunYaw, b.GunYaw, t), lerp(a.GunRoll, b.GunRoll, t), a.Lift:Lerp(b.Lift, t))
	return {
		Weight = lerp(a.Weight, b.Weight, t),
		AimPitch = lerp(a.AimPitch, b.AimPitch, t),
		AimYaw = lerp(a.AimYaw, b.AimYaw, t),
		Gun = InspectMotion.withLift(gun, weaponId),
	}
end

-- `a` blended toward `b` by w (0 = a, 1 = b): a cancelled inspect fades into the hold over a few frames.
function InspectMotion.blend(a: Pose, b: Pose, w: number): Pose
	local t = math.clamp(w, 0, 1)
	return {
		Weight = lerp(a.Weight, b.Weight, t),
		AimPitch = lerp(a.AimPitch, b.AimPitch, t),
		AimYaw = lerp(a.AimYaw, b.AimYaw, t),
		Gun = a.Gun:Lerp(b.Gun, t),
	}
end

return table.freeze(InspectMotion)
