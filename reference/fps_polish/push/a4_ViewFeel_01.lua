local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
_G.FPP = _G.FPP or {}
local key = "ViewFeel"
if 1 == 0 then _G.FPP[key] = {} end
local parts = _G.FPP[key]
if parts == nil or #parts ~= 1 then return "ViewFeel: piece 1 out of order (have " .. tostring(parts and #parts) .. ")" end
local piece = [==[		Calm = 0,
		Out = { Offset = Vector3.zero, Turn = CFrame.identity, Carry = 0 },
	}
end

-- The rig left the screen (squid form, a splat, third person): the next frame starts at rest.
function ViewFeel.reset(state: State)
	state.LastYaw = nil
	state.LagYaw, state.LagPitch = 0, 0
	state.Bob = 0
	state.Run, state.RunV, state.RunTime, state.Running = 0, 0, 0, false
	state.Trigger = false
	state.FireHold = 0
	state.KickTurn, state.KickTurnV = Vector3.zero, Vector3.zero
	state.KickMove, state.KickMoveV = Vector3.zero, Vector3.zero
	state.Lag, state.LagV = Vector3.zero, Vector3.zero
	state.Tilt, state.TiltV = Vector3.zero, Vector3.zero
	state.Air = false
	state.Fall = 0
	state.Draw, state.DrawV = 0, 0
	state.Calm = 0
	state.Out.Offset, state.Out.Turn, state.Out.Carry = Vector3.zero, CFrame.identity, 0
end

--[[
	The velocity a spring (omega, zeta) needs for its swing to PEAK at `peak` when kicked from rest. Critically
	damped: peak = v / (omega e). Under-damped: peak = v / omega x exp(-zeta atan(d / zeta) / d), d = sqrt(1 - zeta^2).
]]
function ViewFeel.impulse(peak: number, omega: number, zeta: number): number
	if zeta >= 0.999 then
		return peak * omega * E
	end
	local z = math.max(zeta, 0.05)
	local d = math.sqrt(1 - z * z)
	return peak * omega / math.exp(-z * math.atan2(d, z) / d)
end

-- A local round: the gun punches back, its muzzle rises, it turns and rolls to a random side (the kick's signs).
function ViewFeel.shot(state: State, kick: Kick?)
	state.FireHold = CARRY.FireHold
	if kick == nil or not ViewFeel.part("Fire") then
		return
	end
	local omega = math.clamp(kick.GunOmega, 4, 80)
	local zeta = math.clamp(kick.GunZeta, 0.2, 1)
	local gain = ViewFeel.impulse(1, omega, zeta)
	state.KickOmega, state.KickZeta = omega, zeta
	-- Side: + = the muzzle to the right (yaw -); Roll: + = clockwise seen from behind (roll -)
	state.KickTurnV += Vector3.new(kick.Rise, -kick.Side, -kick.Roll) * gain
	state.KickMoveV += Vector3.new(0, kick.Up, kick.Back) * gain
end

-- The rig was drawn. `quick`: the same gun, back from squid form: it comes up from below instead of the Equip.
function ViewFeel.draw(state: State, quick: boolean)
	if quick and ViewFeel.part("Draw") then
		state.Draw, state.DrawV = 1, 0
	else
		state.Draw, state.DrawV = 0, 0
	end
end

local function wrap(angle: number): number
	return (angle + math.pi) % TAU - math.pi
end

local function clampVector(v: Vector3, limit: Vector3): Vector3
	return Vector3.new(math.clamp(v.X, -limit.X, limit.X), math.clamp(v.Y, -limit.Y, limit.Y), math.clamp(v.Z, -limit.Z, limit.Z))
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- One frame. Returns the state's own Output table (re-used every frame).
function ViewFeel.step(state: State, input: Input): Output
	local out = state.Out
	if not ViewFeel.enabled() then
		out.Offset, out.Turn, out.Carry = Vector3.zero, CFrame.identity, 0
		return out
	end
	local dt = if input.Dt > 0 then math.min(input.Dt, 0.1) else 0
	local zoom = math.clamp(input.Zoom, 0, 1)
	local motion = math.clamp(input.Motion, 0, 1)
	state.Calm = MathUtil.damp(state.Calm, if input.Calm then 1 else 0, 18, dt)
	local live = 1 - state.Calm

	-- the view's turn this frame -> the lag behind it
	local pitchNow, yawNow = input.Camera:ToOrientation()
	local lastYaw = state.LastYaw
	if lastYaw ~= nil and dt > 0 and ViewFeel.part("Sway") then
		local dYaw, dPitch = wrap(yawNow - lastYaw), pitchNow - state.LastPitch
		if math.abs(dYaw) < 1 and math.abs(dPitch) < 1 then -- a cut (respawn, teleport) is not a turn
			state.LagYaw -= dYaw
			state.LagPitch -= dPitch
		end
	end
	state.LastYaw, state.LastPitch = yawNow, pitchNow
	local keep = math.exp(-SWAY.Rate * dt)
	local swayMax = math.rad(SWAY.Max)
	state.LagYaw = math.clamp(state.LagYaw * keep, -swayMax, swayMax)
	state.LagPitch = math.clamp(state.LagPitch * keep, -swayMax, swayMax)

	-- the body's motion in the view's flat frame (X right, Y up, Z back)
	local velocity = input.Velocity
	local flat = CFrame.Angles(0, yawNow, 0)
	local localVelocity = flat:VectorToObjectSpace(velocity)
	local speed = Vector2.new(velocity.X, velocity.Z).Magnitude
	local top = math.max(input.TopSpeed, 1)
	local speed01 = math.clamp(speed / top, 0, 1)
	local grounded = input.Grounded

	-- the stride clock: the eye's, or the feel's own at the same rate
	local stride = input.Stride
	local strideK = input.StrideK
	if stride == nil or strideK == nil then
		state.Phase = (state.Phase + speed * dt * STRIDE_PER_STUD) % TAU
		state.Bob = MathUtil.damp(state.Bob, if grounded then speed01 else 0, 8, dt)
		stride, strideK = state.Phase, state.Bob
	end

	-- the carry: at a run for Delay s, nothing holding the gun up
	if state.FireHold > 0 then
		state.FireHold = math.max(0, state.FireHold - dt)
	end
	local trigger = input.TriggerDown
	local held = trigger or state.FireHold > 0 or input.Aiming > 0.05 or zoom > 0.02 or input.Reloading or input.Calm
	state.Running = speed01 >= (if state.Running then CARRY.Leave else CARRY.From)
	if state.Running and not held and ViewFeel.part("Carry") then
		state.RunTime += dt
	else
		state.RunTime = 0
	end
	local wantRun = if state.RunTime >= CARRY.Delay then 1 else 0
	if trigger and not state.Trigger and state.Run > 0 then
		-- the frame the trigger goes down: most of the way up at once, so the first round leaves a raised gun
		state.Run *= CARRY.FireSnap
		state.RunV = 0
	end
	state.Trigger = trigger
	state.Run, state.RunV = Spring.step(state.Run, state.RunV, wantRun, if wantRun > state.Run then CARRY.InOmega else CARRY.OutOmega, dt)
	if wantRun == 0 and state.Run < 1e-4 and math.abs(state.RunV) < 1e-3 then
		state.Run, state.RunV = 0, 0
	end
	local carry = math.clamp(state.Run, 0, 1) * live

	-- the shot's kick
	if state.KickTurn ~= Vector3.zero or state.KickTurnV ~= Vector3.zero or state.KickMove ~= Vector3.zero or state.KickMoveV ~= Vector3.zero then
		local omega, zeta = state.KickOmega, state.KickZeta
		state.KickTurn, state.KickTurnV = Spring.stepDamped(state.KickTurn, state.KickTurnV, Vector3.zero, omega, zeta, dt)
		state.KickMove, state.KickMoveV = Spring.stepDamped(state.KickMove, state.KickMoveV, Vector3.zero, omega, zeta, dt)
		local maxRise, maxBack = math.rad(FIRE.MaxRise), FIRE.MaxBack
		if state.KickTurn.X > maxRise then -- rapid fire cannot fold the gun into the eye
			state.KickTurn = Vector3.new(maxRise, state.KickTurn.Y, state.KickTurn.Z)
			state.KickTurnV = Vector3.new(math.min(state.KickTurnV.X, 0), state.KickTurnV.Y, state.KickTurnV.Z)
		end
		if state.KickMove.Z > maxBack then
			state.KickMove = Vector3.new(0, state.KickMove.Y, maxBack)
			state.KickMoveV = Vector3.new(0, state.KickMoveV.Y, math.min(state.KickMoveV.Z, 0))
		end
		if state.KickTurn.Magnitude < 1e-5 and state.KickTurnV.Magnitude < 1e-4 and state.KickMove.Magnitude < 1e-5 and state.KickMoveV.Magnitude < 1e-4 then
			state.KickTurn, state.KickTurnV, state.KickMove, state.KickMoveV = Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero
		end
]==]
if #piece ~= 6999 or sum(piece) ~= 383886235 then return "ViewFeel: piece 1 MISMATCH " .. #piece .. " " .. sum(piece) end
table.insert(parts, piece)
return "ViewFeel: piece 1 ok (" .. #parts .. " of 3)"
