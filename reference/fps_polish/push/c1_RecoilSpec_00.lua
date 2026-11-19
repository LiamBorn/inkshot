local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "Recoil.spec"
if 0 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 0 then return "Recoil.spec: piece 0 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[--!strict
--[[
	Weapons/Recoil (2026-11-11, first-person polish; reference/fps_polish/CHANGES.md; the user: "Adding recoil to all the
	weapons"), Edit mode:
	* every gun a player can pick has a recoil profile with every number (Shared/Config/RecoilConfig);
	* one round's kick is the profile in radians, the same for every viewer (Shared/Weapons/Recoil.shot): a plain shot
	  has no side kick, a seeded one is the same each time, a heavier gun kicks harder, the sights and the VIEW MOTION
	  setting scale it;
	* the camera's kick (CameraController/CameraEffects.addKick) peaks where the profile says, a held trigger settles on
	  a small plateau instead of climbing, and the view is home by itself after the last round;
	* the old INKWAVE units (addRecoil) still behave as they did, and the wiring is in place.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local Recoil = require(ReplicatedStorage.Shared.Weapons.Recoil)
local RecoilConfig = require(ReplicatedStorage.Shared.Config.RecoilConfig) :: any
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local CameraEffects = require(Controllers.CameraController.CameraEffects)

local GUNS = { "InkAK", "InkBurstRifle", "InkPistol", "InkShotgun", "InkSniper", "InkRPG" }
local FIELDS = { "Strength", "Pitch", "Yaw", "Omega", "Fov", "Shake", "Back", "Rise", "Side", "Roll", "Up", "GunOmega", "GunZeta" }
local RATE = 240
local MAX_KICK = math.rad(CameraConfig.Recoil.MaxKick)

local function readSource(instance: Instance): string?
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

-- One kick from rest, stepped at RATE for `seconds`: the peak (radians), when it came (s) and what is left at the end.
local function single(kick: Recoil.Kick, seconds: number): (number, number, number, number)
	local state = CameraEffects.newRecoil()
	CameraEffects.addKick(state, kick.Pitch, kick.Yaw, kick.Omega, kick.Fov)
	local peak, at, yawPeak, last = 0, 0, 0, 0
	for index = 1, math.floor(seconds * RATE) do
		last = CameraEffects.stepRecoil(state, 1 / RATE)
		if last > peak then
			peak, at = last, index / RATE
		end
		yawPeak = math.max(yawPeak, math.abs(state.Yaw))
	end
	return peak, at, yawPeak, last
end

return function(t: TestKit.Context)
	t.describe("profiles", function()
		t.it("every gun a player can pick has a profile with every number; retired guns keep WeaponConfig's Recoil", function()
			local picked = 0
			for id, definition in WeaponConfig.Weapons do
				local profile = Recoil.get(id) :: any
				if definition.Retired == true then
					t.expect(profile).toBeNil()
					continue
				end
				picked += 1
				t.expect(profile).never.toBeNil()
				for _, field in FIELDS do
					local value = profile[field]
					t.expect(type(value)).toBe("number")
					t.expect(value == value and value >= 0 and value < 1000).toBe(true)
				end
				t.expect(profile.Strength).toBeLessThanOrEqual(1)
				t.expect(profile.Pitch).toBeGreaterThan(0.2) -- every gun really kicks the view ...
				t.expect(profile.Pitch + (profile.PitchPerCharge or 0)).toBeLessThanOrEqual(CameraConfig.Recoil.MaxKick) -- ... inside the clamp
				t.expect(profile.Back).toBeGreaterThan(0.03)
				t.expect(profile.Omega).toBeGreaterThan(8)
				t.expect(profile.GunOmega).toBeGreaterThan(8)
				t.expect(profile.GunZeta).toBeGreaterThan(0.4)
				t.expect(profile.GunZeta).toBeLessThanOrEqual(1)
			end
			t.expect(picked).toBe(#GUNS)
			for _, id in GUNS do
				t.expect(Recoil.get(id)).never.toBeNil()
			end
			t.expect(Recoil.get(nil)).toBeNil()
			t.expect(Recoil.get("InkGrenade")).toBeNil()
			t.expect(RecoilConfig.Enabled).toBe(true)
			t.expect(RecoilConfig.Camera.Climb).toBe(0) -- no climb unless the owner turns it on
		end)

		t.it("a heavier gun kicks harder: rifles < pistol < shotgun < rocket, and the sniper by its charge", function()
			local function pitch(id: string, charge: number?): number
				return Recoil.shot(Recoil.get(id) :: any, { Charge = charge }).Pitch
			end
			t.expect(pitch("InkAK")).toBeLessThan(pitch("InkPistol"))
			t.expect(pitch("InkBurstRifle")).toBeLessThan(pitch("InkPistol"))
			t.expect(pitch("InkPistol")).toBeLessThan(pitch("InkShotgun"))
			t.expect(pitch("InkShotgun")).toBeLessThan(pitch("InkRPG"))
			t.expect(pitch("InkSniper", 0)).toBeLessThan(pitch("InkSniper", 0.5))
			t.expect(pitch("InkSniper", 0.5)).toBeLessThan(pitch("InkSniper", 1))
			t.expect(pitch("InkSniper", 7)).toBe(pitch("InkSniper", 1)) -- the charge is clamped
			local strength = function(id: string): number
				return Recoil.shot(Recoil.get(id) :: any, nil).Strength
			end
			t.expect(strength("InkAK")).toBeLessThan(strength("InkShotgun"))
			t.expect(strength("InkShotgun")).toBeLessThan(strength("InkRPG"))
			t.expect(strength("InkRPG")).toBeLessThanOrEqual(1)
		end)
	end)

	t.describe("one round's kick", function()
		t.it("is the profile in radians; a plain shot has no side kick; a seeded one is the same every time", function()
			for _, id in GUNS do
				local profile = Recoil.get(id) :: any
				local plain = Recoil.shot(profile, nil)
				t.expect(plain.Pitch).toBeCloseTo(math.rad(profile.Pitch), 1e-9)
				t.expect(plain.Rise).toBeCloseTo(math.rad(profile.Rise), 1e-9)
				t.expect(plain.Back).toBeCloseTo(profile.Back, 1e-9)
				t.expect(plain.Yaw).toBe(0)
				t.expect(plain.Side).toBe(0)
				t.expect(plain.Roll).toBe(0)
				t.expect(plain.Omega).toBe(profile.Omega)
				t.expect(plain.GunOmega).toBe(profile.GunOmega)
				local a = Recoil.shot(profile, { Seed = 4711 })
				local b = Recoil.shot(profile, { Seed = 4711 })
				t.expect(a.Yaw).toBe(b.Yaw)
				t.expect(a.Side).toBe(b.Side)
				t.expect(a.Roll).toBe(b.Roll)
				-- to one side or the other, never more than the profile and never so small it reads as nothing
				local left, right = 0, 0
				for seed = 1, 200 do
					local kick = Recoil.shot(profile, { Seed = seed })
					local share = math.abs(kick.Yaw) / math.rad(profile.Yaw)
					t.expect(share).toBeGreaterThanOrEqual(0.45 - 1e-6)
					t.expect(share).toBeLessThanOrEqual(1 + 1e-6)
					if kick.Yaw < 0 then
						left += 1
					else
						right += 1
					end
				end
				t.expect(left).toBeGreaterThan(60)
				t.expect(right).toBeGreaterThan(60)
			end
		end)

		t.it("aiming down sights and the VIEW MOTION setting scale it", function()
			local profile = Recoil.get("InkShotgun") :: any
			local hip = Recoil.shot(profile, { Seed = 9 })
			local sights = Recoil.shot(profile, { Seed = 9, Zoomed = true })
			t.expect(sights.Pitch).toBeCloseTo(hip.Pitch * RecoilConfig.Camera.ZoomScale, 1e-9)
			t.expect(sights.Back).toBeCloseTo(hip.Back * RecoilConfig.Gun.ZoomScale, 1e-9)
]==]
if #piece ~= 6996 or sum(piece) ~= 2304829545 then return "Recoil.spec: piece 0 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
return "Recoil.spec: piece 0 ok (" .. #parts .. " of 2)"
