--!strict
--[[
	CharacterDriver — runs MovementCore against a real Roblox character (velocity-driven controller,
	ARCHITECTURE.md §9). Used by MovementController for the local player and by bots on the server.

	Every simulation step (call it from RunService.PreSimulation):
	  1. read the root after the last physics step and feed collisions back into the motor: the
	     solver resolved the body collider against the world, so a difference between the velocity we
	     wrote and the simulated one is a contact (wall: slide along it; ceiling: stop rising;
	     airborne support: adopt the resolved motion);
	  2. closed-loop tracking: the motor keeps its OWN position as the truth and the body follows it.
	     Roblox may simulate a different amount of time than PreSimulation's dt in a given frame (e.g.
	     two 1/240 s steps for a one-step dt), so re-reading the body every frame would drift (a jump
	     measured ~4 % too high). The motor re-syncs to the body only after a contact or when they are
	     more than ResyncDistance apart (teleports, server moves);
	  3. step MovementCore and write the velocity that carries the body from where it IS to the
	     motor's target this frame (ground snapping and drift correction included), zero angular
	     velocity, refresh the anti-gravity force;
	  4. step the body-yaw spring and hand it to the rigid AlignOrientation.
	While passive (server-owned scripted motion, death) it writes nothing and only mirrors the root.

	Form colliders (Chat 06B): the collider follows the motor's form in the same step
	(CharacterRig.SetColliderForm right after the core step, before the physics step). Squid -> kid
	first needs room for the kid capsule (FormFit: horizontal push-out, headroom): without room the
	core is asked to stay a squid this step and the fit is retried every Body.FormFitRetryInterval.
	While grounded a contact re-syncs the motor horizontally only (INKWAVE: grounded push-outs are
	horizontal, walls never shove a grounded character up or down): the round collider riding up the
	edge of a low obstacle (a rail, a box above the step height) must not lift the feet onto it.

	Admin fly (movement helper, admin panel 2026-10-08, CONTRACT §6): StepFly replaces Step while the
	server's AdminFly attribute is on. MovementCore is skipped: the body moves with a velocity eased
	toward the wanted one (FlyVelocity; Shared/Config/FlyConfig), the anti-gravity force stays on, the
	ground hold is off, squid form is left for kid form (FormFit), and the motor mirrors the body in
	KidAir. The next Step (or SetPassive) hands the motor back at the body with zero velocity.
	FlyDirection is the camera-relative wish direction (pure).
	Admin powers (admin dashboard 2026-10-14, movement helper): DriverInput.SpeedScale / JumpScale go to MovementCore's
	StepInput unchanged (MovementTypes; nil = off), FlyInput.SpeedScale scales the fly speeds (FlyVelocity's `scale`).

	Owner: Chat 03 (form colliders, grounded contacts: Chat 06B).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local FlyConfig = require(ReplicatedStorage.Shared.Config.FlyConfig)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CharacterRig = require(script.Parent.CharacterRig)
local Facing = require(script.Parent.Facing)
local FormFit = require(script.Parent.FormFit)
local MovementCore = require(script.Parent.MovementCore)
local MovementEnvironment = require(script.Parent.MovementEnvironment)
local Types = require(script.Parent.MovementTypes)

local DRIVER = PlayerConfig.Movement.Driver
local FIT_RETRY = PlayerConfig.Body.FormFitRetryInterval

export type DriverInput = {
	Move: Vector3, -- world-space, horizontal, magnitude <= 1
	JumpPressed: boolean,
	MoveSpeed: number?,
	Locked: boolean?,
	AimYaw: number?, -- when set, the body faces this yaw (fire facing; kid form only)
	Squid: boolean?, -- the wanted form (Chat 06): true = squid
	SpeedScale: number?, -- (admin dashboard 2026-10-14) admin speed, StepInput.SpeedScale (nil = off)
	JumpScale: number?, -- (admin dashboard 2026-10-14) admin jump height, StepInput.JumpScale (nil = off)
}

-- Admin fly (admin panel 2026-10-08): one StepFly input.
export type FlyInput = {
	Move: Vector3, -- world-space wish direction (FlyDirection), magnitude <= 1
	Fast: boolean, -- FlyConfig.FastSpeed instead of FlyConfig.Speed
	AimYaw: number?, -- when set, the body faces this yaw (fire facing)
	SpeedScale: number?, -- (admin dashboard 2026-10-14) admin speed: x the cruise and fast speeds (nil = off)
}

local CharacterDriver = {}
CharacterDriver.__index = CharacterDriver

-- Chat 25: whether drivers created on a live server start with NetworkConfig.ServerDriverWrites.
local serverWriteThresholds = true

type DriverData = {
	Model: Model,
	Root: BasePart,
	Motor: Types.Motor,
	Environment: MovementEnvironment.RobloxEnvironment,
	Facing: Facing.State,
	Passive: boolean,
	_parts: CharacterRig.DriverParts,
	_written: Vector3,
	_hasWritten: boolean,
	_coreInput: Types.StepInput,
	_feetOffset: number,
	_destroyed: boolean,
	-- Form colliders (Chat 06B)
	_fit: FormFit.Fit,
	_colliderForm: CharacterRig.Form,
	_fitRetryAt: number,
	KidBlocked: boolean, -- the last step wanted kid form but the kid collider had no room
	-- Write thresholds (Chat 25): 0 = write every step (default). See SetWriteThresholds.
	_lineEpsilon: number,
	_yawEpsilon: number,
	_lastLine: number,
	_lastYaw: number,
	Flying: boolean, -- (admin panel 2026-10-08) the last step was a StepFly
}

export type Driver = typeof(setmetatable({} :: DriverData, CharacterDriver))

--[[
	Takes control of `model` (whose root is `root`). The caller must own the root's physics
	(network owner) and have configured the rig (CharacterRig.ConfigureCharacter on the server).
]]
function CharacterDriver.new(model: Model, root: BasePart, environment: MovementEnvironment.RobloxEnvironment?): Driver
	local feetOffset = CharacterRig.GetFeetOffset()
	local exclude: { Instance } = { model }
	local motor = MovementCore.newMotor(root.Position - Vector3.new(0, feetOffset, 0))
	motor.Velocity = root.AssemblyLinearVelocity
	local _, yaw, _ = root.CFrame:ToOrientation()
	-- Server-driven rigs (bots) replicate every constraint write: skip negligible ones (Chat 25).
	local serverRig = serverWriteThresholds and RunService:IsServer() and RunService:IsRunning()
	local data: DriverData = {
		Model = model,
		Root = root,
		Motor = motor,
		Environment = environment or MovementEnvironment.new(exclude),
		Facing = Facing.new(yaw),
		Passive = false,
		_parts = CharacterRig.AttachDriver(root),
		_written = Vector3.zero,
		_hasWritten = false,
		_coreInput = {
			Move = Vector3.zero,
			JumpPressed = false,
			MoveSpeed = nil,
			Locked = false,
			Squid = false,
			SpeedScale = nil,
			JumpScale = nil,
		},
		_feetOffset = feetOffset,
		_destroyed = false,
		_fit = FormFit.new(model, root),
		_colliderForm = if motor.Form == "Squid" then "Squid" else "Kid",
		_fitRetryAt = -math.huge,
		KidBlocked = false,
		_lineEpsilon = if serverRig then NetworkConfig.ServerDriverWrites.LineVelocity else 0,
		_yawEpsilon = if serverRig then NetworkConfig.ServerDriverWrites.Yaw else 0,
		_lastLine = math.huge,
		_lastYaw = math.huge,
		Flying = false,
	}
	CharacterRig.SetColliderForm(root, data._colliderForm)
	return setmetatable(data, CharacterDriver)
end

--[[
	Squid -> kid needs room for the kid collider (FormFit). Returns true when the kid form may be
	taken this step; the root may have been pushed out horizontally, and the motor follows it.
]]
function CharacterDriver._fitKid(self: Driver): boolean
	local now = os.clock()
	if now < self._fitRetryAt then
		return false
	end
	local ok, push = self._fit:TryKid()
	if not ok then
		self._fitRetryAt = now + FIT_RETRY
		return false
	end
	if push ~= Vector3.zero then
		self.Motor.Position += push
	end
	return true
end

-- Makes the collider match the motor's form (same step as the form change, before physics).
function CharacterDriver._syncCollider(self: Driver)
	local form: CharacterRig.Form = if self.Motor.Form == "Squid" then "Squid" else "Kid"
	if form ~= self._colliderForm then
		self._colliderForm = form
		CharacterRig.SetColliderForm(self.Root, form)
	end
end

-- Folds the solver's collision response (written vs simulated velocity) into the motor. Returns
-- true when there was a contact (the solver changed the velocity we wrote).
function CharacterDriver._applyContacts(self: Driver, actual: Vector3): boolean
	local written = self._written
	local epsilon = DRIVER.ContactEpsilon
	if (actual - written).Magnitude <= epsilon then
		return false
	end
	local motor = self.Motor
	local velocity = motor.Velocity
	local vx, vy, vz = velocity.X, velocity.Y, velocity.Z
	local writtenFlat = Vector3.new(written.X, 0, written.Z)
	local actualFlat = Vector3.new(actual.X, 0, actual.Z)

	-- A wall removed the into-wall component: slide along it. A near head-on hit (the wall absorbed
	-- almost everything) is a stop: otherwise the solver's tiny tangential residue becomes the velocity
	-- heading and the S-curve accelerates it into a full-speed slide along the wall.
	local blocked = actualFlat.Magnitude < writtenFlat.Magnitude - epsilon
	local headOn = blocked and actualFlat.Magnitude < writtenFlat.Magnitude * DRIVER.HeadOnCutoff
	if motor.Grounded then
		-- Vertical is ours (ground snapping). Chat 06B, INKWAVE: remove the into-wall component of the
		-- MOTOR's own velocity. The solver's velocity is never adopted: its tangential part carries the
		-- driver's drift correction and contact noise, which turned head-on pushes into slides along
		-- the wall (a kid walking straight into a low gap, a rail or low cover slid around it). The
		-- wall normal is the horizontal direction of the solver's correction.
		local correction = actualFlat - writtenFlat
		local length = correction.Magnitude
		if length > epsilon then
			local away = correction / length
			local into = vx * away.X + vz * away.Z
			local speed = math.sqrt(vx * vx + vz * vz)
			if into < 0 then
				vx -= away.X * into
				vz -= away.Z * into
			end
			-- A near head-on hit is a stop (what is left is noise, not steering).
			if speed > epsilon and math.sqrt(vx * vx + vz * vz) < speed * DRIVER.HeadOnCutoff then
				vx, vz = 0, 0
			end
		end
	else
		if headOn then
			vx, vz = 0, 0
		elseif (actualFlat - writtenFlat).Magnitude > epsilon then
			vx, vz = actual.X, actual.Z -- walls, slopes and edges resolved by the solver
		end
		if written.Y > 0 and actual.Y < written.Y - epsilon then
			vy = math.min(vy, math.max(0, actual.Y)) -- ceiling: upward velocity is zeroed
		elseif written.Y <= 0 and actual.Y > written.Y + epsilon then
			vy = math.min(actual.Y, 0) -- resting on something outside the foot probe (never launch up)
		end
	end
	motor.Velocity = Vector3.new(vx, vy, vz)
	local speed = math.sqrt(vx * vx + vz * vz)
	if speed > 1e-4 then
		motor.Heading = Vector3.new(vx / speed, 0, vz / speed)
	end
	return true
end

--[[
	One simulation step. Returns the MovementCore events (reused table), or nil when nothing was
	simulated (passive, destroyed, root gone, bad dt).
]]
function CharacterDriver.Step(self: Driver, dt: number, input: DriverInput): Types.StepEvents?
	if self._destroyed or not (dt > 0) then
		return nil
	end
	local root = self.Root
	if root.Parent == nil then
		return nil
	end
	local motor = self.Motor
	local parts = self._parts
	local rootPosition = root.Position
	local actual = root.AssemblyLinearVelocity

	if self.Passive then
		motor.Position = rootPosition - Vector3.new(0, self._feetOffset, 0)
		motor.Velocity = actual
		return nil
	end
	if self.Flying then
		self:_endFly()
	end

	-- Closed loop: keep the motor's own position unless the body was stopped by something or
	-- moved away from it (teleport, server correction).
	local bodyFeet = rootPosition - Vector3.new(0, self._feetOffset, 0)
	local contact = self._hasWritten and self:_applyContacts(actual)
	local far = (bodyFeet - motor.Position).Magnitude > DRIVER.ResyncDistance
	if not self._hasWritten or far then
		motor.Position = bodyFeet
	elseif contact then
		-- Grounded: the height is the ground probe's (Chat 06B, INKWAVE horizontal-only push-out).
		motor.Position = if motor.Grounded then Vector3.new(bodyFeet.X, motor.Position.Y, bodyFeet.Z) else bodyFeet
	end

	local coreInput = self._coreInput
	coreInput.Move = input.Move
	coreInput.JumpPressed = input.JumpPressed
	coreInput.MoveSpeed = input.MoveSpeed
	coreInput.Locked = input.Locked
	coreInput.Squid = input.Squid == true
	coreInput.SpeedScale = input.SpeedScale -- (admin dashboard 2026-10-14)
	coreInput.JumpScale = input.JumpScale
	-- Squid -> kid only with room for the kid collider (Chat 06B); otherwise stay a squid this step.
	self.KidBlocked = false
	if motor.Form == "Squid" and (input.Squid ~= true or motor.Roll ~= nil) then
		if self:_fitKid() then
			rootPosition = root.Position
		else
			coreInput.Squid = true
			self.KidBlocked = true
			if motor.Roll ~= nil then
				MovementCore.CancelRoll(motor)
			end
		end
	end
	local events = MovementCore.Step(motor, coreInput, self.Environment, dt)
	self:_syncCollider()

	-- Carry the root to the motor's target over this frame (real dt: under a lag spike the core
	-- clamps its dt, and the character slows down instead of overshooting). (2026-10-12, live fix: slow
	-- devices) The core steps a slow frame in full (pieces of MaxStepDt), so below 24 fps the body keeps its
	-- real speed; only a hitch past WorldConfig.MaxFrameDt still slows it.
	local target = motor.Position + Vector3.new(0, self._feetOffset, 0)
	local velocity = (target - rootPosition) / dt
	root.AssemblyLinearVelocity = velocity
	root.AssemblyAngularVelocity = Vector3.zero
	self._written = velocity
	self._hasWritten = true
	-- Grounded: the vertical is ours and physically held (edges push back like walls, Chat 06B).
	local hold = parts.Hold
	if motor.Grounded then
		local lineVelocity = velocity.Y
		if math.abs(lineVelocity - self._lastLine) > self._lineEpsilon or not hold.Enabled then
			hold.LineVelocity = lineVelocity
			self._lastLine = lineVelocity
		end
		hold.Enabled = true
	else
		hold.Enabled = false
	end

	local antiGravity = parts.AntiGravity
	antiGravity.Enabled = true
	antiGravity.Force = Vector3.new(0, root.AssemblyMass * Workspace.Gravity, 0)

	local faceMove = if input.Locked then Vector3.zero else input.Move
	local targetYaw, profile
	if motor.Form == "Squid" then
		-- Wall swimmers face into the wall (the puppet reads the root's facing).
		targetYaw, profile = Facing.selectSquidTarget(
			faceMove,
			motor.Velocity,
			motor.State == CharacterState.Id.SquidSwimming,
			if motor.Climbing then motor.WallNormal else nil
		)
	else
		targetYaw, profile = Facing.selectKidTarget(faceMove, motor.Velocity, input.AimYaw)
	end
	Facing.step(self.Facing, targetYaw, profile, dt)
	local yaw = self.Facing.Yaw
	if math.abs(yaw - self._lastYaw) > self._yawEpsilon then
		parts.Align.CFrame = CFrame.Angles(0, yaw, 0)
		self._lastYaw = yaw
	end

	return events
end

--[[
	Admin fly (admin panel 2026-10-08): the camera-relative wish direction. `input` is the move
	vector (X right, Y forward), `vertical` -1..1 (down / up keys). Forward follows the camera's full
	look vector (flying where the camera points); no camera: world -Z forward. Magnitude <= 1.
]]
function CharacterDriver.FlyDirection(camera: CFrame?, input: Vector2, vertical: number): Vector3
	local move: Vector3
	if camera ~= nil then
		move = camera.RightVector * input.X + camera.LookVector * input.Y
	else
		move = Vector3.new(input.X, 0, -input.Y)
	end
	if vertical == vertical then -- NaN guard
		move += Vector3.new(0, math.clamp(vertical, -1, 1), 0)
	end
	local magnitude = move.Magnitude
	if not (magnitude == magnitude) or magnitude < 1e-4 then
		return Vector3.zero
	end
	return if magnitude > 1 then move / magnitude else move
end

--[[
	Admin fly: the velocity for this step, `current` eased toward `wish` (magnitude <= 1) times the
	cruise or fast speed, at FlyConfig.Acceleration (exponential, frame-rate independent).
	(admin dashboard 2026-10-14) `scale` (optional, the admin speed) multiplies the speed; nil / invalid = 1.
]]
function CharacterDriver.FlyVelocity(current: Vector3, wish: Vector3, fast: boolean, dt: number, scale: number?): Vector3
	local speed = if fast then FlyConfig.FastSpeed else FlyConfig.Speed
	if scale ~= nil and scale > 0 and scale < math.huge then
		speed *= scale
	end
	local magnitude = wish.Magnitude
	local target = if magnitude > 1 then wish / magnitude * speed elseif magnitude == magnitude then wish * speed else Vector3.zero
	if not (dt > 0) then
		return current
	end
	local alpha = 1 - math.exp(-FlyConfig.Acceleration * dt)
	local velocity = current:Lerp(target, alpha)
	return if velocity.Magnitude == velocity.Magnitude then velocity else Vector3.zero
end

--[[
	Admin fly: one simulation step without MovementCore (call it instead of Step while flying).
	Returns true when the form changed to kid this step (the caller notes it like a FormChanged event).
]]
function CharacterDriver.StepFly(self: Driver, dt: number, input: FlyInput): boolean
	if self._destroyed or not (dt > 0) then
		return false
	end
	local root = self.Root
	if root.Parent == nil then
		return false
	end
	local motor = self.Motor
	if self.Passive then
		motor.Position = root.Position - Vector3.new(0, self._feetOffset, 0)
		motor.Velocity = root.AssemblyLinearVelocity
		return false
	end
	local parts = self._parts

	-- Squid form is blocked: back to kid form as soon as the kid collider has room (FormFit).
	local formChanged = false
	self.KidBlocked = false
	if motor.Roll ~= nil then
		MovementCore.CancelRoll(motor)
	end
	if motor.Form == "Squid" then
		if self:_fitKid() then
			motor.Form = "Kid"
			motor.FormTime = motor.Time
			formChanged = true
		else
			self.KidBlocked = true
		end
	end
	self:_syncCollider()

	-- The body is the truth while flying (the solver stops it at walls); the motor mirrors it.
	local velocity = CharacterDriver.FlyVelocity(motor.Velocity, input.Move, input.Fast, dt, input.SpeedScale)
	motor.Position = root.Position - Vector3.new(0, self._feetOffset, 0)
	motor.Velocity = velocity
	motor.Grounded = false
	motor.GroundInstance = nil
	motor.Climbing = false
	motor.JumpBuffer = 0
	motor.Coyote = 0
	motor.State = if motor.Form == "Squid" then CharacterState.Id.SquidAir else CharacterState.Id.KidAir
	root.AssemblyLinearVelocity = velocity
	root.AssemblyAngularVelocity = Vector3.zero
	self._written = velocity
	self._hasWritten = false
	self.Flying = true

	parts.Hold.Enabled = false
	local antiGravity = parts.AntiGravity
	antiGravity.Enabled = true
	antiGravity.Force = Vector3.new(0, root.AssemblyMass * Workspace.Gravity, 0)

	local flat = Vector3.new(input.Move.X, 0, input.Move.Z)
	local targetYaw, profile = Facing.selectKidTarget(flat, velocity, input.AimYaw)
	Facing.step(self.Facing, targetYaw, profile, dt)
	local yaw = self.Facing.Yaw
	if math.abs(yaw - self._lastYaw) > self._yawEpsilon then
		parts.Align.CFrame = CFrame.Angles(0, yaw, 0)
		self._lastYaw = yaw
	end
	return formChanged
end

-- Admin fly: hands the motor back at the body, at rest (no fly speed carried into MovementCore); the
-- landing after a flight never hard-lands.
function CharacterDriver._endFly(self: Driver)
	self.Flying = false
	self._hasWritten = false
	MovementCore.Teleport(self.Motor, self.Root.Position - Vector3.new(0, self._feetOffset, 0), Vector3.zero)
	self.Motor.SuppressHardLanding = true
end

--[[
	Chat 25 (performance): skip constraint writes that change less than these thresholds (the hold's
	vertical LineVelocity in studs/s, the facing yaw in radians). On the server every property write
	on a bot rig replicates to every client (a bot driven at 60 Hz wrote Hold.LineVelocity and
	Align.CFrame every step); the closed loop absorbs the tiny differences. Drivers created on a live
	server start with NetworkConfig.ServerDriverWrites; client drivers with 0, 0 (write every step:
	the local player's writes never replicate, exact behaviour kept).
]]
function CharacterDriver.SetWriteThresholds(self: Driver, lineVelocity: number, yaw: number)
	if not (lineVelocity >= 0) or not (yaw >= 0) then
		error("CharacterDriver:SetWriteThresholds: thresholds must be >= 0", 2)
	end
	self._lineEpsilon = lineVelocity
	self._yawEpsilon = yaw
end

-- Chat 25 (perf A/B runs only): false makes drivers created from now on write every step on the
-- server too (the pre-Chat-25 replication cost). Existing drivers keep their thresholds.
function CharacterDriver.SetServerWriteThresholds(enabled: boolean)
	if type(enabled) ~= "boolean" then
		error("CharacterDriver.SetServerWriteThresholds: enabled must be a boolean", 2)
	end
	serverWriteThresholds = enabled
end

function CharacterDriver.GetServerWriteThresholds(): boolean
	return serverWriteThresholds
end

--[[
	Passive: stop writing velocity and let other code (server scripted motion) move the root; the
	motor keeps mirroring it so control resumes without a jump.
]]
function CharacterDriver.SetPassive(self: Driver, passive: boolean)
	if self._destroyed or self.Passive == passive then
		return
	end
	self.Passive = passive
	self.Flying = false -- (admin panel 2026-10-08) SetPassive(false) below hands the motor back
	self._hasWritten = false
	self._parts.AntiGravity.Enabled = not passive
	self._parts.Hold.Enabled = false
	if not passive then
		MovementCore.Teleport(self.Motor, self.Root.Position - Vector3.new(0, self._feetOffset, 0), self.Root.AssemblyLinearVelocity)
	end
end

function CharacterDriver.GetFeetPosition(self: Driver): Vector3
	return self.Motor.Position
end

function CharacterDriver.GetVisualOffset(self: Driver): number
	return MovementCore.GetVisualOffset(self.Motor)
end

function CharacterDriver.GetFacingYaw(self: Driver): number
	return self.Facing.Yaw
end

function CharacterDriver.IsDestroyed(self: Driver): boolean
	return self._destroyed
end

-- Removes the driver constraints (the character stays where it is).
function CharacterDriver.Destroy(self: Driver)
	if self._destroyed then
		return
	end
	self._destroyed = true
	CharacterRig.DetachDriver(self._parts)
end

return CharacterDriver
