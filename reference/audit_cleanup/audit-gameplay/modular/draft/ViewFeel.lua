--!strict
--[[
	ViewFeel — how the first-person arms and gun MOVE, pure (2026-11-11, first-person polish; the user: "Review the
	entire 1st person FPS system w/ camera movement and polish it ... taking inspiration of Roblox Rivals ... polishing
	the Running Animation ... the shooting animation ... Adding recoil to all the weapons"; numbers:
	Shared/Config/ViewFeelConfig, per-gun kicks: Shared/Config/RecoilConfig; reference/fps_polish/REVIEW.md).

	FpsViewModel placed the template's rig rigidly in front of the camera: the hip spot, the sights, the template's
	0.05-stud bob on its own clock and a wall pull, nothing else. Every layer the 2026-10-11 walk polish gave the
	hands-free ViewGun (sway, inertia, the stride on the eye's clock, the landing dip, breathing) was lost for the six
	guns when they moved onto the rig on 2026-11-03. This module gives the rig those layers back and adds the run
	carry, the per-gun shot kick and the quick draw. One step per frame returns how the rig moves from its hip place:

		Offset   the Grip's move in camera space (studs)
		Turn     the rig's turn about the Grip, in the camera's axes
		Carry    0..1 how far the low carry is on (FpsViewModel lets the arm blocks follow their hand points by it)

	Layers (each behind a ViewFeelConfig.Parts switch, see that module's header for what the RIVALS clip showed):
	stride swing on the eye's stride clock (Run), the low carry at a run (Carry), the shot's kick (Fire: shot()), the
	turn lag (Sway), velocity lag / strafe roll / landing dip (Inertia), breathing (Breath), the quick draw out of squid
	form (Draw: draw()). Aiming down sights keeps a small share of every layer; `Calm` (an inspect or a melee swing owns
	the gun) fades all of them; `Motion` (the VIEW MOTION setting) scales the ones that only add life.

	Signs: pitch + = muzzle up, yaw + = muzzle left, roll + = top to the left (counter-clockwise seen from behind), the
	same as the camera's own (CameraMath / FirstPerson).
	Owner: first-person polish build (2026-11-11).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)

local CONFIG_SCRIPT = ReplicatedStorage.Shared.Config.ViewFeelConfig
local FEEL = require(CONFIG_SCRIPT) :: any

local RUN = FEEL.Run
local CARRY = FEEL.Carry
local FIRE = FEEL.Fire
local SWAY = FEEL.Sway
local INERTIA = FEEL.Inertia
local BREATH = FEEL.Breath
local DRAW = FEEL.Draw
local TAU = 2 * math.pi
local E = math.exp(1)
-- the head bob's clock (CameraController/FirstPerson.stepFeel): radians of stride per stud, half a cycle per step
local STRIDE_PER_STUD = CameraConfig.FirstPerson.BobFrequency * math.pi

export type State = {
	-- the turn lag
	LastYaw: number?,
	LastPitch: number,
	LagYaw: number, -- radians the gun is behind the view (+ = it points left of it)
	LagPitch: number,
	-- the stride (when the camera gives no clock)
	Phase: number,
	Bob: number,
	-- the carry
	Run: number, -- 0..1 on its spring
	RunV: number,
	RunTime: number, -- s at a run
	Running: boolean,
	Slow: number, -- s under the Leave speed while the run still counts (Carry.Grace)
	Trigger: boolean, -- the trigger was down on the last step
	FireHold: number, -- s left before the carry may drop again
	-- the shot's kick: X = rise / unused, Y = side / up, Z = roll / back
	KickTurn: Vector3, -- radians: rise, yaw, roll
	KickTurnV: Vector3,
	KickMove: Vector3, -- studs: (0, up, back)
	KickMoveV: Vector3,
	KickOmega: number,
	KickZeta: number,
	-- the body's motion
	Lag: Vector3, -- studs, camera space
	LagV: Vector3,
	Tilt: Vector3, -- radians: pitch, yaw, roll
	TiltV: Vector3,
	Air: boolean,
	Fall: number,
	Breath: number, -- s on the breathing clock
	-- the quick draw: 1 = at its start, 0 = home
	Draw: number,
	DrawV: number,
	Calm: number,
	Out: Output,
}

export type Input = {
	Dt: number,
	Camera: CFrame, -- the rendered first-person camera
	Velocity: Vector3, -- the body's world velocity
	Grounded: boolean,
	Zoom: number, -- 0..1 toward the sights
	Aiming: number, -- 0..1 recent shots / a held aim (the animator's AimBlend)
	TriggerDown: boolean,
	Reloading: boolean,
	Calm: boolean, -- an inspect or a melee swing owns the gun
	Stride: number?, -- the eye's stride phase (radians); nil = the feel keeps its own
	StrideK: number?, -- 0..1 its strength
	TopSpeed: number, -- the run's top speed (studs/s)
	Grip: Vector3, -- the Grip in camera space where the rig holds it this frame
	FovScale: number, -- the carry's spot scale (1 at Carry.ReferenceFov)
	Motion: number, -- the VIEW MOTION factor, 0..1
	Solver: boolean, -- the arm blocks can follow their hand points
	Pose: { Grip: Vector3, Angles: Vector3 }?, -- this rig's own carry (ViewFeelConfig.Carry.Rigs); nil = Carry.Grip / Angles
}

export type Output = {
	Offset: Vector3,
	Turn: CFrame,
	Carry: number,
}

-- What FpsViewModel.OnShot hands over (Shared/Weapons/Recoil.Kick's gun half).
export type Kick = {
	Back: number,
	Up: number,
	Rise: number,
	Side: number,
	Roll: number,
	GunOmega: number,
	GunZeta: number,
}

local ViewFeel = {}

ViewFeel.Config = FEEL

local function attribute(name: string): any
	local ok, value = pcall(function(): any
		return CONFIG_SCRIPT:GetAttribute(name)
	end)
	return if ok then value else nil
end

-- The switches, read from the attributes a few times a second (a frame asks for them a dozen times).
local PART_NAMES = { "Run", "Carry", "Fire", "Sway", "Inertia", "Breath", "Draw", "SquidEye", "HeadBob" }
local REFRESH = 0.25
local switches: { [string]: boolean } = {}
local switchesAt = -math.huge

-- Reads the switches again now (specs and DevBridges, right after they set an attribute).
function ViewFeel.refresh()
	switchesAt = os.clock()
	local master = attribute("Enabled")
	local enabled = if type(master) == "boolean" then master else FEEL.Enabled == true
	switches.Enabled = enabled
	for _, name in PART_NAMES do
		local live = attribute(name)
		switches[name] = enabled and (if type(live) == "boolean" then live else FEEL.Parts[name] == true)
	end
end

local function current(): { [string]: boolean }
	if os.clock() - switchesAt > REFRESH then
		ViewFeel.refresh()
	end
	return switches
end

-- The master switch: the config module's attribute Enabled, else ViewFeelConfig.Enabled.
function ViewFeel.enabled(): boolean
	return current().Enabled == true
end

-- One part's switch (off whenever the master is): the attribute of that name, else ViewFeelConfig.Parts.
function ViewFeel.part(name: string): boolean
	return current()[name] == true
end

function ViewFeel.new(): State
	return {
		LastYaw = nil,
		LastPitch = 0,
		LagYaw = 0,
		LagPitch = 0,
		Phase = 0,
		Bob = 0,
		Run = 0,
		RunV = 0,
		RunTime = 0,
		Running = false,
		Slow = 0,
		Trigger = false,
		FireHold = 0,
		KickTurn = Vector3.zero,
		KickTurnV = Vector3.zero,
		KickMove = Vector3.zero,
		KickMoveV = Vector3.zero,
		KickOmega = 30,
		KickZeta = 1,
		Lag = Vector3.zero,
		LagV = Vector3.zero,
		Tilt = Vector3.zero,
		TiltV = Vector3.zero,
		Air = false,
		Fall = 0,
		Breath = 0,
		Draw = 0,
		DrawV = 0,
		Calm = 0,
		Out = { Offset = Vector3.zero, Turn = CFrame.identity, Carry = 0 },
	}
end

-- The rig left the screen (squid form, a splat, third person): the next frame starts at rest.
function ViewFeel.reset(state: State)
	state.LastYaw = nil
	state.LagYaw, state.LagPitch = 0, 0
	state.Bob = 0
	state.Run, state.RunV, state.RunTime, state.Running = 0, 0, 0, false
	state.Slow = 0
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

local clampVector = MathUtil.clampVector -- (audit 2026-11-12, Modular) one copy: Shared/Utilities/MathUtil

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- One frame. Returns the state's own Output table (re-used every frame).
-- (audit 2026-11-12, Modular) The breathing figure eight at phase `w` (radians) of a Breath block (Amount, Roll) scaled
-- by `k`: the offset (camera space, studs) and the roll (radians). ViewGun reads it too (it had its own copy).
function ViewFeel.breath(w: number, breath: any, k: number): (Vector3, number)
	return Vector3.new(math.sin(w) * breath.Amount.X, math.sin(2 * w) * breath.Amount.Y, 0) * k,
		math.rad(math.sin(w) * breath.Roll * k)
end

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
	-- (2026-11-12, live pass) the body's own velocity (the root's AssemblyLinearVelocity) dips for a frame or two on
	-- seams and steps while the run goes on: only a slow-down that lasts Grace ends the run (each dip used to drop the
	-- gun out of the carry for half a second)
	if speed01 >= (if state.Running then CARRY.Leave else CARRY.From) then
		state.Running, state.Slow = true, 0
	elseif state.Running then
		state.Slow += dt
		if state.Slow >= (CARRY.Grace or 0) then
			state.Running = false
		end
	end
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
	end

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
			local pose = input.Pose or CARRY -- a rig's own carry (the pistol), else the long guns'
			offset += (pose.Grip * input.FovScale - input.Grip) * carry
			local a = pose.Angles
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
		local breathOffset, breathRoll = ViewFeel.breath(TAU * BREATH.Hz * state.Breath, BREATH, idle)
		offset += breathOffset
		turn *= CFrame.fromOrientation(0, 0, breathRoll)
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
		Slow = state.Slow,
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
