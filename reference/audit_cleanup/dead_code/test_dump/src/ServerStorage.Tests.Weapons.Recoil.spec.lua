--!strict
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
			t.expect(sights.Rise).toBeCloseTo(hip.Rise * RecoilConfig.Gun.ZoomScale, 1e-9)
			t.expect(Recoil.motionScale("Reduced")).toBe(RecoilConfig.Motion.Reduced)
			t.expect(Recoil.motionScale("Full")).toBe(1)
			t.expect(Recoil.motionScale(nil)).toBe(1) -- no such setting yet
			local reduced = Recoil.shot(profile, { Seed = 9, Motion = Recoil.motionScale("Reduced") })
			t.expect(reduced.Pitch).toBeCloseTo(hip.Pitch * RecoilConfig.Motion.Reduced, 1e-9)
			t.expect(reduced.Back).toBeCloseTo(hip.Back * RecoilConfig.Motion.Reduced, 1e-9)
			t.expect(reduced.Strength).toBeCloseTo(hip.Strength * RecoilConfig.Motion.Reduced, 1e-9)
		end)
	end)

	t.describe("the camera's kick", function()
		for _, id in GUNS do
			t.it(id .. ": one kick peaks at its profile's pitch, 1 / Omega s after the shot, and is home by itself", function()
				local profile = Recoil.get(id) :: any
				local kick = Recoil.shot(profile, { Seed = 3, Charge = 1 })
				local peak, at, yawPeak, last = single(kick, 1.2)
				local want = math.min(kick.Pitch, MAX_KICK)
				t.expect(peak).toBeGreaterThan(want * 0.985)
				t.expect(peak).toBeLessThanOrEqual(want * 1.001)
				t.expect(math.abs(at - 1 / profile.Omega)).toBeLessThan(0.012)
				t.expect(yawPeak).toBeLessThanOrEqual(math.rad(RecoilConfig.Camera.MaxYaw) + 1e-9)
				t.expect(yawPeak).toBeGreaterThan(math.abs(kick.Yaw) * 0.98)
				t.expect(last).toBeLessThan(want * 0.002) -- 1.2 s later nothing is left: nobody has to pull down
				print(string.format("[Recoil] %s: camera kick %.2f deg at %.0f ms, side %.2f deg", id, math.deg(peak), at * 1000, math.deg(yawPeak)))
			end)
		end

		t.it("holding the trigger settles on a small plateau instead of climbing, then comes all the way home", function()
			local profile = Recoil.get("InkAK") :: any
			local interval = WeaponConfig.Weapons.InkAK.FireInterval :: number
			local state = CameraEffects.newRecoil()
			local dt = 1 / RATE
			local every = math.floor(interval * RATE + 0.5)
			local second, third = 0, 0
			for index = 0, 3 * RATE - 1 do
				if index % every == 0 then
					local kick = Recoil.shot(profile, { Seed = index })
					CameraEffects.addKick(state, kick.Pitch, kick.Yaw, kick.Omega, kick.Fov)
				end
				local now = CameraEffects.stepRecoil(state, dt)
				if index >= RATE and index < 2 * RATE then
					second = math.max(second, now)
				elseif index >= 2 * RATE then
					third = math.max(third, now)
				end
			end
			local single = math.rad(profile.Pitch)
			t.expect(third).toBeCloseTo(second, single * 0.02) -- the third second is no higher than the second: a plateau
			t.expect(third).toBeGreaterThan(single * 0.8) -- the rounds do add up a little ...
			t.expect(third).toBeLessThan(single * 2.5) -- ... and stay small
			t.expect(third).toBeLessThan(MAX_KICK)
			print(string.format("[Recoil] InkAK held: plateau %.2f deg (one round %.2f)", math.deg(third), profile.Pitch))
			local left = 0
			for _ = 1, RATE / 2 do
				left = CameraEffects.stepRecoil(state, dt)
			end
			t.expect(left).toBeLessThan(single * 0.01)
			t.expect(math.abs(state.Yaw)).toBeLessThan(math.rad(0.01))
		end)

		t.it("a heavy shot's field-of-view punch is clamped and dies away", function()
			local state = CameraEffects.newRecoil()
			for _ = 1, 5 do
				local kick = Recoil.shot(Recoil.get("InkRPG") :: any, nil)
				CameraEffects.addKick(state, kick.Pitch, kick.Yaw, kick.Omega, kick.Fov)
			end
			t.expect(state.Fov).toBeLessThanOrEqual(RecoilConfig.Camera.MaxFov)
			t.expect(state.Fov).toBeGreaterThan(2)
			for _ = 1, RATE do
				CameraEffects.stepRecoil(state, 1 / RATE)
			end
			t.expect(state.Fov).toBe(0)
			local rifle = CameraEffects.newRecoil()
			local kick = Recoil.shot(Recoil.get("InkAK") :: any, nil)
			CameraEffects.addKick(rifle, kick.Pitch, kick.Yaw, kick.Omega, kick.Fov)
			t.expect(rifle.Fov).toBe(0) -- rifles do not pump the view
		end)

		t.it("the old INKWAVE units still kick as they did", function()
			local state = CameraEffects.newRecoil()
			CameraEffects.addRecoil(state, 0.012)
			local peak = 0
			for _ = 1, RATE do
				peak = math.max(peak, CameraEffects.stepRecoil(state, 1 / RATE))
			end
			local want = 0.012 * math.rad(CameraConfig.Recoil.ImpulseGain) / (CameraConfig.Recoil.Omega * math.exp(1))
			t.expect(peak).toBeCloseTo(want, want * 0.01)
			t.expect(state.Yaw).toBe(0)
			t.expect(state.Fov).toBe(0)
		end)
	end)

	t.describe("wiring", function()
		t.it("a local round asks for its kick once and hands it to the gun, the puppet, the camera and LocalRecoil", function()
			local weapon = readSource(Controllers.WeaponController)
			if weapon == nil then
				return -- Source is readable in Edit-mode runs only
			end
			t.expect(string.find(weapon, "local kick = ShotRecoil.kick(shot.WeaponId, shot.Charge, current:IsZoomed(), shot.Seed)", 1, true)).never.toBeNil()
			t.expect(string.find(weapon, 'CharacterVisualController:PlayAction(id, "Fire", if kick ~= nil then { Recoil = kick } else nil)', 1, true)).never.toBeNil()
			t.expect(string.find(weapon, "ShotRecoil.camera(CameraController, kick)", 1, true)).never.toBeNil()
			t.expect(string.find(weapon, "WeaponController.LocalRecoil:Fire(kick)", 1, true)).never.toBeNil()
			t.expect(string.find(weapon, "elseif recoil > 0 then\n\t\tCameraController:AddRecoil(recoil)", 1, true)).never.toBeNil() -- the rollback path
			local camera = readSource(Controllers.CameraController) :: string
			t.expect(string.find(camera, "function CameraController:AddRecoilKick(pitch: number, yaw: number?, omega: number?, fov: number?)", 1, true)).never.toBeNil()
			t.expect(string.find(camera, 'rawset(followInput :: any, "RecoilYaw", recoil.Yaw)', 1, true)).never.toBeNil()
			t.expect(string.find(camera, "yaw - recoil.Yaw, pitch, recoilKick, first, feel)", 1, true)).never.toBeNil()
			local visual = readSource(Controllers.CharacterVisualController) :: string
			t.expect(string.find(visual, "fpsView:OnShot(if data ~= nil then data.Recoil else nil)", 1, true)).never.toBeNil()
		end)

		t.it("ShotRecoil gives no kick for a gun without a profile, and a real one for a gun with one", function()
			local ShotRecoil = require(Controllers.WeaponController.ShotRecoil)
			t.expect(ShotRecoil.kick("SwellRoller", nil, false, 1)).toBeNil()
			t.expect(ShotRecoil.kick(nil, nil, false, nil)).toBeNil()
			local kick = ShotRecoil.kick("InkAK", nil, false, 5) :: any
			t.expect(kick).never.toBeNil()
			t.expect(kick.Pitch).toBeGreaterThan(0)
			t.expect(kick.Back).toBeGreaterThan(0)
		end)
	end)
end
