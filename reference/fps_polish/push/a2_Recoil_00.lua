local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "Recoil"
if 0 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 0 then return "Recoil: piece 0 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[--!strict
--[[
	Recoil — one shot's kick from a gun's recoil profile, pure (2026-11-11, first-person polish; the user: "Adding
	recoil to all the weapons"; numbers: Shared/Config/RecoilConfig, record: reference/fps_polish/CHANGES.md).

	Both views and every viewer read the SAME numbers through this module:
	  * WeaponController (ShotRecoil) calls shot() once per local round and hands the kick to the camera
	    (CameraController:AddRecoilKick), to the first-person gun (CharacterVisualController PlayAction "Fire"
	    { Recoil = kick } -> FpsViewModel.OnShot -> ViewFeel) and to anyone listening (WeaponController.LocalRecoil);
	  * the third-person body (PuppetAnimator "Fire") reads data.Recoil for local shots and calls
	    Recoil.shot(Recoil.get(weaponId), nil) for remote players and bots.

		Recoil.enabled()                   the switch (RecoilConfig.Enabled, or the config module's attribute Enabled)
		Recoil.strength()                  the global multiplier (RecoilConfig.Strength, or the attribute Strength)
		Recoil.get(weaponId)               the gun's profile, nil for a gun without one (it keeps WeaponConfig's Recoil)
		Recoil.shot(profile, ctx?)         the kick of one round. ctx = { Charge 0..1?, Zoomed?, Seed?, Motion? }; nil = a
		                                   plain hip shot with no side kick (cheap: one table)
		Recoil.motionScale(setting)        the VIEW MOTION setting's factor: "Reduced" = RecoilConfig.Motion.Reduced, else 1

	A Kick (radians, studs):
		Pitch (camera, up +), Yaw (camera, right +), Omega (camera spring rad/s), Fov (vertical degrees wider), Shake
		(trauma), Strength (0..1: how heavy the gun is; the body's kick), Back / Up (studs), Rise (muzzle up), Side
		(right +), Roll (clockwise seen from behind +), GunOmega, GunZeta (the gun's spring).
	Owner: first-person polish build (2026-11-11).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CONFIG_SCRIPT = ReplicatedStorage.Shared.Config.RecoilConfig
local RecoilConfig = require(CONFIG_SCRIPT) :: any

export type Profile = {
	Strength: number,
	StrengthPerCharge: number?,
	Pitch: number,
	PitchPerCharge: number?,
	Yaw: number,
	Omega: number,
	Fov: number,
	FovPerCharge: number?,
	Shake: number,
	ShakePerCharge: number?,
	Back: number,
	BackPerCharge: number?,
	Rise: number,
	RisePerCharge: number?,
	Side: number,
	Roll: number,
	Up: number,
	GunOmega: number,
	GunZeta: number,
}

export type Context = {
	Charge: number?, -- 0..1 (the sniper)
	Zoomed: boolean?, -- aiming down sights
	Seed: number?, -- the shot's cosmetic seed: picks the side kick, the same on every replay of the shot
	Motion: number?, -- the VIEW MOTION factor (motionScale); nil = 1
}

export type Kick = {
	Pitch: number,
	Yaw: number,
	Omega: number,
	Fov: number,
	Shake: number,
	Strength: number,
	Back: number,
	Up: number,
	Rise: number,
	Side: number,
	Roll: number,
	GunOmega: number,
	GunZeta: number,
}

local Recoil = {}

Recoil.Config = RecoilConfig

local function attribute(name: string): any
	local ok, value = pcall(function(): any
		return CONFIG_SCRIPT:GetAttribute(name)
	end)
	return if ok then value else nil
end

function Recoil.enabled(): boolean
	local live = attribute("Enabled")
	if type(live) == "boolean" then
		return live
	end
	return RecoilConfig.Enabled == true
end

function Recoil.strength(): number
	local live = attribute("Strength")
	local value = if type(live) == "number" then live else RecoilConfig.Strength
	if type(value) ~= "number" or value ~= value then
		return 1
	end
	return math.clamp(value, 0, 3)
end

function Recoil.get(weaponId: string?): Profile?
	if type(weaponId) ~= "string" then
		return nil
	end
	return RecoilConfig.Weapons[weaponId]
end

-- The VIEW MOTION setting's factor ("Full" | "Reduced"; anything else, or no such setting yet = full).
function Recoil.motionScale(setting: any): number
	if setting == "Reduced" then
		return RecoilConfig.Motion.Reduced
	end
	return RecoilConfig.Motion.Full
end

-- -1 .. 1 from a shot's seed, the same every time for the same (seed, salt). Never near 0: a side kick that
-- happens to be tiny reads as no kick, so the size stays between 0.45 and 1.
local function side(seed: number, salt: number): number
	local x = math.sin((seed % 65536) * 12.9898 + salt * 78.233) * 43758.5453
	local unit = (x - math.floor(x)) * 2 - 1
	local size = 0.45 + 0.55 * math.abs(unit)
	return if unit < 0 then -size else size
end

local function withCharge(base: number, perCharge: number?, charge: number): number
	return base + (perCharge or 0) * charge
end

function Recoil.shot(profile: Profile, ctx: Context?): Kick
	local charge, zoomed, seed, motion = 0, false, nil :: number?, 1
	if ctx ~= nil then
		local c = ctx.Charge
		if type(c) == "number" and c == c then
			charge = math.clamp(c, 0, 1)
		end
		zoomed = ctx.Zoomed == true
		local s = ctx.Seed
		if type(s) == "number" and s == s then
			seed = s
		end
		local m = ctx.Motion
		if type(m) == "number" and m == m then
			motion = math.clamp(m, 0, 1)
		end
	end
	local all = Recoil.strength() * motion
	local camera = all * (if zoomed then RecoilConfig.Camera.ZoomScale else 1)
	local gun = all * (if zoomed then RecoilConfig.Gun.ZoomScale else 1)
	local yawSide, gunSide, gunRoll = 0, 0, 0
	if seed ~= nil then
		yawSide, gunSide, gunRoll = side(seed, 1), side(seed, 2), side(seed, 3)
	end
	return {
		Pitch = math.rad(withCharge(profile.Pitch, profile.PitchPerCharge, charge)) * camera,
		Yaw = math.rad(profile.Yaw) * yawSide * camera,
		Omega = profile.Omega,
		Fov = withCharge(profile.Fov, profile.FovPerCharge, charge) * camera,
		Shake = withCharge(profile.Shake, profile.ShakePerCharge, charge) * camera,
		Strength = math.clamp(withCharge(profile.Strength, profile.StrengthPerCharge, charge) * all, 0, 1),
		Back = withCharge(profile.Back, profile.BackPerCharge, charge) * gun,
		Up = profile.Up * gun,
		Rise = math.rad(withCharge(profile.Rise, profile.RisePerCharge, charge)) * gun,
		Side = math.rad(profile.Side) * gunSide * gun,
		Roll = math.rad(profile.Roll) * gunRoll * gun,
		GunOmega = profile.GunOmega,
		GunZeta = profile.GunZeta,
	}
end

return table.freeze(Recoil)
]==]
if #piece ~= 6152 or sum(piece) ~= 425915441 then return "Recoil: piece 0 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
local src = table.concat(parts)
if #src ~= 6152 or sum(src) ~= 425915441 then return "Recoil: WHOLE mismatch " .. #src .. " " .. sum(src) end
local fn, problem = loadstring(src)
if not fn then return "Recoil: compile error: " .. tostring(problem) end
local parent = game.ReplicatedStorage.Shared.Weapons
local existing = parent:FindFirstChild("Recoil")
if existing ~= nil then
	if not existing:IsA("ModuleScript") then return "Recoil: a " .. existing.ClassName .. " is in the way" end
	game:GetService("ScriptEditorService"):UpdateSourceAsync(existing, function() return src end)
else
	existing = Instance.new("ModuleScript")
	existing.Name = "Recoil"
	existing.Source = src
	existing.Parent = parent
end
_G.FPP[key] = nil
return "Recoil: written " .. #existing.Source .. " " .. sum(existing.Source)
