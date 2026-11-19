--!strict
--[[
	ShotRecoil — a local round's recoil (2026-11-11, first-person polish; the user: "Adding recoil to all the weapons";
	reference/fps_polish/CHANGES.md). WeaponController.handleShot asks kick() once per round and hands the SAME kick to
	the first-person gun and the puppet (CharacterVisualController PlayAction "Fire" { Recoil = kick }), to the camera
	(camera()) and to WeaponController.LocalRecoil. Numbers: Shared/Config/RecoilConfig, maths: Shared/Weapons/Recoil.
	A child module because WeaponController's main chunk is at Luau's register limit.

		ShotRecoil.kick(weaponId, charge?, zoomed, seed?)  the kick, or nil: recoil profiles are off (RecoilConfig.Enabled
		                                                   or its attribute) or the gun has none: the caller keeps
		                                                   WeaponConfig's Recoil through CameraController:AddRecoil
		ShotRecoil.camera(cameraController, kick)          the camera's share: the pitch / side kick on its spring, the
		                                                   field-of-view punch, the shake, and RecoilConfig.Camera.Climb
	Owner: first-person polish build (2026-11-11).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Recoil = require(ReplicatedStorage.Shared.Weapons.Recoil)

local ShotRecoil = {}

local context: Recoil.Context = { Charge = nil, Zoomed = false, Seed = nil, Motion = 1 }

-- The VIEW MOTION setting's factor (CharacterVisualController/ViewMotion: the same number the first-person gun uses).
local function motion(): number
	local ok, value = pcall(function(): number
		return (require(script.Parent.Parent.CharacterVisualController.ViewMotion) :: any).scale()
	end)
	return if ok and type(value) == "number" then value else 1
end

function ShotRecoil.kick(weaponId: string?, charge: number?, zoomed: boolean, seed: number?): Recoil.Kick?
	if not Recoil.enabled() then
		return nil
	end
	local profile = Recoil.get(weaponId)
	if profile == nil then
		return nil
	end
	context.Charge = charge
	context.Zoomed = zoomed
	context.Seed = seed
	context.Motion = motion()
	return Recoil.shot(profile, context)
end

function ShotRecoil.camera(cameraController: any, kick: Recoil.Kick)
	cameraController:AddRecoilKick(kick.Pitch, kick.Yaw, kick.Omega, kick.Fov)
	if kick.Shake > 0 then
		cameraController:AddShake(kick.Shake)
	end
	-- off by default: a share of the kick that stays in the aim, so the player pulls down (RecoilConfig.Camera.Climb)
	local climb = Recoil.Config.Camera.Climb
	if type(climb) == "number" and climb > 0 then
		cameraController:AddLook(0, kick.Pitch * climb)
	end
end

return table.freeze(ShotRecoil)
