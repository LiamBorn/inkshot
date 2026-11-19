local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["CameraEffects"]
if stage == nil or stage.Step ~= 0 then return "CameraEffects: group 1 out of order (step " .. tostring(stage and stage.Step) .. ")" end
local src = stage.Source
local H = {
{ [==[	Owner: Chat 02 (private helper of CameraController).
]]]==], [==[	Owner: Chat 02 (private helper of CameraController).
	(2026-11-11, first-person polish: "Adding recoil to all the weapons"; reference/fps_polish/CHANGES.md) addKick: a
	shot's kick given as the PEAK it reaches from rest (radians up, radians to the right), on the same critically
	damped spring with the gun's own stiffness (Shared/Config/RecoilConfig per gun), plus a side (yaw) spring and a
	field-of-view punch that dies away. stepRecoil still returns the pitch kick; the yaw is state.Yaw and the punch
	state.Fov. addRecoil (INKWAVE units) is unchanged and still used by guns without a recoil profile.
]]]==] },
{ [==[local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CameraMath = require(script.Parent.CameraMath)]==], [==[local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local RecoilConfig = require(ReplicatedStorage.Shared.Config.RecoilConfig) -- (2026-11-11, first-person polish)
local CameraMath = require(script.Parent.CameraMath)]==] },
{ [==[	Velocity: number, -- radians/s
}]==], [==[	Velocity: number, -- radians/s
	-- (2026-11-11, first-person polish) the side kick (radians, + = the view turns right), the kick spring's stiffness
	-- (nil = CameraConfig.Recoil.Omega) and the field-of-view punch (vertical degrees)
	Yaw: number,
	YawVelocity: number,
	Omega: number?,
	Fov: number,
}]==] },
{ [==[local SHAKE = CameraConfig.Shake
]==], [==[local SHAKE = CameraConfig.Shake
local KICK = (RecoilConfig :: any).Camera -- (2026-11-11, first-person polish)
local E = math.exp(1)
]==] },
{ [==[function CameraEffects.newRecoil(): RecoilState
	return { Kick = 0, Velocity = 0 }
end]==], [==[function CameraEffects.newRecoil(): RecoilState
	return { Kick = 0, Velocity = 0, Yaw = 0, YawVelocity = 0, Omega = nil, Fov = 0 }
end]==] },
{ [==[function CameraEffects.addRecoil(state: RecoilState, amount: number)
	state.Velocity = math.min(state.Velocity + amount * math.rad(RECOIL.ImpulseGain), math.rad(RECOIL.MaxVelocity))
end]==], [==[function CameraEffects.addRecoil(state: RecoilState, amount: number)
	state.Omega = nil -- INKWAVE units ride the default spring
	state.Velocity = math.min(state.Velocity + amount * math.rad(RECOIL.ImpulseGain), math.rad(RECOIL.MaxVelocity))
end

--[[
	(2026-11-11, first-person polish) A shot's kick by its peak: `pitch` radians up and `yaw` radians to the right are
	what ONE kick reaches from rest (a critically damped spring kicked at v peaks at v / (omega e), 1 / omega s later);
	`omega` = the gun's spring (nil = CameraConfig.Recoil.Omega); `fov` = vertical degrees of punch. Rapid fire adds up
	but cannot run away (RecoilConfig.Camera.MaxVelocity) and the rendered kick stays clamped.
]]
function CameraEffects.addKick(state: RecoilState, pitch: number, yaw: number?, omega: number?, fov: number?)
	local w = if omega ~= nil and omega > 0 then omega else RECOIL.Omega
	local limit = math.rad(KICK.MaxVelocity)
	state.Omega = w
	state.Velocity = math.clamp(state.Velocity + pitch * w * E, -limit, limit)
	if yaw ~= nil and yaw ~= 0 then
		state.YawVelocity = math.clamp(state.YawVelocity + yaw * w * E, -limit, limit)
	end
	if fov ~= nil and fov > 0 then
		state.Fov = math.min(state.Fov + fov, KICK.MaxFov)
	end
end]==] },
{ [==[function CameraEffects.stepRecoil(state: RecoilState, dt: number): number
	state.Kick, state.Velocity = Spring.step(state.Kick, state.Velocity, 0, RECOIL.Omega, dt)
	return MathUtil.clamp(state.Kick, math.rad(RECOIL.MinKick), math.rad(RECOIL.MaxKick))]==], [==[function CameraEffects.stepRecoil(state: RecoilState, dt: number): number
	local omega = state.Omega or RECOIL.Omega
	state.Kick, state.Velocity = Spring.step(state.Kick, state.Velocity, 0, omega, dt)
	-- (2026-11-11, first-person polish) the side kick and the field-of-view punch
	if state.Yaw ~= 0 or state.YawVelocity ~= 0 then
		local limit = math.rad(KICK.MaxYaw)
		local side, velocity = Spring.step(state.Yaw, state.YawVelocity, 0, omega, dt)
		if math.abs(side) < 1e-6 and math.abs(velocity) < 1e-5 then
			side, velocity = 0, 0
		end
		state.Yaw, state.YawVelocity = MathUtil.clamp(side, -limit, limit), velocity
	end
	if state.Fov ~= 0 and dt > 0 then
		local punch = state.Fov * math.exp(-KICK.FovReturn * dt)
		state.Fov = if punch < 0.005 then 0 else punch
	end
	return MathUtil.clamp(state.Kick, math.rad(RECOIL.MinKick), math.rad(RECOIL.MaxKick))]==] },
}
for i, pair in H do
	local a, z = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], z + 1, true) then return "CameraEffects: group 1 hunk " .. i .. " not found once" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, z + 1)
end
if #src ~= 6747 or sum(src) ~= 967700885 then return "CameraEffects: group 1 MISMATCH " .. #src .. " " .. sum(src) end
stage.Source, stage.Step = src, 1
return "CameraEffects: group 1 of 1 ok " .. #src
