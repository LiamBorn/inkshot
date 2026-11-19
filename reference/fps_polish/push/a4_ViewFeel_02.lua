local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "ViewFeel"
if 2 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 2 then return "ViewFeel: piece 2 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[	end

	-- the body's inertia: a lag behind the velocity, a roll into the strafe, a dip on a landing
	local inertiaOn = ViewFeel.part("Inertia")
	local lagTarget, tiltTarget = Vector3.zero, Vector3.zero
	if inertiaOn then
		lagTarget = clampVector(-localVelocity * INERTIA.Scale, INERTIA.Max)
		local strafe = math.clamp(localVelocity.X / top, -1, 1)
		local rise = math.clamp(-velocity.Y * INERTIA.RisePitch, -INERTIA.MaxPitch, INERTIA.MaxPitch)
		tiltTarget = Vector3.new(math.rad(rise), 0, math.rad(-strafe * INERTIA.StrafeRoll))
	end
	if not grounded then
		state.Air = true
		state.Fall = math.max(state.Fall, -velocity.Y)
	elseif state.Air then
		state.Air = false
		if inertiaOn then
			local kick = math.min(math.max(state.Fall - INERTIA.LandFrom, 0) * INERTIA.Land, INERTIA.LandMax)
			state.LagV += Vector3.new(0, -kick, 0)
			state.TiltV += Vector3.new(-kick * INERTIA.LandPitch, 0, 0)
		end
		state.Fall = 0
	end
	if dt > 0 then
		state.Lag, state.LagV = Spring.stepDamped(state.Lag, state.LagV, lagTarget, INERTIA.Omega, INERTIA.Zeta, dt)
		state.Tilt, state.TiltV = Spring.stepDamped(state.Tilt, state.TiltV, tiltTarget, INERTIA.Omega, INERTIA.Zeta, dt)
	end

	-- the quick draw
	if state.Draw ~= 0 or state.DrawV ~= 0 then
		state.Draw, state.DrawV = Spring.step(state.Draw, state.DrawV, 0, DRAW.Omega, dt)
		if math.abs(state.Draw) < 1e-4 and math.abs(state.DrawV) < 1e-3 then
			state.Draw, state.DrawV = 0, 0
		end
	end
	state.Breath = (state.Breath + dt) % (1000 / BREATH.Hz)

	-- compose: the carry first (it turns the whole hold), then the small layers in the gun's own frame
	local offset = Vector3.zero
	local turn = CFrame.identity
	local arms = 0
	if carry > 1e-4 then
		if input.Solver and CARRY.Arms then
			offset += (CARRY.Grip * input.FovScale - input.Grip) * carry
			local a = CARRY.Angles
			turn = CFrame.identity:Lerp(CFrame.fromOrientation(math.rad(a.X), math.rad(a.Y), math.rad(a.Z)), carry)
			arms = carry
		else
			offset += CARRY.TuckOffset * carry
			local a = CARRY.TuckAngles
			turn = CFrame.identity:Lerp(CFrame.fromOrientation(math.rad(a.X), math.rad(a.Y), math.rad(a.Z)), carry)
		end
	end

	local lifeK = motion * live -- the layers that only add life
	if ViewFeel.part("Run") then
		local psi = (stride :: number) - math.rad(RUN.Lag)
		local side, low = math.sin(psi), math.cos(psi)
		low = low * low - 0.5 -- -0.5 .. 0.5, mean 0: lowest crossing the middle, highest at either side
		local k = (strideK :: number) * (1 - (1 - RUN.Zoom) * zoom) * lifeK
		local carried = math.clamp(state.Run, 0, 1)
		local amount, pump = RUN.Amount, CARRY.Amount
		local angles, swing = RUN.Angles, CARRY.SwingAngles
		offset += Vector3.new(
			-side * lerp(amount.X, pump.X, carried),
			-low * lerp(amount.Y, pump.Y, carried),
			side * pump.Z * carried
		) * k
		turn *= CFrame.fromOrientation(
			math.rad(-low * lerp(angles.X, swing.X, carried) * k),
			math.rad(side * lerp(angles.Y, swing.Y, carried) * k),
			math.rad(side * lerp(angles.Z, swing.Z, carried) * k)
		)
	end
	if ViewFeel.part("Sway") then
		local k = (1 - (1 - SWAY.Zoom) * zoom) * lifeK
		offset += Vector3.new(-state.LagYaw, state.LagPitch, 0) * (SWAY.Shift * k)
		turn *= CFrame.fromOrientation(state.LagPitch * k, state.LagYaw * k, state.LagYaw * SWAY.Roll * k)
	end
	if inertiaOn then
		local k = (1 - (1 - INERTIA.Zoom) * zoom) * lifeK
		offset += state.Lag * k
		turn *= CFrame.fromOrientation(state.Tilt.X * k, state.Tilt.Y * k, state.Tilt.Z * k)
	end
	if ViewFeel.part("Breath") then
		local idle = (1 - (strideK :: number)) * (1 - 0.8 * zoom) * lifeK
		local w = TAU * BREATH.Hz * state.Breath
		offset += Vector3.new(math.sin(w) * BREATH.Amount.X, math.sin(2 * w) * BREATH.Amount.Y, 0) * idle
		turn *= CFrame.fromOrientation(0, 0, math.rad(math.sin(w) * BREATH.Roll * idle))
	end
	if state.Draw ~= 0 then
		local d = state.Draw
		offset += DRAW.Offset * d
		local a = DRAW.Angles
		turn *= CFrame.fromOrientation(math.rad(a.X) * d, math.rad(a.Y) * d, math.rad(a.Z) * d)
	end
	if state.KickTurn ~= Vector3.zero or state.KickMove ~= Vector3.zero then
		local kickTurn, kickMove = state.KickTurn * live, state.KickMove * live
		offset += turn:VectorToWorldSpace(kickMove) -- back along the gun as it is held now
		turn *= CFrame.fromOrientation(kickTurn.X, kickTurn.Y, kickTurn.Z)
	end

	out.Offset, out.Turn, out.Carry = offset, turn, arms
	return out
