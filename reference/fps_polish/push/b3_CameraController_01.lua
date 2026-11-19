local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["CameraController"]
if stage == nil or stage.Step ~= 0 then return "CameraController: group 1 out of order (step " .. tostring(stage and stage.Step) .. ")" end
local src = stage.Source
local H = {
{ [==[		:AddRecoil(amount)                 INKWAVE units: blaster 0.012, roller flick 0.007, charger 0.005 + 0.013 * charge
		:AddShake(amount, position?)       trauma 0..1, falloff with distance from the camera when positioned]==], [==[		:AddRecoil(amount)                 INKWAVE units: blaster 0.012, roller flick 0.007, charger 0.005 + 0.013 * charge
		:AddRecoilKick(pitch, yaw?, omega?, fov?)  (2026-11-11, additive; first-person polish) a shot's kick by its peak:
		                                   radians up, radians to the right, the spring's rad/s, vertical degrees of
		                                   field-of-view punch (Shared/Weapons/Recoil; every gun, both views)
		:AddShake(amount, position?)       trauma 0..1, falloff with distance from the camera when positioned]==] },
{ [==[	Center = 0, -- (2026-11-11) SetCloseUp
}

local log = Log.new("CameraController")]==], [==[	Center = 0, -- (2026-11-11) SetCloseUp
}
-- (2026-11-11, first-person polish) the recoil's side kick for the follow rig (radians, + = right; FollowRig may ignore it)
rawset(followInput :: any, "RecoilYaw", 0)

local log = Log.new("CameraController")]==] },
{ [==[	followInput.RecoilKick = recoilKick
	followInput.BoomDelta = sumBoomModifiers()]==], [==[	followInput.RecoilKick = recoilKick
	rawset(followInput :: any, "RecoilYaw", recoil.Yaw) -- (2026-11-11, first-person polish) the side kick, + = right
	followInput.BoomDelta = sumBoomModifiers()]==] },
{ [==[	local widen, narrow = externalKicks()
	fovKick = MathUtil.damp(fovKick, output.AutoKick + widen, FOV.KickSmoothing, dt)
	zoom = MathUtil.damp(zoom, narrow, FOV.ZoomSmoothing, dt)]==], [==[	local widen, narrow = externalKicks()
	-- (2026-11-11, first-person polish) in first person the swim's wider view holds across a gap between two patches of ink
	local autoKick = if firstPerson.Blend > 0 then FirstPerson.swimKick(firstPerson, dt, profile, output.AutoKick) else output.AutoKick
	fovKick = MathUtil.damp(fovKick, autoKick + widen, FOV.KickSmoothing, dt)
	zoom = MathUtil.damp(zoom, narrow, FOV.ZoomSmoothing, dt)]==] },
{ [==[	-- (2026-11-03, squid first person) the eye at the form's height (a squid's is low), no head bob for a squid
	local eye = FirstPerson.stepEye(firstPerson, dt, root.Position, feet, velocity, yaw, cast, FirstPerson.eyeHeight(profile))
	local feel = FirstPerson.stepFeel(firstPerson, dt, velocity, yaw, lastGrounded and FirstPerson.steps(profile)) -- (2026-10-10) lean + head bob
	return FirstPerson.compose(output.CFrame, eye, yaw, pitch, recoilKick, first, feel), output.Pivot
end]==], [==[	-- (2026-11-03, squid first person) the eye at the form's height (a squid's is low), no head bob for a squid
	-- (2026-11-11, first-person polish) stepHeight: a squid crossing patches of ink keeps a steady eye (it was
	-- eyeHeight(profile): a 0.7-stud pop at every gap); the recoil's side kick turns the view with its pitch kick
	local eye = FirstPerson.stepEye(firstPerson, dt, root.Position, feet, velocity, yaw, cast, FirstPerson.stepHeight(firstPerson, dt, profile))
	local feel = FirstPerson.stepFeel(firstPerson, dt, velocity, yaw, lastGrounded and FirstPerson.steps(profile)) -- (2026-10-10) lean + head bob
	return FirstPerson.compose(output.CFrame, eye, yaw - recoil.Yaw, pitch, recoilKick, first, feel), output.Pivot
end]==] },
{ [==[		+ (fovKick - zoom) * FOV.KickToVertical
	local activeBlend = blend]==], [==[		+ (fovKick - zoom) * FOV.KickToVertical
		+ recoil.Fov -- (2026-11-11, first-person polish) a heavy shot's punch (vertical degrees, already eased by stepRecoil)
	local activeBlend = blend]==] },
{ [==[

function CameraController:AddShake(amount: number, position: Vector3?)]==], [==[

-- (2026-11-11, additive; first-person polish: "Adding recoil to all the weapons") A shot's kick by its peak: `pitch`
-- radians up and `yaw` radians to the right (what one kick reaches from rest), `omega` the gun's spring (rad/s; nil =
-- CameraConfig.Recoil.Omega), `fov` vertical degrees of punch. It eases back by itself and the aim ray follows it, in
-- first and third person alike (Shared/Weapons/Recoil.shot gives the numbers; WeaponController.ShotRecoil calls this).
function CameraController:AddRecoilKick(pitch: number, yaw: number?, omega: number?, fov: number?)
	checkFinite(pitch, "AddRecoilKick", "pitch")
	if yaw ~= nil then
		checkFinite(yaw, "AddRecoilKick", "yaw")
	end
	if omega ~= nil then
		checkFinite(omega, "AddRecoilKick", "omega")
	end
	if fov ~= nil then
		checkFinite(fov, "AddRecoilKick", "fov")
	end
	CameraEffects.addKick(recoil, pitch, yaw, omega, fov)
end

function CameraController:AddShake(amount: number, position: Vector3?)]==] },
{ [==[		Eye = if firstPerson.Blend > 0 then firstPerson.Eye else nil,
		Trauma = shake.Trauma,]==], [==[		Eye = if firstPerson.Blend > 0 then firstPerson.Eye else nil,
		-- (2026-11-11, first-person polish) the recoil's kick (radians: up, right; vertical degrees of punch) and the
		-- eye's height above the feet (stepHeight)
		RecoilPitch = recoil.Kick,
		RecoilYaw = recoil.Yaw,
		RecoilFov = recoil.Fov,
		EyeHeight = firstPerson.Height,
		Trauma = shake.Trauma,]==] },
}
for i, pair in H do
	local a, z = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], z + 1, true) then return "CameraController: group 1 hunk " .. i .. " not found once" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, z + 1)
end
if #src ~= 56915 or sum(src) ~= 655968798 then return "CameraController: group 1 MISMATCH " .. #src .. " " .. sum(src) end
stage.Source, stage.Step = src, 1
return "CameraController: group 1 of 1 ok " .. #src
