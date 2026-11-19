--!strict
--[[
	InspectShow — the SHOWCASE gun inspect's motion (weapon inspect build, 2026-11-10; reference/weapon_inspect/PLAN.md
	§5, numbers = the plan's videos: preview/weapons/inspect.js). The user: "animating the players humanoid to allow
	them to be able to turn the gun in all different angles ... make sure all the animations are smooth".

	The gun leads. A preset (Rifle, Long, Heavy, Pistol) is a list of keys; each key says where the gun's box CENTRE is
	in camera space (studs: X right, Y up, -Z away from the eye; nil = the hip hold) and how it is turned:
	  Yaw    about the camera's up: 0 = barrel ahead, +90 = barrel LEFT (the left side faces the eye), -90 = barrel right
	  Pitch  barrel up (+)
	  Tip    a turn in the screen plane, applied last (+ = counter-clockwise as the eye sees it)
	  Tilt   a roll about the gun's own barrel (+ leans the top toward the gun's left side)
	  Left   the left hand: 1 = on the gun, 0 = off it, at Free (camera space)
	Every channel runs through its keys on the monotone cubic InspectMotion uses (Fritsch-Carlson: C1, never past a
	key), so the same smoothness limits hold (Tests/Characters/InspectShow). On top: a small drift that is always on
	(Showcase.Life), the hold's sway, a settle as the gun lands in the hip hold, the pistol's finger spin (one forward
	turn about the trigger guard) and the shotgun's pump rack.

	Pure (no Instances): the first-person arms rig (CharacterVisualController.FpsViewModel), the animator
	(PuppetAnimator: the third-person body), the rules (WeaponController.InspectGate, WeaponService) and specs read it.

	  InspectShow.style(): "Showcase" | "Classic"          the live switch (InspectConfig's Style attribute, else Style)
	  InspectShow.presetFor(weaponId?): string?            the preset a gun plays; nil = Classic (InspectMotion's 3 s)
	  InspectShow.duration(preset?): number                InspectConfig.Duration for nil
	  InspectShow.cameraUntil(preset?) / .clicks(preset?) / .holdFrom(preset?)
	  InspectShow.sample(preset, elapsed, hip, scale, sway?, swayT?, pump?) -> Pose   first person (camera space)
	  InspectShow.turn(preset, elapsed) -> CFrame          the gun's turn alone (no life, sway or settle; specs)
	  InspectShow.third(preset, elapsed) -> (weight, gun, left)   third person: the chest hold's weight, the held
	                                                       gun's turn in its Grip frame, the left hand on the gun
	  InspectShow.barrel(weaponId?) -> CFrame              the gun's barrel frame in its Grip frame
	  InspectShow.barrelSide(weaponId?) -> number          the barrel line's X in that frame (studs right of the Grip)
	Owner: weapon inspect build (lead), 2026-11-10.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)

local SHOW = InspectConfig.Showcase
local LIFE = SHOW.Life
local HOLD = SHOW.Hold
local SETTLE = SHOW.Settle
local PUMP = SHOW.Pump
local CHEST = SHOW.Chest
local MUZZLE_SHOT = ShotVfxConfig.MuzzleShot

export type Key = {
	T: number,
	C: Vector3?, -- the gun centre, camera space; nil = the hip hold
	Yaw: number,
	Pitch: number,
	Tip: number,
	Tilt: number,
	Left: number,
	Free: Vector3, -- where the left hand is while it is off the gun, camera space
}

export type Click = { Beat: string, At: number }

export type Preset = {
	Id: string,
	Duration: number,
	Beats: { [string]: number },
	Keys: { Key },
	Times: { number },
	Spin: { Vector2 }?, -- X = time, Y = degrees
	LeftAt: { { any } }, -- { time, "Support" | "Under" | "Free" }
	Clicks: { Click },
}

export type Pose = {
	C: Vector3, -- the gun centre, camera space (before the spin)
	Rotation: CFrame, -- the turn without the spin
	Spin: number, -- degrees (the pistol)
	Left: number, -- 0..1 on the gun
	Free: Vector3,
	LeftAt: string,
	Engage: number, -- 0..1 the hands are on their inspect points
	Pump: number, -- studs the left hand slides back along the barrel (the shotgun)
}

local InspectShow = {}

local DEFAULT_FREE = Vector3.new(-0.6, -1.1, -1.8)

local function key(t: number, c: Vector3?, yaw: number, pitch: number, tip: number, tilt: number, left: number, free: Vector3?): any
	return { T = t, C = c, Yaw = yaw, Pitch = pitch, Tip = tip, Tilt = tilt, Left = left, Free = free }
end

local function preset(id: string, duration: number, beats: { [string]: number }, keys: { any }, leftAt: { { any } }, clicks: { Click }, spin: { Vector2 }?): Preset
	local times: { number } = {}
	local last = DEFAULT_FREE
	for index, k in keys do
		times[index] = k.T
		if k.Free == nil then
			k.Free = last
		else
			last = k.Free
		end
		table.freeze(k)
	end
	assert(keys[1].T == 0 and keys[#keys].T == duration, "InspectShow: a preset starts at 0 and ends at its Duration")
	return table.freeze({
		Id = id,
		Duration = duration,
		Beats = table.freeze(beats),
		Keys = table.freeze(keys),
		Times = table.freeze(times),
		Spin = if spin ~= nil then table.freeze(spin) else nil,
		LeftAt = table.freeze(leftAt),
		Clicks = table.freeze(clicks),
	})
end

local V = Vector3.new

-- stylua: ignore
local RIFLE = preset("Rifle", 4.8,
	{ LeftSide = 0.55, LeftLook = 1.45, Top = 1.95, Turn = 2.28, RightSide = 2.6, RightLook = 3.4, Under = 3.9, Return = 4.25, Settle = 4.8 },
	{
		key(0.00, nil, 0, 0, 0, 0, 1),
		key(0.55, V(-0.16, -0.24, -1.68), 74, 0, -22, 10, 1), -- lift: the left side to the eye, barrel up-left
		key(1.45, V(-0.10, -0.18, -1.52), 82, 0, -30, 20, 1), -- a slow look along it
		key(1.95, V(0.04, -0.32, -1.50), 60, 0, -14, 58, 0, V(-0.95, -1.05, -1.75)), -- the top; the left hand lets go
		key(2.28, V(0.10, -0.36, -2.15), -8, 6, 4, 22, 0, V(-0.8, -1.0, -1.9)), -- turned round at arm's length
		key(2.60, V(0.24, -0.24, -1.66), -76, 0, 24, -10, 0.1, V(-0.55, -0.95, -1.9)), -- the right side
		key(3.40, V(0.18, -0.18, -1.50), -84, 0, 31, -20, 1), -- a slow look; the left hand under the receiver
		key(3.90, V(0.14, -0.16, -1.56), -74, 0, 22, 52, 0, V(-0.75, -1.0, -1.7)), -- the underside
		key(4.25, V(0.40, -0.52, -1.95), -28, 4, 8, 16, 0.3, V(-0.5, -1.1, -1.9)), -- on the way back
		key(4.80, nil, 0, 0, 0, 0, 1),
	},
	{ { 0, "Support" }, { 2.2, "Under" }, { 3.95, "Support" } },
	{ { Beat = "Flip", At = 1.95 }, { Beat = "Settle", At = 4.52 } }
)

-- stylua: ignore
local LONG = preset("Long", 5.0,
	{ LeftSide = 0.6, LeftLook = 1.55, Top = 2.05, Turn = 2.4, RightSide = 2.75, RightLook = 3.55, Under = 4.05, Return = 4.4, Settle = 5.0 },
	{
		key(0.00, nil, 0, 0, 0, 0, 1),
		key(0.60, V(-0.10, -0.21, -2.13), 72, 0, -18, 10, 1),
		key(1.55, V(-0.04, -0.15, -1.96), 80, 0, -25, 20, 1),
		key(2.05, V(0.02, -0.31, -1.92), 60, 0, -12, 56, 0, V(-1.0, -1.05, -1.8)),
		key(2.40, V(0.06, -0.36, -2.75), -8, 6, 4, 22, 0, V(-0.85, -1.0, -1.95)),
		key(2.75, V(0.06, -0.23, -2.10), -74, 0, 19, -10, 0.1, V(-0.6, -0.95, -1.95)),
		key(3.55, V(0.02, -0.17, -1.94), -82, 0, 26, -20, 1),
		key(4.05, V(0.02, -0.15, -1.98), -72, 0, 18, 50, 0, V(-0.75, -1.0, -1.75)),
		key(4.40, V(0.36, -0.50, -2.15), -28, 4, 7, 16, 0.3, V(-0.5, -1.1, -1.9)),
		key(5.00, nil, 0, 0, 0, 0, 1),
	},
	{ { 0, "Support" }, { 2.3, "Under" }, { 4.1, "Support" } },
	{ { Beat = "Flip", At = 2.05 }, { Beat = "Settle", At = 4.7 } }
)

-- stylua: ignore
local HEAVY = preset("Heavy", 5.4,
	{ LeftSide = 0.7, LeftLook = 1.7, Top = 2.3, Turn = 2.68, RightSide = 3.05, RightLook = 3.9, Under = 4.4, Return = 4.75, Settle = 5.4 },
	{
		key(0.00, nil, 0, 0, 0, 0, 1),
		key(0.70, V(-0.12, -0.28, -2.09), 70, 0, -15, 8, 1),
		key(1.70, V(-0.06, -0.23, -1.94), 78, 0, -21, 16, 1),
		key(2.30, V(0.02, -0.38, -1.90), 56, 0, -10, 50, 0.1, V(-1.0, -1.1, -1.8)),
		key(2.68, V(0.06, -0.42, -2.70), -8, 5, 3, 18, 0, V(-0.85, -1.05, -1.95)),
		key(3.05, V(0.08, -0.30, -2.08), -72, 0, 15, -8, 0.1, V(-0.6, -1.0, -1.95)),
		key(3.90, V(0.04, -0.25, -1.94), -80, 0, 21, -16, 1),
		key(4.40, V(0.04, -0.22, -1.98), -70, 0, 15, 44, 0, V(-0.75, -1.05, -1.75)),
		key(4.75, V(0.36, -0.52, -2.15), -28, 3, 6, 14, 0.3, V(-0.5, -1.1, -1.9)),
		key(5.40, nil, 0, 0, 0, 0, 1),
	},
	{ { 0, "Support" }, { 2.6, "Under" }, { 4.45, "Support" } },
	{ { Beat = "Flip", At = 2.3 }, { Beat = "Settle", At = 5.05 } }
)

-- one hand: left side, right side, a finger spin round the trigger guard, the catch
-- stylua: ignore
local PISTOL = preset("Pistol", 4.2,
	{ LeftSide = 0.5, LeftLook = 1.25, RightSide = 1.8, RightLook = 2.45, Spin = 2.6, Catch = 3.22, Return = 3.6, Settle = 4.2 },
	{
		key(0.00, nil, 0, 0, 0, 0, 0, V(-0.55, -1.15, -1.55)),
		key(0.50, V(-0.04, -0.14, -1.62), 72, 0, -24, 12, 0, V(-0.6, -1.15, -1.6)),
		key(1.25, V(0.00, -0.10, -1.52), 80, 0, -32, 22, 0, V(-0.6, -1.15, -1.6)),
		key(1.80, V(0.08, -0.12, -1.60), -74, 0, 26, -12, 0, V(-0.6, -1.1, -1.6)),
		key(2.45, V(0.04, -0.08, -1.52), -82, 0, 33, -20, 0, V(-0.6, -1.1, -1.6)),
		key(2.60, V(0.04, 0.10, -1.66), -86, 0, 20, -4, 0, V(-0.55, -1.05, -1.6)),
		key(3.22, V(0.04, 0.08, -1.66), -84, 0, 18, -4, 0, V(-0.5, -1.0, -1.6)),
		key(3.60, V(0.40, -0.50, -1.75), -30, 2, 6, -2, 0, V(-0.5, -1.05, -1.6)),
		key(4.20, nil, 0, 0, 0, 0, 0, V(-0.55, -1.15, -1.55)),
	},
	{ { 0, "Free" } },
	{ { Beat = "Flip", At = 1.42 }, { Beat = "Settle", At = 3.24 } },
	{ Vector2.new(2.6, 0), Vector2.new(2.74, 60), Vector2.new(2.91, 180), Vector2.new(3.08, 300), Vector2.new(3.22, 360) }
)

InspectShow.Presets = table.freeze({ Rifle = RIFLE, Long = LONG, Heavy = HEAVY, Pistol = PISTOL } :: { [string]: Preset })

------------------------------------------------------------------------------------------------------------ switches

-- The live style: InspectConfig's attribute Style ("Classic" | "Showcase"), else InspectConfig.Style.
function InspectShow.style(): string
	local value = script.Parent.Parent.Config.InspectConfig:GetAttribute("Style")
	if value ~= "Classic" and value ~= "Showcase" then
		value = InspectConfig.Style
	end
	return if value == "Classic" then "Classic" else "Showcase"
end

-- The preset a gun's inspect plays; nil = the Classic inspect (InspectMotion).
function InspectShow.presetFor(weaponId: string?): string?
	if InspectShow.style() ~= "Showcase" then
		return nil
	end
	local gun = if weaponId ~= nil then (SHOW.Guns :: any)[weaponId] else nil
	local name = if gun ~= nil and gun.Preset ~= nil then gun.Preset else SHOW.DefaultPreset
	return if InspectShow.Presets[name] ~= nil then name else SHOW.DefaultPreset
end

local function presetOf(name: string?): Preset?
	return if name ~= nil then InspectShow.Presets[name] else nil
end

function InspectShow.duration(name: string?): number
	local p = presetOf(name)
	return if p ~= nil then p.Duration else InspectConfig.Duration
end

-- The camera's push-in is on from the start until this (the swing back).
function InspectShow.cameraUntil(name: string?): number
	local p = presetOf(name)
	return if p ~= nil then p.Beats.Return else InspectConfig.Beats.Return
end

-- The handling clicks ("Flip", "Settle") and when they play.
local CLASSIC_CLICKS: { Click } = table.freeze({
	table.freeze({ Beat = "Flip", At = InspectConfig.Beats.Flip }),
	table.freeze({ Beat = "Settle", At = InspectConfig.Beats.Settle }),
})
function InspectShow.clicks(name: string?): { Click }
	local p = presetOf(name)
	return if p ~= nil then p.Clicks else CLASSIC_CLICKS
end

-- A V held from the first press waits for the first side before it holds.
function InspectShow.holdFrom(name: string?): number
	local p = presetOf(name)
	return if p ~= nil then p.Beats.LeftSide else math.huge
end

------------------------------------------------------------------------------------------------------------ the curve

-- The monotone cubic through (times[i], read(i)) at t: tangents 0 at the two ends and where the channel turns back,
-- else the weighted harmonic mean of the neighbouring slopes (InspectMotion's curve, for one segment).
local function mono(times: { number }, count: number, read: (number) -> number, t: number): number
	if t <= times[1] then
		return read(1)
	elseif t >= times[count] then
		return read(count)
	end
	local i = 1
	while t > times[i + 1] do
		i += 1
	end
	local h = times[i + 1] - times[i]
	local p0, p1 = read(i), read(i + 1)
	local d = (p1 - p0) / h
	local m0, m1 = 0, 0
	if i > 1 then
		local hb = times[i] - times[i - 1]
		local db = (p0 - read(i - 1)) / hb
		if db * d > 0 then
			local w1, w2 = 2 * h + hb, h + 2 * hb
			m0 = (w1 + w2) / (w1 / db + w2 / d)
		end
	end
	if i + 1 < count then
		local ha = times[i + 2] - times[i + 1]
		local da = (read(i + 2) - p1) / ha
		if d * da > 0 then
			local w1, w2 = 2 * ha + h, ha + 2 * h
			m1 = (w1 + w2) / (w1 / d + w2 / da)
		end
	end
	local s = (t - times[i]) / h
	local s2 = s * s
	local s3 = s2 * s
	return (2 * s3 - 3 * s2 + 1) * p0 + (s3 - 2 * s2 + s) * h * m0 + (3 * s2 - 2 * s3) * p1 + (s3 - s2) * h * m1
end

local function smooth(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

local function spinAt(p: Preset, t: number): number
	local spin = p.Spin
	if spin == nil then
		return 0
	end
	local times: { number } = table.create(#spin)
	for index, point in spin do
		times[index] = point.X
	end
	return mono(times, #spin, function(i: number): number
		return spin[i].Y
	end, t)
end

-- The four angles at t (degrees), with the life drift.
local function angles(p: Preset, t: number, life: boolean): (number, number, number, number)
	local keys, times, count = p.Keys, p.Times, #p.Keys
	local yaw = mono(times, count, function(i: number): number
		return keys[i].Yaw
	end, t)
	local pitch = mono(times, count, function(i: number): number
		return keys[i].Pitch
	end, t)
	local tip = mono(times, count, function(i: number): number
		return keys[i].Tip
	end, t)
	local tilt = mono(times, count, function(i: number): number
		return keys[i].Tilt
	end, t)
	if life then
		-- in over the first 0.5 s, out over the last 0.5 s
		local envelope = smooth(math.min(t / 0.5, (p.Duration - t) / 0.5))
		tip += LIFE.Tip * envelope * math.sin(t * 2.6 + 0.4)
		tilt += LIFE.Tilt * envelope * math.sin(t * 1.9 + 1.7)
		yaw += LIFE.Yaw * envelope * math.sin(t * 2.2 + 2.9)
	end
	return yaw, pitch, tip, tilt
end

-- Rz(tip) * Rx(pitch) * Ry(yaw) * Rz(tilt): the tilt is about the gun's own barrel, the tip in the screen plane.
local function compose(yaw: number, pitch: number, tip: number, tilt: number): CFrame
	return CFrame.Angles(0, 0, math.rad(tip))
		* CFrame.Angles(math.rad(pitch), 0, 0)
		* CFrame.Angles(0, math.rad(yaw), 0)
		* CFrame.Angles(0, 0, math.rad(tilt))
end

-- The spin: a forward turn about the gun's left-right axis (the caller turns it about the trigger guard).
function InspectShow.spinTurn(degrees: number): CFrame
	return CFrame.Angles(-math.rad(degrees), 0, 0)
end

-- The gun's turn alone at `elapsed` (no life, sway or settle), the spin included: what specs measure.
function InspectShow.turn(name: string, elapsed: number): CFrame
	local p = InspectShow.Presets[name]
	local t = if elapsed == elapsed then math.clamp(elapsed, 0, p.Duration) else 0
	local yaw, pitch, tip, tilt = angles(p, t, true)
	return compose(yaw, pitch, tip, tilt) * InspectShow.spinTurn(spinAt(p, t))
end

--[[
	The first-person pose `elapsed` s in. `hip` = where the gun's centre is at the hip this frame (camera space), `scale`
	scales the key positions for the field of view (1 at Showcase.ReferenceFov), `sway` 0..1 and `swayT` s are the hold's
	sway, `pump` the shotgun.
]]
function InspectShow.sample(name: string, elapsed: number, hip: Vector3, scale: number, sway: number?, swayT: number?, pump: boolean?): Pose
	local p = InspectShow.Presets[name]
	local duration = p.Duration
	local t = if elapsed == elapsed then math.clamp(elapsed, 0, duration) else 0
	local keys, times, count = p.Keys, p.Times, #p.Keys
	local x = mono(times, count, function(i: number): number
		local c = keys[i].C
		return if c ~= nil then c.X * scale else hip.X
	end, t)
	local y = mono(times, count, function(i: number): number
		local c = keys[i].C
		return if c ~= nil then c.Y * scale else hip.Y
	end, t)
	local z = mono(times, count, function(i: number): number
		local c = keys[i].C
		return if c ~= nil then c.Z * scale else hip.Z
	end, t)
	local yaw, pitch, tip, tilt = angles(p, t, true)
	local held = math.clamp(sway or 0, 0, 1)
	if held > 0 then
		local ht = swayT or 0
		yaw += held * HOLD.SwayYaw * math.sin(ht * 1.9)
		tilt += held * HOLD.SwayTilt * math.sin(ht * 1.3 + 0.6)
		tip += held * HOLD.SwayTip * math.sin(ht * 1.1 + 1.4)
	end
	-- the settle: a small dip and nod as the gun lands in the hip hold
	local ts = t - (duration - SETTLE.Time)
	if ts > 0 then
		local u = math.min(1, ts / SETTLE.Time)
		local bump = math.sin(u * math.pi) * (1 - u)
		pitch -= SETTLE.Nod * bump
		y -= SETTLE.Dip * bump
	end
	local left = math.clamp(mono(times, count, function(i: number): number
		return keys[i].Left
	end, t), 0, 1)
	local free = Vector3.new(
		mono(times, count, function(i: number): number
			return keys[i].Free.X
		end, t),
		mono(times, count, function(i: number): number
			return keys[i].Free.Y
		end, t),
		mono(times, count, function(i: number): number
			return keys[i].Free.Z
		end, t)
	) * scale
	local leftAt = "Support"
	for _, entry in p.LeftAt do
		if t >= entry[1] then
			leftAt = entry[2]
		end
	end
	local slide = 0
	if pump == true and p.Beats.RightLook ~= nil then
		local u = (t - (p.Beats.RightLook - PUMP.Before)) / PUMP.Time
		if u > 0 and u < 1 then
			slide = PUMP.Travel * math.sin(u * math.pi)
		end
	end
	return {
		C = Vector3.new(x, y, z),
		Rotation = compose(yaw, pitch, tip, tilt),
		Spin = spinAt(p, t),
		Left = left,
		Free = free,
		LeftAt = leftAt,
		Engage = smooth(t / SHOW.Engage) * smooth((duration - t) / SHOW.Engage),
		Pump = slide,
	}
end

------------------------------------------------------------------------------------------------------------ the gun

local GUN_YAW = CFrame.Angles(0, MUZZLE_SHOT.GunYaw, 0)
local GUN_YAW_INVERSE = GUN_YAW:Inverse()

-- The gun's barrel frame in its Grip frame: the arsenal guns sit MuzzleShot.GunYaw yawed inside their models; any
-- other model points along its Grip's -Z.
function InspectShow.barrel(weaponId: string?): CFrame
	local tips = MUZZLE_SHOT.Tips :: { [string]: Vector3 }
	if weaponId == nil or tips[weaponId] == nil then
		return CFrame.identity
	end
	return GUN_YAW
end

-- The barrel line's X in the barrel frame (studs right of the Grip): the measured tip's. 0 without a tip.
function InspectShow.barrelSide(weaponId: string?): number
	local tip = if weaponId ~= nil then (MUZZLE_SHOT.Tips :: { [string]: Vector3 })[weaponId] else nil
	if tip == nil then
		return 0
	end
	return GUN_YAW_INVERSE:VectorToWorldSpace(tip).X
end

--[[
	Third person, `elapsed` s in: the chest hold's weight (0..1: in over Chest.In, out over Chest.Out), the held gun's
	turn in its Grip frame for `weaponId` (applied in the hand, as InspectMotion's Gun is) and how much the left hand is
	on the gun (0..1).
]]
function InspectShow.third(name: string, elapsed: number, weaponId: string?): (number, CFrame, number)
	local p = InspectShow.Presets[name]
	local duration = p.Duration
	local t = if elapsed == elapsed then math.clamp(elapsed, 0, duration) else 0
	if t >= duration then
		return 0, CFrame.identity, 0
	end
	local weight = smooth(t / CHEST.In) * smooth((duration - t) / CHEST.Out)
	local yaw, pitch, tip, tilt = angles(p, t, false)
	local turn = compose(yaw, pitch, tip, tilt) * InspectShow.spinTurn(spinAt(p, t))
	local barrel = InspectShow.barrel(weaponId)
	local keys, times, count = p.Keys, p.Times, #p.Keys
	local left = math.clamp(mono(times, count, function(i: number): number
		return keys[i].Left
	end, t), 0, 1)
	return weight, barrel * turn * barrel:Inverse(), left
end

InspectShow.GunYaw = MUZZLE_SHOT.GunYaw

return table.freeze(InspectShow)
