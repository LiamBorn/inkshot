local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "RecoilConfig"
if 0 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 0 then return "RecoilConfig: piece 0 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[--!strict
--[[
	RecoilConfig — every gun's recoil (2026-11-11, first-person polish; the user: "Adding recoil to all the weapons",
	taking Roblox RIVALS as the reference; reference/fps_polish/REVIEW.md §4, CHANGES.md).

	Before this, only the shotgun, the sniper and the RPG kicked the camera (WeaponConfig.<gun>.Recoil, INKWAVE units:
	0.014 / 0.005 + 0.013 x charge / 0.03) and nothing kicked the gun in the hands beyond the template's one Shoot
	animation, the same for every long gun. Now every gun has a PROFILE here and a local shot does three things with
	one kick (Shared/Weapons/Recoil.shot):
	  * the CAMERA kicks up `Pitch` degrees and `Yaw` degrees to a random side on a critically damped spring
	    (CameraController:AddRecoilKick -> CameraEffects), eased back by itself: no climb builds up, nobody has to pull
	    down. The aim ray is the rendered camera's, in first AND third person, so both views shoot the same;
	  * the GUN in the hands punches back `Back` studs and its muzzle rises `Rise` degrees, with a random `Side` turn
	    and `Roll`, on its own spring (CharacterVisualController/ViewFeel);
	  * the third-person body reads `Strength`, `Back` and `Rise` (the third-person polish build's PuppetAnimator).
	Measured in the RIVALS clip (reference/fps_polish/REVIEW.md §2): no climb at all, 0.1-0.2 degrees of camera jitter
	per rifle round, the gun pushed straight back about a third of a stud and home 73-87 % one frame after the last
	round. These numbers are a little stronger than that on purpose (an ink gun should feel like it spits), and all of
	them are taste: `Strength` scales every gun at once.

	Units: degrees, studs, rad/s. A profile:
	  Strength       0..1: how heavy the gun's kick is (the third-person body scales from this alone)
	  Pitch, Yaw     camera: the peak of ONE shot from rest (degrees up; degrees to a random side)
	  PitchPerCharge + per unit of charge (the sniper)
	  Omega          camera spring (rad/s): the kick peaks 1 / Omega s after the shot, home after about 6 / Omega
	  Fov            camera: a field-of-view punch (vertical degrees, wider), eased back at Camera.FovReturn
	  Shake          camera: trauma added (0..1, CameraController:AddShake; the CAMERA SHAKE setting scales it)
	  Back, Rise     gun: studs toward the eye, degrees of muzzle rise (+ BackPerCharge / RisePerCharge)
	  Side, Roll     gun: degrees to a random side / of random roll
	  Up             gun: studs it jumps up
	  GunOmega, GunZeta   gun spring: stiffness (rad/s) and damping (1 = no bounce, lower = a bounce forward)

	Switches: `Enabled` (false = exactly the behaviour before this build: WeaponConfig's Recoil numbers through
	CameraController:AddRecoil, no gun kick) and `Strength`. Live: the attributes `Enabled` (boolean) and `Strength`
	(number) on this module override them (Shared/Weapons/Recoil reads them per shot).
	Owner: first-person polish build (2026-11-11).
]]

