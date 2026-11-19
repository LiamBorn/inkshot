--!strict
--[[
	InspectMotion — the mid-match gun inspect's procedural motion (gun inspect build, stream A, 2026-10-10;
	reference/gun_inspect/PLAN.md §3 and WORKPLAN.md). The character lifts the held gun up beside the head, shows one
	side to the camera, flips it over, turns it slowly to show the other side and swings it back into the hold:
	InspectConfig.Duration (3 s), keys on InspectConfig.Beats, timed on the user's reference video. Pure: specs sample
	it.

	The key format and the blend come from LobbyController.Showroom.Motion (weapon showroom, 2026-10-08; that module is
	unchanged). Each key holds
	  * Weight    0..1: how much the motion takes over the arm and head: PuppetAnimator holds the arm up in KidPoser's
	              aim pose at least this much and blends the aim toward the key's angles,
	  * AimPitch  radians above the horizon, AimYaw radians relative to the body facing (+ = left): the gun arm,
	  * Gun       the held gun's turn (CharacterVisualController applies it like the showroom's gun pose, about the
	              point PivotAt between the gun's box centre and the grip): pitch / yaw / roll in degrees about the
	              gun's OWN axes (barrel = -Z; the guns sit GunYaw inside their models, so a roll turns about the
	              barrel) and a small lift in studs (the grip's axes, scaled per gun by Lift).
	No whole-body turn (the showroom's BodyYaw): in a match the legs keep matching the movement; the chest twists
	through the aim pose instead (KidPoser gives the chest 55 % of the aim yaw).
	The keys were solved from intents on the match camera (stream A's preview tool, A_NOTES.md): the arm up beside the
	head, first the gun's right side toward the camera, the flip, then its left side and top, then the swing back.

	(2026-10-10, smoother; the user: "make the animation look smoother") Each channel now runs through its keys on a
	monotone cubic (Fritsch-Carlson tangents: C1, never overshooting a key) instead of a smoothstep per segment, which
	stopped the gun dead on every key (0.30, 1.50, 1.65, 2.55 and 2.90 s). The gun's roll only ever moves forward
	(0 -> 360 deg over the inspect), so it never stops between the start and the end; the flip is 0.30 s (was 0.15 s:
	it peaked at about 2000 deg/s, a pop) and the lift 0.40 s. Only the first and the last key are rests.

	  InspectMotion.sample(elapsed, weaponId?) -> Pose   elapsed in seconds, clamped to [0, Duration]
	  InspectMotion.rest() -> Pose                       no override (Weight 0, Gun = identity): the hold
	  InspectMotion.blend(a, b, w) -> Pose               a -> b by w (fading a cancelled inspect into the hold)
	  InspectMotion.lift(weaponId?) -> number            the per-gun lift scale (Lift, default 1)
	  InspectMotion.withLift(gun, weaponId?) -> CFrame   a sampled Gun with that gun's lift (the animator samples
	                                                     without a weapon; the controller knows the held model)
	  InspectMotion.PivotAt                              where the controller turns the gun (0 centre .. 1 grip)
	  InspectMotion.Keys                                 the keys (specs)
	  InspectMotion.ViewKeys                             the first-person keys (specs)

	(2026-10-10, first person; the user: "make it so that the inspect can be done in 1st person as well") Every Pose
	also carries View: the first-person gun's inspect offset for CharacterVisualController/ViewGun, as the reference
	video does it: the gun comes up toward the centre-left of the screen, barrel at about 10 o'clock, one side toward
	the eye, flips over, turns slowly and swings back to the bottom right. View = CFrame.new(Move) * the turn, applied
	in the view gun's Grip frame (Move in studs: X right, Y up, -Z forward, i.e. camera space; the turn: yaw about the
	gun's up, pitch about its right, then a roll about the barrel). Same beats, same monotone cubic, same fades.

	(2026-10-11, walk anim polish; the user: "fix the inspect feature ... make it look more natural
	when inspecting"; reference/walk_anim) The first-person keys were redone. The old ones turned the gun about the palm
	and rolled it a full turn, so after the flip the stock swung to under a stud from the eye and filled the screen
	(seen from behind), and the swing back passed through a flat, side-on gun. Now ViewGun turns the gun about its own
	middle (Puppet:GetGunCenter) and Move is where that middle goes; the gun stays about 2.5 studs out, whole on screen,
	and the motion is a wrist turn, as in the user's reference clip:
	  * up to the middle, barrel at about 10 o'clock, the LEFT side canted toward the eye;
	  * a slow drift (the barrel keeps rising and swinging in, the wrist keeps turning the same way);
	  * turned round in the hands (about 150 degrees in 0.30 s, through the barrel pointing ahead): barrel at about
	    2 o'clock, the RIGHT side canted toward the eye;
	  * a slow drift, then back to the bottom right while the wrist unwinds (no full spin).
	The gun's middle stays about 2.6 studs from the eye and its stock at least 1.5. Some channel keeps moving through
	every key (no dead stops).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)

local InspectMotion = {}

export type Pose = {
	Weight: number,
	AimPitch: number,
	AimYaw: number,
	Gun: CFrame,
	View: CFrame, -- (2026-10-10, first person) the view gun's offset in its Grip frame (identity = the hold); (2026-10-11)
	-- ViewGun turns it about the gun's middle: Position = where the middle goes, Rotation = the turn about it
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

-- Where the gun turns: 0 = its box centre (the showroom's gun pose), 1 = the grip. At the grip the hand keeps holding
-- the gun through every turn (at the centre the handle drifts 0.6-0.9 studs off the hand on the match camera).
InspectMotion.PivotAt = 1

-- Per-gun lift scale (decision I5 = A: one motion for every gun; the long sniper and RPG lift a little more).
InspectMotion.Lift = table.freeze({
	InkSniper = 1.6,
	InkRPG = 1.6,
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
	-- up beside the head, barrel at 10 o'clock, the gun's right side toward the camera ...
	key(BEATS.FirstSide, 1, 1.15, 0.25, -14, 36, 100, Vector3.new(0, 0.1, 0)),
	-- ... held with a slow drift that keeps rolling the same way (no stop before the flip)
	key(BEATS.Flip, 1, 1.2, 0.2, -14, 33, 114, Vector3.new(0, 0.1, 0)),
	-- the flip: dropped a little to 9:30 and rolled over: the left side and the top
	key(BEATS.SecondSide, 1, 1.0, 0.35, -12, 51, 300, Vector3.new(0, 0.06, 0)),
	-- the slow turn: the barrel rises to 10:30
	key(BEATS.Return, 1, 1.2, 0.25, -13, 23, 318, Vector3.new(0, 0.1, 0)),
	-- the swing back into the hold
	key(BEATS.Settle, 0.15, 0.05, 0.05, 0, 0, 355),
	-- settled: the full roll ends where it started
	key(DURATION, 0, 0, 0, 0, 0, 360),
}

InspectMotion.Keys = table.freeze(KEYS)

-- (2026-10-10, first person) The first-person keys, on the same beats.
export type ViewKey = {
	T: number,
	Move: Vector3, -- studs in the view gun's Grip frame (X right, Y up, -Z forward): where the gun's middle goes
	Yaw: number, -- degrees: the barrel to the left (+)
	Pitch: number, -- degrees: the barrel up (+)
	Roll: number, -- degrees about the barrel (+ = the top toward the left; 2026-10-11: a wrist turn, not a full roll)
}

local function viewKey(t: number, move: Vector3, yaw: number, pitch: number, roll: number): ViewKey
	return table.freeze({ T = t, Move = move, Yaw = yaw, Pitch = pitch, Roll = roll })
end

-- stylua: ignore
local VIEW_KEYS: { ViewKey } = {
	-- the hold, bottom right
	viewKey(0, Vector3.zero, 0, 0, 0),
	-- (2026-10-11) up to the middle, barrel at about 10 o'clock, the left side canted toward the eye ...
	viewKey(BEATS.FirstSide, Vector3.new(-0.72, 0.34, -0.12), 44, 18, -48),
	-- ... a slow drift: the barrel keeps rising and swinging in, the wrist keeps turning the same way
	viewKey(BEATS.Flip, Vector3.new(-0.76, 0.38, -0.14), 36, 22, -58),
	-- turned round in the hands: barrel at about 2 o'clock, the right side canted toward the eye
	viewKey(BEATS.SecondSide, Vector3.new(-1.15, 0.4, -0.16), -44, 24, 48),
	-- a slow drift the same ways
	viewKey(BEATS.Return, Vector3.new(-1.05, 0.44, -0.18), -50, 28, 56),
	-- back to the bottom right, the wrist unwinding
	viewKey(BEATS.Settle, Vector3.new(-0.03, 0.02, -0.01), -1, 1, 3),
	-- settled
	viewKey(DURATION, Vector3.zero, 0, 0, 0),
}

InspectMotion.ViewKeys = table.freeze(VIEW_KEYS)

-- The channels, each a list of values on the key times, with their monotone cubic tangents (per second).
type Channel = { Values: { number }, Tangents: { number } }

local TIMES: { number } = {}
for index, k in KEYS do
	TIMES[index] = k.T
end

-- Fritsch-Carlson / Brodlie tangents: zero at the two rests and where a channel turns back (a key is its peak), else
-- a weighted harmonic mean of the neighbouring slopes, which keeps every segment between its two key values.
local function tangents(values: { number }): { number }
	local count = #values
	local slopes: { number } = {}
	for index = 1, count - 1 do
		slopes[index] = (values[index + 1] - values[index]) / (TIMES[index + 1] - TIMES[index])
	end
	local result: { number } = table.create(count, 0)
	for index = 2, count - 1 do
		local before, after = slopes[index - 1], slopes[index]
		if before * after > 0 then
			local h0 = TIMES[index] - TIMES[index - 1]
			local h1 = TIMES[index + 1] - TIMES[index]
			local w1, w2 = 2 * h1 + h0, h1 + 2 * h0
			result[index] = (w1 + w2) / (w1 / before + w2 / after)
		end
	end
	return result
end

local function channel(read: (Key) -> number): Channel
	local values: { number } = {}
	for index, k in KEYS do
		values[index] = read(k)
	end
	return { Values = values, Tangents = tangents(values) }
end

local CHANNELS = {
	Weight = channel(function(k)
		return k.Weight
	end),
	AimPitch = channel(function(k)
		return k.AimPitch
	end),
	AimYaw = channel(function(k)
		return k.AimYaw
	end),
	GunPitch = channel(function(k)
		return k.GunPitch
	end),
	GunYaw = channel(function(k)
		return k.GunYaw
	end),
	GunRoll = channel(function(k)
		return k.GunRoll
	end),
	LiftX = channel(function(k)
		return k.Lift.X
	end),
	LiftY = channel(function(k)
		return k.Lift.Y
	end),
	LiftZ = channel(function(k)
		return k.Lift.Z
	end),
}

for index, k in VIEW_KEYS do
	assert(k.T == TIMES[index], "InspectMotion: the view keys sit on the same beats as the keys")
end

local function viewChannel(read: (ViewKey) -> number): Channel
	local values: { number } = {}
	for index, k in VIEW_KEYS do
		values[index] = read(k)
	end
	return { Values = values, Tangents = tangents(values) }
end

local VIEW = {
	X = viewChannel(function(k)
		return k.Move.X
	end),
	Y = viewChannel(function(k)
		return k.Move.Y
	end),
	Z = viewChannel(function(k)
		return k.Move.Z
	end),
	Yaw = viewChannel(function(k)
		return k.Yaw
	end),
	Pitch = viewChannel(function(k)
		return k.Pitch
	end),
	Roll = viewChannel(function(k)
		return k.Roll
	end),
}

-- The cubic Hermite value of `c` in segment `index` at s (0..1 of the segment, `span` seconds long).
local function hermite(c: Channel, index: number, s: number, span: number): number
	local p0, p1 = c.Values[index], c.Values[index + 1]
	local m0, m1 = c.Tangents[index] * span, c.Tangents[index + 1] * span
	local s2 = s * s
	local s3 = s2 * s
	return (2 * s3 - 3 * s2 + 1) * p0 + (s3 - 2 * s2 + s) * m0 + (3 * s2 - 2 * s3) * p1 + (s3 - s2) * m1
end

local GUN_YAW = CFrame.Angles(0, InspectMotion.GunYaw, 0)
local GUN_YAW_INVERSE = GUN_YAW:Inverse()

-- The gun's turn about its centre (in the grip's frame): the angles about the gun's own axes, then the lift.
local function gunFrame(pitch: number, yaw: number, roll: number, lift: Vector3): CFrame
	return CFrame.new(lift)
		* GUN_YAW
		* CFrame.fromOrientation(math.rad(pitch), math.rad(yaw), math.rad(roll))
		* GUN_YAW_INVERSE
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function InspectMotion.rest(): Pose
	return { Weight = 0, AimPitch = 0, AimYaw = 0, Gun = CFrame.identity, View = CFrame.identity }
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
		return InspectMotion.rest() -- exact: the full roll (360) ends where it started
	end
	local index = #KEYS - 1
	for candidate = 1, #KEYS - 1 do
		if x <= KEYS[candidate + 1].T then
			index = candidate
			break
		end
	end
	local span = KEYS[index + 1].T - KEYS[index].T
	local s = if span > 0 then (x - KEYS[index].T) / span else 1
	local function at(c: Channel): number
		return hermite(c, index, s, span)
	end
	local gun = gunFrame(
		at(CHANNELS.GunPitch),
		at(CHANNELS.GunYaw),
		at(CHANNELS.GunRoll),
		Vector3.new(at(CHANNELS.LiftX), at(CHANNELS.LiftY), at(CHANNELS.LiftZ))
	)
	local view = CFrame.new(at(VIEW.X), at(VIEW.Y), at(VIEW.Z))
		* CFrame.fromOrientation(math.rad(at(VIEW.Pitch)), math.rad(at(VIEW.Yaw)), math.rad(at(VIEW.Roll)))
	return {
		Weight = math.clamp(at(CHANNELS.Weight), 0, 1),
		AimPitch = at(CHANNELS.AimPitch),
		AimYaw = at(CHANNELS.AimYaw),
		Gun = InspectMotion.withLift(gun, weaponId),
		View = view,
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
		View = a.View:Lerp(b.View, t),
	}
end

return table.freeze(InspectMotion)