end

-- For DevBridges / specs.
function ViewFeel.inspect(state: State): { [string]: any }
	return {
		Enabled = ViewFeel.enabled(),
		Run = state.Run,
		RunTime = state.RunTime,
		Running = state.Running,
		FireHold = state.FireHold,
		Kick = state.KickMove.Z,
		Rise = math.deg(state.KickTurn.X),
		LagYaw = math.deg(state.LagYaw),
		LagPitch = math.deg(state.LagPitch),
		Draw = state.Draw,
		Calm = state.Calm,
		Carry = state.Out.Carry,
	}
end

return table.freeze(ViewFeel)
]==]
if #piece ~= 4846 or sum(piece) ~= 596887785 then return "ViewFeel: piece 2 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
local src = table.concat(parts)
if #src ~= 18842 or sum(src) ~= 2648170513 then return "ViewFeel: WHOLE mismatch " .. #src .. " " .. sum(src) end
local fn, problem = loadstring(src)
if not fn then return "ViewFeel: compile error: " .. tostring(problem) end
local parent = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController
local existing = parent:FindFirstChild("ViewFeel")
if existing ~= nil then
	if not existing:IsA("ModuleScript") then return "ViewFeel: a " .. existing.ClassName .. " is in the way" end
	game:GetService("ScriptEditorService"):UpdateSourceAsync(existing, function() return src end)
else
	existing = Instance.new("ModuleScript")
	existing.Name = "ViewFeel"
	existing.Source = src
	existing.Parent = parent
end
_G.FPP[key] = nil
return "ViewFeel: written " .. #existing.Source .. " " .. sum(existing.Source)