local RecoilConfig = {
	Enabled = true,
	Strength = 1, -- every gun's camera and gun kick x this

	-- the camera's share
	Camera = {
		MaxVelocity = 230, -- degrees/s: the fastest the kick spring may be driven (rapid fire cannot run away)
		MaxYaw = 1.2, -- degrees: the side kick's clamp (the pitch keeps CameraConfig.Recoil.MinKick / MaxKick)
		MaxFov = 3, -- vertical degrees: the punch's clamp
		FovReturn = 14, -- 1/s: the field-of-view punch dies away
		ZoomScale = 0.7, -- aiming down sights: the camera's kick x this
		-- A share of each kick's pitch that STAYS in the aim (CameraController:AddLook), so the player has to pull
		-- down: 0 = none (the default and the RIVALS way: the clip shows no climb). Taste and balance: try 0.25.
		Climb = 0,
	},

	-- the gun's share (first person)
	Gun = {
		ZoomScale = 0.55, -- aiming down sights: the gun's kick x this (the sights stay readable)
		MaxBack = 0.7, -- studs: the most the gun may sit back however fast it fires
		MaxRise = 16, -- degrees
	},

	-- the VIEW MOTION setting's factor on every kick (and on ViewFeel's sway / bob / landing): one number for both views
	Motion = { Full = 1, Reduced = 0.4 },

	Weapons = {
		-- 10 rounds a second: small, quick kicks that pile up to about 0.36 degrees while the trigger is held
		InkAK = {
			Strength = 0.3,
			Pitch = 0.32, Yaw = 0.12, Omega = 24, Fov = 0, Shake = 0,
			Back = 0.10, Rise = 1.2, Side = 0.5, Roll = 1.2, Up = 0, GunOmega = 40, GunZeta = 0.9,
		},
		-- three rounds 0.07 s apart: one short climb per burst, then all the way home in the 0.3 s gap
		InkBurstRifle = {
			Strength = 0.32,
			Pitch = 0.36, Yaw = 0.10, Omega = 26, Fov = 0, Shake = 0,
			Back = 0.12, Rise = 1.4, Side = 0.4, Roll = 1.0, Up = 0, GunOmega = 44, GunZeta = 0.9,
		},
		-- one round per press: a sharp flick (the template's own Shoot already flips the pistol 27 degrees)
		InkPistol = {
			Strength = 0.38,
			Pitch = 0.55, Yaw = 0.16, Omega = 26, Fov = 0, Shake = 0,
			Back = 0.06, Rise = 2.0, Side = 0.8, Roll = 1.5, Up = 0, GunOmega = 36, GunZeta = 0.8,
		},
		-- the pump: a heavy shove with a little bounce (was 0.74 degrees of camera kick)
		InkShotgun = {
			Strength = 0.8,
			Pitch = 1.25, Yaw = 0.30, Omega = 16, Fov = 1.4, Shake = 0.10,
			Back = 0.42, Rise = 7.5, Side = 1.2, Roll = 3.0, Up = 0.05, GunOmega = 20, GunZeta = 0.62,
		},
		-- by charge: a tap 0.40 degrees, a full charge 1.35 (was 0.26 .. 0.95)
		InkSniper = {
			Strength = 0.55, StrengthPerCharge = 0.35,
			Pitch = 0.40, PitchPerCharge = 0.95, Yaw = 0.10, Omega = 15, Fov = 0.6, FovPerCharge = 1.2, Shake = 0.04, ShakePerCharge = 0.08,
			Back = 0.26, BackPerCharge = 0.26, Rise = 3.5, RisePerCharge = 4.5, Side = 0.5, Roll = 2.0, Up = 0.04, GunOmega = 17, GunZeta = 0.7,
		},
		-- the rocket: the biggest kick in the game, slow to come home (was 1.58 degrees)
		InkRPG = {
			Strength = 1,
			Pitch = 1.75, Yaw = 0.35, Omega = 13, Fov = 2.2, Shake = 0.16,
			Back = 0.55, Rise = 9.0, Side = 1.0, Roll = 4.0, Up = 0.08, GunOmega = 15, GunZeta = 0.6,
		},
	},
}

return table.freeze(RecoilConfig)
]==]
if #piece ~= 5999 or sum(piece) ~= 551276742 then return "RecoilConfig: piece 0 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
local src = table.concat(parts)
if #src ~= 5999 or sum(src) ~= 551276742 then return "RecoilConfig: WHOLE mismatch " .. #src .. " " .. sum(src) end
local fn, problem = loadstring(src)
if not fn then return "RecoilConfig: compile error: " .. tostring(problem) end
local parent = game.ReplicatedStorage.Shared.Config
local existing = parent:FindFirstChild("RecoilConfig")
if existing ~= nil then
	if not existing:IsA("ModuleScript") then return "RecoilConfig: a " .. existing.ClassName .. " is in the way" end
	game:GetService("ScriptEditorService"):UpdateSourceAsync(existing, function() return src end)
else
	existing = Instance.new("ModuleScript")
	existing.Name = "RecoilConfig"
	existing.Source = src
	existing.Parent = parent
end
_G.FPP[key] = nil
return "RecoilConfig: written " .. #existing.Source .. " " .. sum(existing.Source)
