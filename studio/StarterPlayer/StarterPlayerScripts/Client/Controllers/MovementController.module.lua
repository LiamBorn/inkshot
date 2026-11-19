--!strict
--[[
	MovementController — client-predicted movement of the local character (ARCHITECTURE §9,
	CONTRACTS §7 MovementController).

	  * Velocity-driven controller: every RunService.PreSimulation step a CharacterDriver runs the
	    shared MovementCore (INKWAVE kid handling) from the root's actual position and writes the
	    next velocity to the root assembly. The Humanoid never drives locomotion (the server rig sets
	    EvaluateStateMachine = false) and the default PlayerModule controls are disabled. Workspace
	    gravity is cancelled by the driver's anti-gravity force, so MovementCore gravity is the only
	    one. Ground/landing probes: the 9-ray footprint through MovementEnvironment.
	  * Camera-relative input from InputController (Chat 02). Until its GetMoveVector exists, a
	    private interim WASD/Space adapter is used (InterimInput, marked for removal).
	  * Squid form (Chat 06): Shared/Movement/SquidForm decides the wanted form every step from
	    InputController (IsDown("Squid") is toggle-aware, GAMEPLAY Q10; "most recent press wins"
	    against Fire with the fire buffer), SetWeaponBusy and control locks; MovementCore switches
	    instantly. Ink under the feet and on walls comes from the PaintController replica at the exact
	    probe hit (MovementEnvironment.BindInk), recomputed after every move (Q7): swim, dry squid,
	    enemy ink (kid and squid), wall swimming, ledge pops. CameraController:SetFormProfile follows the
	    predicted state ("Kid" | "Squid" | "Submerged").
	  * Predicted locomotion states (kid and squid) are requested with RequestCharacterState; the
	    server confirms through the record's State attribute or answers with CharacterStateCorrection
	    (backoff, then resync). Server-owned states (Dead, Respawning, SuperJump*, SpecialLocked,
	    DodgeRoll) are adopted; scripted ones (Locked profile) and dead ones make the driver passive.
	  * Match phases that freeze controls (Shared/Modes/MatchPhases.ControlsLocked on the replicated
	    MatchPhase attribute: Loading, Intro, Ended, Results, Resetting) hold a control lock.
	  * Debug overlay (F6 in Studio / for admins, or SetDebugOverlay): state, form, collider form, KidBlocked (06B), ink
	    relation, wall, speed, timers. The DevBridge "State" snapshot carries ColliderForm/KidBlocked too.

	Additive API (Chat 03 handoff): SetFireFacing(seconds), GetVisualOffset(), GetFacingYaw(),
	IsWeaponBusy(), SetDebugOverlay(enabled). Chat 06: FormChanged(form), SwimWake(position, velocity)
	signals; GetForm(), IsSubmerged(), CanFire(), GetEmergeDelayRemaining(). Studio only: a
	BindableFunction `DevBridge` under this module (State / Override / Jump / TraceStart / TraceRead)
	for scripted playtests.
	Admin fly (movement helper, admin panel 2026-10-08, CONTRACT §6): while the server's Player attribute
	AdminFly is true and the server state is a free one, every step is CharacterDriver.StepFly instead
	of Step: the move vector follows the camera in 3D, FlyConfig keys (read raw: InputConfig actions are
	unchanged) go up / down / faster, squid form is blocked and the state stays KidAir. IsFlying().
	Jump pads (2026-10-09): a step that starts grounded on a map jump pad (Shared/Movement/JumpPads: the
	ground probe's part is in <map>.Interactables.JumpBoost or tagged JumpPad) launches the character
	straight up through MovementCore.ApplyImpulse in that same step (feet apex JumpPadConfig.LaunchHeight
	above the pad top, run momentum kept), suppresses the hard landing and fires Jumped(false). Not while
	controls are locked, passive or flying; JumpPadConfig.Cooldown between launches. The server sanctions
	the arc (MovementValidationService). DevBridge "State" carries PadLaunches.
	Admin speed / jump (admin dashboard 2026-10-14, movement helper): the server-written Player attributes AdminSpeed /
	AdminJump (Shared/Movement/AdminScale; nil = off) go to every step as DriverInput.SpeedScale / JumpScale (run, weapon
	speed, air, dry squid, swim, wall climb; jump height x AdminJump) and FlyInput.SpeedScale. The server exempts the
	admin from the movement checks meanwhile. DevBridge "State" carries AdminSpeed / AdminJump.
Slide (GameplayNew 2026-10-14, reference/gameplay_new_live/slide): TrySlide() starts one (Shared/Movement/Slide rules,
SlideConfig numbers): kid form, grounded, moving, controls free, cooldown over. The velocity jumps to PeakScale x the
run speed along the move input (an impulse), then for Duration every step runs DriverInput.SpeedScale = Slide.SpeedScale
(x the admin speed) on the run speed (MoveSpeed nil: firing does not slow it) along the input (it steers); squid input,
a jump, the air, enemy ink, a roll, locks, server-owned states, admin fly or pulling back end it early. RequestSlide asks
the server for the burst's speed envelope (MovementValidator.GrantSlide). The camera dips SlideConfig.CameraDip studs
(CameraController:SetSubjectFeetOffset, nil again after). GetSlideCooldown(), IsSliding(), SlideChanged(sliding).
Input: InputController.SlidePressed when it exists, else SlideConfig.FallbackKey (C) read here. DevBridge "State"
carries Slide; "Slide" calls TrySlide. Rollback: attribute Enabled = false on Shared/Config/SlideConfig.
	Owner: Chat 03 (squid, swim, wall swim and ink states: Chat 06).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local Paint = require(ReplicatedStorage.Shared.Types.Paint)
local FlyConfig = require(ReplicatedStorage.Shared.Config.FlyConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local AdminScale = require(ReplicatedStorage.Shared.Movement.AdminScale)
local CharacterDriver = require(ReplicatedStorage.Shared.Movement.CharacterDriver)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Facing = require(ReplicatedStorage.Shared.Movement.Facing)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local MovementCore = require(ReplicatedStorage.Shared.Movement.MovementCore)
local MovementEnvironment = require(ReplicatedStorage.Shared.Movement.MovementEnvironment)
local JumpPads = require(ReplicatedStorage.Shared.Movement.JumpPads)
local Slide = require(ReplicatedStorage.Shared.Movement.Slide) -- (GameplayNew slide 2026-10-14)
local SquidForm = require(ReplicatedStorage.Shared.Movement.SquidForm)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local CameraController = require(script.Parent.CameraController)
local CharacterController = require(script.Parent.CharacterController)
local InputController = require(script.Parent.InputController)
local PaintController = require(script.Parent.PaintController)
local DebugOverlay = require(script.DebugOverlay)
local InterimInput = require(script.InterimInput)
local TestHooks = require(script.TestHooks)

type Signal<T...> = Core.Signal<T...>
type StateId = CharacterState.StateId

export type GroundSample = {
	Grounded: boolean,
	OwnerId: number,
	Relation: Paint.InkRelation,
	Normal: Vector3?,
	Part: BasePart?,
}

local Id = CharacterState.Id
local MOVEMENT = PlayerConfig.Movement
local PREDICTION = MOVEMENT.Prediction
local HARD = MOVEMENT.HardLanding
local SQUID = PlayerConfig.Squid

local MESSAGE_REQUEST = "RequestCharacterState"
local MESSAGE_CORRECTION = "CharacterStateCorrection"
local DEBUG_TOGGLE_KEY = Enum.KeyCode.F6 -- F7 is reserved by Roblox CoreGui
local MATCH_LOCK_REASON = "MatchPhase"
local REQUEST_LOG_SIZE = 64

export type Form = SquidForm.Form -- (audit 2026-11-12, shared#46) one owner: Characters/RigContract
export type CameraProfile = "Kid" | "Squid" | "Submerged"

local MovementController = {
	Name = "MovementController",
	Dependencies = { "InputController", "CameraController", "CharacterController", "PaintController" },

	StateChanged = (nil :: any) :: Signal<StateId, StateId>,
	Jumped = (nil :: any) :: Signal<boolean>, -- true for a swim jump (out of own ink)
	Landed = (nil :: any) :: Signal<number>,
	Dived = (nil :: any) :: Signal<()>, -- entered own ink (ground or wall); not right after a form change
	Emerged = (nil :: any) :: Signal<()>, -- left own ink (pop out, swim jump, ledge pop, dry ground)
	LedgePopped = (nil :: any) :: Signal<()>,
	FormChanged = (nil :: any) :: Signal<Form>, -- additive (Chat 06): kid <-> squid, instant
	SwimWake = (nil :: any) :: Signal<Vector3, Vector3>, -- additive (Chat 06): feet position, velocity
	SlideChanged = (nil :: any) :: Signal<boolean>, -- (GameplayNew slide 2026-10-14) true at a slide's start, false at its end
}

-- Chat 02's controllers are used only through methods that may not exist yet (checked at runtime).
local InputApi: any = InputController
local CameraApi: any = CameraController

local log = Log.new("MovementController")
local overlay: DebugOverlay.Overlay = nil :: any

local driver: CharacterDriver.Driver? = nil
local predictedState: StateId = Id.None
local serverState: StateId = Id.None
local weaponMoveSpeed: number? = nil
local weaponBusy = false
local locks: { [string]: boolean } = {}
local fireFacingUntil = -math.huge

local seq = 0
local requestLog: { [number]: StateId } = {}
local lastRequestState: StateId? = nil
local lastRequestTime = -math.huge
local backoffUntil: { [StateId]: number } = {}

local usingInputController = false
local inputControllerJumps = 0
local interimInput: InterimInput.Adapter? = nil

-- Squid form bookkeeping (Chat 06).
local formTracker = SquidForm.newTracker()
local wantSquid = false
local cameraProfile: CameraProfile? = nil
local nextWakeAt = 0
local hooks: TestHooks.Bridge? = nil -- Studio only

local driverInput: CharacterDriver.DriverInput = {
	Move = Vector3.zero,
	JumpPressed = false,
	MoveSpeed = nil,
	Locked = false,
	AimYaw = nil,
	Squid = false,
	SpeedScale = nil,
	JumpScale = nil,
}

-- Admin fly (admin panel 2026-10-08): the server's AdminFly attribute, and the reused StepFly input.
local FLY_ATTRIBUTE = Keys.PlayerAttributes.AdminFly
local flyOn = false
local flyInput: CharacterDriver.FlyInput = { Move = Vector3.zero, Fast = false, AimYaw = nil, SpeedScale = nil }
-- (admin dashboard 2026-10-14) the AdminSpeed / AdminJump powers (AdminScale; nil = off)
local adminScale = { Speed = nil :: number?, Jump = nil :: number? }

-- Jump pads (2026-10-09): the next launch allowed at (os.clock), and the launches this session (DevBridge).
local pad = { ReadyAt = -math.huge, Launches = 0 }
-- (GameplayNew slide 2026-10-14) the slide: running, its start and the next allowed start (os.clock), its direction
-- (flat unit), the slides this session, why the last one ended / the last refusal (DevBridge), the camera dip (studs)
-- and whether the camera's feet offset is ours; Subject = the camera's feet rule (CameraController.Subject, lazy)
local slide = {
	Active = false,
	StartedAt = -math.huge,
	ReadyAt = -math.huge,
	Direction = Vector3.zero,
	Count = 0,
	LastEnd = "",
	LastRefusal = "",
	Dip = 0,
	DipOwned = false,
	Subject = nil :: any,
}

--------------------------------------------------------------------------------------------------
-- Input and camera
--------------------------------------------------------------------------------------------------

local function readMoveVector(): Vector2
	if usingInputController then
		local ok, value = pcall(InputApi.GetMoveVector, InputApi)
		return if ok and typeof(value) == "Vector2" then value else Vector2.zero
	end
	local adapter = interimInput
	return if adapter ~= nil then adapter.GetMoveVector() else Vector2.zero
end

local function consumeJumpPresses(): number
	local real = 0
	if usingInputController then
		real = inputControllerJumps
		inputControllerJumps = 0
	else
		local adapter = interimInput
		real = if adapter ~= nil then adapter.ConsumeJumpPresses() else 0
	end
	local testHooks = hooks
	if testHooks ~= nil then
		local extra = testHooks.PendingJumps
		testHooks.PendingJumps = 0
		-- While a Studio test override drives the character, real presses are ignored.
		if testHooks.Override.Move ~= nil or testHooks.Override.Squid ~= nil then
			return extra
		end
		return real + extra
	end
	return real
end

local function inputDown(action: string): boolean
	if not usingInputController or type(InputApi.IsDown) ~= "function" then
		return false
	end
	local ok, value = pcall(InputApi.IsDown, InputApi, action)
	return ok and value == true
end

local function lastPress(action: string): number
	if not usingInputController or type(InputApi.GetLastPressTime) ~= "function" then
		return -math.huge
	end
	local ok, value = pcall(InputApi.GetLastPressTime, InputApi, action)
	return if ok and type(value) == "number" then value else -math.huge
end

-- The wanted form this step (Shared/Movement/SquidForm): "most recent press wins" against fire,
-- weapon-busy and control locks block squid form. Test overrides replace the held squid state.
local function computeWantSquid(now: number, blocked: boolean): boolean
	local testHooks = hooks
	if testHooks ~= nil and testHooks.Override.Squid ~= nil then
		-- Studio test override: exactly this squid input, no fire (real presses cannot interfere).
		return testHooks.Override.Squid == true and not weaponBusy and not blocked
	end
	return SquidForm.WantsSquid({
		SquidHeld = inputDown("Squid"),
		FireHeld = inputDown("Fire"),
		LastSquidPress = lastPress("Squid"),
		LastFirePress = lastPress("Fire"),
		WeaponBusy = weaponBusy,
		Blocked = blocked,
		Now = now,
	})
end

local function getCamera(): Camera?
	if type(CameraApi.GetCamera) == "function" then
		local ok, camera = pcall(CameraApi.GetCamera, CameraApi)
		if ok and typeof(camera) == "Instance" and camera:IsA("Camera") then
			return camera
		end
	end
	return Workspace.CurrentCamera
end

-- Camera-relative, horizontal world move vector (magnitude <= 1).
local function worldMove(): Vector3
	local testHooks = hooks
	if testHooks ~= nil and testHooks.Override.Move ~= nil then
		return testHooks.Override.Move
	end
	local input = readMoveVector()
	if input.Magnitude < 1e-3 then
		return Vector3.zero
	end
	local camera = getCamera()
	if camera == nil then
		return Vector3.new(input.X, 0, -input.Y)
	end
	local cframe = camera.CFrame
	local forward = Vector3.new(cframe.LookVector.X, 0, cframe.LookVector.Z)
	if forward.Magnitude < 1e-3 then
		forward = Vector3.new(cframe.UpVector.X, 0, cframe.UpVector.Z) -- looking straight down/up
	end
	if forward.Magnitude < 1e-3 then
		return Vector3.zero
	end
	forward = forward.Unit
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local move = right * input.X + forward * input.Y
	local magnitude = move.Magnitude
	return if magnitude > 1 then move / magnitude else move
end

local function aimYaw(): number?
	local camera = getCamera()
	return if camera ~= nil then Facing.yawFromDirection(camera.CFrame.LookVector) else nil
end

-- Admin fly keys, read raw (never while a text box has focus: chat, the admin panel).
local function flyKeyDown(keys: { Enum.KeyCode }, buttons: { Enum.KeyCode }): boolean
	if UserInputService:GetFocusedTextBox() ~= nil then
		return false
	end
	for _, key in keys do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	for _, button in buttons do
		if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, button) then
			return true
		end
	end
	return false
end

-- Admin fly: the wish direction (camera-relative in 3D, plus up / down). Test overrides move in world space.
local function flyWish(): Vector3
	local vertical = 0
	if flyKeyDown(FlyConfig.Keys.Up, FlyConfig.Buttons.Up) or inputDown("Jump") then
		vertical += 1
	end
	if flyKeyDown(FlyConfig.Keys.Down, FlyConfig.Buttons.Down) then
		vertical -= 1
	end
	local testHooks = hooks
	if testHooks ~= nil and testHooks.Override.Move ~= nil then
		local move = testHooks.Override.Move + Vector3.new(0, vertical, 0)
		return if move.Magnitude > 1 then move.Unit else move
	end
	local camera = getCamera()
	return CharacterDriver.FlyDirection(if camera ~= nil then camera.CFrame else nil, readMoveVector(), vertical)
end

-- Default Roblox controls must not feed the Humanoid (it is neutralised anyway).
local function disableDefaultControls()
	task.spawn(function()
		local playerScripts = Players.LocalPlayer:WaitForChild("PlayerScripts", 30)
		local module = if playerScripts then playerScripts:WaitForChild("PlayerModule", 30) else nil
		if module == nil or not module:IsA("ModuleScript") then
			return
		end
		local ok, playerModule = pcall(require :: any, module)
		if ok and type(playerModule) == "table" and type(playerModule.GetControls) == "function" then
			local controls = playerModule:GetControls()
			if controls ~= nil then
				controls:Disable()
			end
		end
	end)
end

-- Match phases that freeze input (Loading, Intro, Ended, Results, Resetting) hold a control lock.
local function refreshMatchLock()
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil) then
		locks[MATCH_LOCK_REASON] = true
	else
		locks[MATCH_LOCK_REASON] = nil
	end
end

--------------------------------------------------------------------------------------------------
-- State prediction and requests
--------------------------------------------------------------------------------------------------

local function setPredicted(state: StateId)
	if state == predictedState then
		return
	end
	local old = predictedState
	predictedState = state
	MovementController.StateChanged:Fire(state, old)
end

local function sendRequest(state: StateId, now: number)
	lastRequestState = state
	lastRequestTime = now
	seq += 1
	requestLog[seq] = state
	requestLog[seq - REQUEST_LOG_SIZE] = nil
	local payload: NetTypes.CharacterStateRequest = {
		Seq = seq,
		State = state,
		ClientTime = Workspace:GetServerTimeNow(),
	}
	Net.Client.Fire(MESSAGE_REQUEST, payload)
end

-- Requests the predicted state when it differs from the server's (resync after a while).
local function maybeRequest(now: number)
	if predictedState == serverState then
		return
	end
	if not CharacterState.GetInfo(predictedState).ClientRequestable then
		return
	end
	if now < (backoffUntil[predictedState] or -math.huge) then
		return
	end
	if lastRequestState == predictedState and now - lastRequestTime < PREDICTION.ResyncInterval then
		return
	end
	sendRequest(predictedState, now)
end

local function onServerStateChanged(state: StateId)
	local old = serverState
	serverState = state
	if not CharacterState.GetInfo(state).ClientRequestable then
		setPredicted(state)
	elseif old == Id.SuperJumpTravel and HARD.IgnoreSuperJumpLanding then
		local current = driver
		if current ~= nil then
			current.Motor.SuppressHardLanding = true -- design fix Q3: super-jump landings never hard-land
		end
	end
end

local function onCorrection(payload: any)
	if type(payload) ~= "table" or type(payload.Seq) ~= "number" or not CharacterState.IsValidId(payload.State) then
		return
	end
	local rejected = requestLog[payload.Seq]
	if rejected ~= nil then
		backoffUntil[rejected] = os.clock() + PREDICTION.CorrectionBackoff
	end
	if not CharacterState.GetInfo(payload.State).ClientRequestable then
		setPredicted(payload.State)
	end
	log:Debug(
		"request %d (%s) corrected to %s: %s",
		payload.Seq,
		if rejected then CharacterState.GetName(rejected) else "?",
		CharacterState.GetName(payload.State),
		tostring(payload.Reason)
	)
end

--------------------------------------------------------------------------------------------------
-- Character lifecycle and the simulation step
--------------------------------------------------------------------------------------------------

-- (GameplayNew slide 2026-10-14) Ends the running slide (`reason` for the DevBridge).
local function endSlide(reason: string)
	if not slide.Active then
		return
	end
	slide.Active = false
	slide.LastEnd = reason
	MovementController.SlideChanged:Fire(false)
end

local function releaseDriver()
	endSlide("NoCharacter") -- (GameplayNew slide) a new life never inherits a slide
	local current = driver
	driver = nil
	if current ~= nil then
		current:Destroy()
	end
end

-- Ink at a probe hit from the paint replica (the same records as the server's grid, Chat 04).
local function sampleInk(part: BasePart, position: Vector3, normal: Vector3): MovementEnvironment.InkSample
	return PaintController:GetOwnerOnSurface(part, position, normal)
end

local function relationOf(ownerId: number): Paint.InkRelation
	return PaintController:GetRelation(ownerId)
end

local function onCharacterAdded(model: Model)
	releaseDriver()
	local root = CharacterRig.FindRoot(model)
	if root == nil then
		return
	end
	local created = CharacterDriver.new(model, root)
	created.Motor.SuppressHardLanding = HARD.IgnoreRespawnDrop -- design fix Q3: the spawn drop never hard-lands
	MovementEnvironment.BindInk(created.Environment, sampleInk, relationOf)
	formTracker = SquidForm.newTracker() -- every life starts in kid form
	inputControllerJumps = 0 -- (audit 2026-11-12, client_gameplay#36) presses made with no character are not this life's
	driver = created
	disableDefaultControls()
	if CharacterState.GetInfo(serverState).ClientRequestable then
		setPredicted(created.Motor.State)
	else
		setPredicted(serverState)
	end
end

local function onCharacterRemoving(model: Model)
	local current = driver
	if current ~= nil and current.Model == model then
		releaseDriver()
	end
end

local function refreshOverlay()
	if not overlay.IsEnabled() then
		return
	end
	local current = driver
	if current == nil then
		overlay.SetText(string.format("no character\nserver %s", CharacterState.GetName(serverState)))
		return
	end
	local motor = current.Motor
	local velocity = motor.Velocity
	local ink = CharacterController:GetRecordAttribute(Keys.CombatantAttributes.Ink)
	overlay.SetText(string.format(
		"state   %s (server %s)\nform    %s  collider %s  kid blocked %s  want squid %s  ink under %s  camera %s\nwall    %s  climb %.1f  capped %s  top %s  lockout %.2f\nspeed   %5.1f  vy %6.1f  top %s\ngrounded %s  hardLand %.2f  smoothY %.2f\njumpBuf %.2f  coyote %.2f  roll %s  emerge %.2f\nink     %s  locked %s  passive %s\ninput   %s\npos     %.1f, %.1f, %.1f",
		CharacterState.GetName(predictedState),
		CharacterState.GetName(serverState),
		motor.Form,
		CharacterRig.GetColliderForm(current.Root),
		tostring(current.KidBlocked),
		tostring(wantSquid),
		motor.GroundRelation,
		tostring(cameraProfile),
		tostring(motor.Climbing),
		motor.ClimbSpeed,
		tostring(motor.ClimbCapped),
		tostring(motor.ClimbNearTop),
		motor.ClimbLockout,
		Vector3.new(velocity.X, 0, velocity.Z).Magnitude,
		velocity.Y,
		tostring(weaponMoveSpeed or MOVEMENT.Run.TopSpeed),
		tostring(motor.Grounded),
		motor.HardLand,
		motor.SmoothY,
		motor.JumpBuffer,
		motor.Coyote,
		tostring(motor.Roll ~= nil),
		SquidForm.EmergeRemaining(formTracker, os.clock()),
		if type(ink) == "number" then string.format("%.1f", ink) else "?",
		tostring(next(locks) ~= nil),
		tostring(current.Passive),
		if usingInputController then "InputController" else "interim WASD/Space",
		motor.Position.X,
		motor.Position.Y,
		motor.Position.Z
	))
end

-- Camera form profile from the predicted state (Chat 02: "Submerged" = swimming or wall swimming).
local function updateCameraProfile()
	local info = CharacterState.GetInfo(predictedState)
	local profile: CameraProfile = if info.Submerged then "Submerged" elseif info.Form == "Squid" then "Squid" else "Kid"
	if profile == cameraProfile then
		return
	end
	cameraProfile = profile
	if type(CameraApi.SetFormProfile) == "function" then
		local ok, err = pcall(CameraApi.SetFormProfile, CameraApi, profile)
		if not ok then
			log:Warn("CameraController:SetFormProfile(%s) failed: %s", profile, tostring(err))
		end
	end
end

-- Swim wake for FX (Chat 19): periodic while swimming or wall swimming fast enough.
local function updateWake(motor: MovementCore.Motor, now: number)
	if predictedState ~= Id.SquidSwimming and predictedState ~= Id.SquidWallSwimming then
		return
	end
	if now < nextWakeAt then
		return
	end
	local velocity = motor.Velocity
	local speed = if motor.Climbing then velocity.Magnitude else Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	if speed < SQUID.WakeMinSpeed then
		return
	end
	nextWakeAt = now + SQUID.WakeInterval
	MovementController.SwimWake:Fire(motor.Position, velocity)
end

local function eventNames(events: MovementCore.StepEvents, motor: MovementCore.Motor): string
	local names: { string } = {}
	if events.FormChanged then
		table.insert(names, "Form:" .. motor.Form)
	end
	if events.Jumped then
		table.insert(names, if events.SwimJump then "SwimJump" else "Jump")
	end
	if events.Landed then
		table.insert(names, string.format("Land:%.0f", events.LandSpeed))
	end
	if events.Dived then
		table.insert(names, "Dive")
	end
	if events.Emerged then
		table.insert(names, "Emerge")
	end
	if events.WallAttached then
		table.insert(names, "Attach")
	end
	if events.WallDetached then
		table.insert(names, "Detach:" .. tostring(events.WallDetachReason))
	end
	if events.LedgePopped then
		table.insert(names, "LedgePop")
	end
	return table.concat(names, ",")
end

-- Jump pads (2026-10-09): grounded on a pad at the start of the step -> launched in this very step (the
-- impulse is applied at the start of the core step: it leaves the ground at once, no coyote jump).
local function tryPadLaunch(current: CharacterDriver.Driver, now: number)
	local motor = current.Motor
	if current.Passive or not motor.Grounded or now < pad.ReadyAt then
		return
	end
	local ground = motor.GroundInstance
	if ground == nil or not JumpPads.IsPad(ground) then
		return
	end
	local launch = JumpPads.Describe(ground :: BasePart).Velocity
	pad.ReadyAt = now + JumpPads.Config.Cooldown
	pad.Launches += 1
	-- The take-off replaces the vertical velocity (ground following may hold a small one); the run momentum stays.
	MovementCore.ApplyImpulse(motor, Vector3.new(launch.X, launch.Y - motor.Velocity.Y, launch.Z))
	if JumpPads.Config.SuppressHardLanding then
		motor.SuppressHardLanding = true
	end
	MovementController.Jumped:Fire(false)
end

-- (GameplayNew slide 2026-10-14) The camera's feet offset under its own rule (CameraController.Subject; else half the root).
local function cameraFeetOffset(root: BasePart): number
	if slide.Subject == nil then
		local holder = script.Parent:FindFirstChild("CameraController")
		local module = if holder ~= nil then holder:FindFirstChild("Subject") else nil
		local ok, value = false, nil
		if module ~= nil and module:IsA("ModuleScript") then
			ok, value = pcall(require :: any, module)
		end
		slide.Subject = if ok and type(value) == "table" and type(value.feetOffset) == "function" then value else false
	end
	if slide.Subject then
		local ok, offset = pcall(slide.Subject.feetOffset, root)
		if ok and type(offset) == "number" and offset == offset then
			return offset
		end
	end
	return root.Size.Y / 2
end

-- (GameplayNew slide) Eases the camera dip (Slide.StepDip) and hands it to the camera: its feet read Dip studs lower;
-- the offset goes back to nil (the camera's own rule) once the dip is over or the character is gone.
local function updateSlideDip(current: CharacterDriver.Driver?, dt: number)
	slide.Dip = if current ~= nil then Slide.StepDip(slide.Dip, slide.Active, dt) else 0
	if type(CameraApi.SetSubjectFeetOffset) ~= "function" then
		return
	end
	if slide.Dip > 1e-3 and current ~= nil then
		slide.DipOwned = pcall(CameraApi.SetSubjectFeetOffset, CameraApi, cameraFeetOffset(current.Root) + slide.Dip)
	elseif slide.DipOwned then
		slide.DipOwned = false
		pcall(CameraApi.SetSubjectFeetOffset, CameraApi, nil)
	end
end

--[[
	(GameplayNew slide) Before a driven step: ends the running slide when a rule says so (Slide.WhyEnd), else drives
	this step's input: along the slide (steered by the move input; it keeps going without one), on the run speed
	(MoveSpeed nil), x Slide.SpeedScale (and the admin speed). `jumped` = a jump press this step.
]]
local function stepSlide(current: CharacterDriver.Driver, now: number, locked: boolean, serverOwned: boolean, jumped: boolean)
	local motor = current.Motor
	local elapsed = now - slide.StartedAt
	local move = driverInput.Move
	local why = Slide.WhyEnd({
		Elapsed = elapsed,
		Passive = current.Passive,
		ServerOwned = serverOwned,
		Locked = locked,
		Flying = false,
		WantSquid = wantSquid,
		Jumped = jumped,
		Grounded = motor.Grounded,
		State = motor.State,
		Rolling = motor.Roll ~= nil,
		Reversed = Slide.IsReversed(slide.Direction, move),
	})
	if why ~= nil then
		endSlide(why)
		return
	end
	local flat = Vector3.new(move.X, 0, move.Z)
	if Slide.Config.Steer and flat.Magnitude >= Slide.Config.MinMoveInput then
		slide.Direction = flat.Unit
	end
	driverInput.Move = slide.Direction
	driverInput.MoveSpeed = nil
	driverInput.SpeedScale = (adminScale.Speed or 1) * Slide.SpeedScale(elapsed)
end

local lastTraced = ""

local function traceStep(motor: MovementCore.Motor, events: MovementCore.StepEvents?)
	local testHooks = hooks
	if testHooks == nil or not testHooks.Tracing then
		return
	end
	local velocity = motor.Velocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local predictedName = CharacterState.GetName(predictedState)
	testHooks.NoteSpeed(predictedName, speed)
	local names = if events ~= nil then eventNames(events, motor) else ""
	local key = predictedName .. "|" .. CharacterState.GetName(serverState)
	if key == lastTraced and names == "" then
		return
	end
	lastTraced = key
	local position = motor.Position
	local ink = CharacterController:GetRecordAttribute(Keys.CombatantAttributes.Ink)
	testHooks.Record({
		T = math.floor(testHooks.TraceTime() * 1000 + 0.5) / 1000,
		P = predictedName,
		S = CharacterState.GetName(serverState),
		X = math.floor(position.X * 10 + 0.5) / 10,
		Y = math.floor(position.Y * 10 + 0.5) / 10,
		Z = math.floor(position.Z * 10 + 0.5) / 10,
		V = math.floor(speed * 10 + 0.5) / 10,
		VY = math.floor(velocity.Y * 10 + 0.5) / 10,
		Ink = ink,
		E = names,
	})
end

local function handleEvents(motor: MovementCore.Motor, events: MovementCore.StepEvents, now: number)
	if events.FormChanged then
		local form: Form = if motor.Form == "Squid" then "Squid" else "Kid"
		if SquidForm.Note(formTracker, form, now) then
			MovementController.FormChanged:Fire(form)
		end
	end
	if events.Jumped then
		MovementController.Jumped:Fire(events.SwimJump)
	end
	if events.Landed then
		MovementController.Landed:Fire(events.LandSpeed)
	end
	-- INKWAVE plays no plunge within DiveFxFormGrace of a form change (the transform covers it).
	if events.Dived and now - formTracker.ChangedAt >= SQUID.DiveFxFormGrace then
		MovementController.Dived:Fire()
	end
	if events.Emerged then
		MovementController.Emerged:Fire()
	end
	if events.LedgePopped then
		MovementController.LedgePopped:Fire()
	end
end

local function step(dt: number)
	local current = driver
	if current == nil or current:IsDestroyed() then
		endSlide("NoCharacter") -- (GameplayNew slide)
		updateSlideDip(nil, dt)
		refreshOverlay()
		return
	end
	local now = os.clock()
	local serverInfo = CharacterState.GetInfo(serverState)
	local serverOwned = not serverInfo.ClientRequestable
	local scripted = serverOwned and serverInfo.Speed == "Locked"
	current:SetPassive(scripted or (serverOwned and not serverInfo.Alive))

	local jumps = consumeJumpPresses()
	local locked = next(locks) ~= nil or scripted
	-- Admin fly (admin panel 2026-10-08): server-owned states (freeze, super jump, death) win over it.
	local flying = flyOn and not serverOwned and not current.Passive
	-- Server-owned states keep their form (DodgeRoll: kid; the scripted ones are passive anyway).
	wantSquid = computeWantSquid(now, locked or serverOwned or flying)
	if flying then
		endSlide("Flying") -- (GameplayNew slide)
	end
	local events: MovementCore.StepEvents? = nil
	if flying then
		-- Locked controls (match phases, menus) hover in place.
		flyInput.Move = if locked then Vector3.zero else flyWish()
		flyInput.Fast = not locked and flyKeyDown(FlyConfig.Keys.Fast, FlyConfig.Buttons.Fast)
		flyInput.AimYaw = if now < fireFacingUntil then aimYaw() else nil
		flyInput.SpeedScale = adminScale.Speed
		if current:StepFly(dt, flyInput) and SquidForm.Note(formTracker, "Kid", now) then
			MovementController.FormChanged:Fire("Kid")
		end
	else
		driverInput.Move = if locked then Vector3.zero else worldMove()
		driverInput.JumpPressed = jumps > 0 and not locked
		driverInput.MoveSpeed = weaponMoveSpeed
		driverInput.Locked = locked
		driverInput.AimYaw = if now < fireFacingUntil then aimYaw() else nil
		driverInput.Squid = wantSquid
		driverInput.SpeedScale = adminScale.Speed -- (admin dashboard 2026-10-14) nil = off
		driverInput.JumpScale = adminScale.Jump
		-- (GameplayNew slide 2026-10-14) a running slide ends on its rules, else drives this step's speed and steering
		if slide.Active then
			stepSlide(current, now, locked, serverOwned, driverInput.JumpPressed)
		end

		if not locked then
			tryPadLaunch(current, now)
		end
		events = current:Step(dt, driverInput)
		if events ~= nil then
			handleEvents(current.Motor, events, now)
		end
	end

	if serverOwned then
		setPredicted(serverState)
	elseif not current.Passive then
		setPredicted(current.Motor.State)
		maybeRequest(now)
	end
	updateCameraProfile()
	updateSlideDip(current, dt) -- (GameplayNew slide)
	updateWake(current.Motor, now)
	traceStep(current.Motor, events)
	refreshOverlay()
end

-- Studio test snapshot (TestHooks "State").
local function snapshot(): { [string]: any }
	local current = driver
	local ink = CharacterController:GetRecordAttribute(Keys.CombatantAttributes.Ink)
	local result: { [string]: any } = {
		Predicted = CharacterState.GetName(predictedState),
		Server = CharacterState.GetName(serverState),
		WantSquid = wantSquid,
		Camera = cameraProfile,
		Ink = ink,
		Locked = next(locks) ~= nil,
		EmergeRemaining = SquidForm.EmergeRemaining(formTracker, os.clock()),
		PaintReady = PaintController:IsReady(),
		LocalOwner = PaintController:GetLocalOwnerId(),
		HasDriver = current ~= nil,
		FlyOn = flyOn, -- (admin panel 2026-10-08) the AdminFly attribute
		Flying = current ~= nil and current.Flying, -- the last step was a fly step
		PadLaunches = pad.Launches, -- (jump pads 2026-10-09) launches this session
		AdminSpeed = adminScale.Speed, -- (admin dashboard 2026-10-14) nil = off
		AdminJump = adminScale.Jump,
		-- (GameplayNew slide 2026-10-14)
		Slide = {
			Enabled = Slide.IsEnabled(),
			Active = slide.Active,
			Elapsed = if slide.Active then os.clock() - slide.StartedAt else nil,
			Scale = if slide.Active then Slide.SpeedScale(os.clock() - slide.StartedAt) else 1,
			ReadyIn = math.max(0, slide.ReadyAt - os.clock()),
			Count = slide.Count,
			LastEnd = slide.LastEnd,
			LastRefusal = slide.LastRefusal,
			Dip = slide.Dip,
			Input = if type(InputApi.SlidePressed) == "table" then "SlidePressed" else "FallbackKey",
		},
	}
	if current ~= nil then
		local motor = current.Motor
		result.Form = motor.Form
		result.ColliderForm = CharacterRig.GetColliderForm(current.Root)
		result.KidBlocked = current.KidBlocked -- the last step wanted kid form but had no room (06B)
		result.Grounded = motor.Grounded
		result.Relation = motor.GroundRelation
		result.Climbing = motor.Climbing
		result.ClimbSpeed = motor.ClimbSpeed
		result.Capped = motor.ClimbCapped
		result.NearTop = motor.ClimbNearTop
		result.Lockout = motor.ClimbLockout
		result.Position = motor.Position
		result.Velocity = motor.Velocity
		result.Speed = Vector3.new(motor.Velocity.X, 0, motor.Velocity.Z).Magnitude
		result.Passive = current.Passive
		result.FacingYaw = current:GetFacingYaw()
	end
	return result
end

--------------------------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------------------------

function MovementController:Init()
	self.StateChanged = Signal.new()
	self.Jumped = Signal.new()
	self.Landed = Signal.new()
	self.Dived = Signal.new()
	self.Emerged = Signal.new()
	self.LedgePopped = Signal.new()
	self.FormChanged = Signal.new()
	self.SwimWake = Signal.new()
	self.SlideChanged = Signal.new() -- (GameplayNew slide 2026-10-14)
	overlay = DebugOverlay.new()

	-- CharacterController fires these during its Start (before ours): connect now.
	CharacterController.ServerStateChanged:Connect(onServerStateChanged)
	CharacterController.CharacterAdded:Connect(onCharacterAdded)
	CharacterController.CharacterRemoving:Connect(onCharacterRemoving)

	usingInputController = type(InputApi.GetMoveVector) == "function"
	if usingInputController then
		local jumpSignal = InputApi.JumpPressed
		if type(jumpSignal) == "table" and type(jumpSignal.Connect) == "function" then
			jumpSignal:Connect(function()
				inputControllerJumps += 1
			end)
		end
	end

	Net.Client.On(MESSAGE_CORRECTION, onCorrection)
end

function MovementController:Start()
	if not usingInputController then
		interimInput = InterimInput.new()
		log:Info("InputController:GetMoveVector is not available yet: using the interim WASD/Space adapter")
	end
	disableDefaultControls()
	local existing = CharacterController:GetCharacter()
	if existing ~= nil and driver == nil then
		onCharacterAdded(existing)
	end
	ReplicatedStorage:GetAttributeChangedSignal(Keys.MatchAttributes.MatchPhase):Connect(refreshMatchLock)
	refreshMatchLock()
	-- Admin fly (admin panel 2026-10-08): only the server writes AdminFly.
	local localPlayer = Players.LocalPlayer
	local function refreshFly()
		flyOn = localPlayer:GetAttribute(FLY_ATTRIBUTE) == true
	end
	localPlayer:GetAttributeChangedSignal(FLY_ATTRIBUTE):Connect(refreshFly)
	refreshFly()
	-- (admin dashboard 2026-10-14) only the server writes AdminSpeed / AdminJump (AdminService.Powers)
	local function refreshAdminScale()
		adminScale.Speed, adminScale.Jump = AdminScale.forPlayer(localPlayer)
	end
	localPlayer:GetAttributeChangedSignal(AdminScale.SpeedAttribute):Connect(refreshAdminScale)
	localPlayer:GetAttributeChangedSignal(AdminScale.JumpAttribute):Connect(refreshAdminScale)
	refreshAdminScale()
	hooks = TestHooks.new(script, snapshot, {
		Slide = function(): boolean -- (GameplayNew slide) DevBridge "Slide": TrySlide
			return MovementController:TrySlide()
		end,
	}) -- Studio only (nil elsewhere)
	-- (GameplayNew slide 2026-10-14) C / LB / SLIDE: InputController.SlidePressed (the input session's) when it exists,
	-- else the interim SlideConfig.FallbackKey read here
	local slidePressed = InputApi.SlidePressed
	if type(slidePressed) == "table" and type(slidePressed.Connect) == "function" then
		slidePressed:Connect(function()
			MovementController:TrySlide()
		end)
	else
		UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and input.KeyCode == Slide.Config.FallbackKey and UserInputService:GetFocusedTextBox() == nil then
				MovementController:TrySlide()
			end
		end)
	end
	RunService.PreSimulation:Connect(PerfProbe.Wrap("MovementController", step))
	UserInputService.InputBegan:Connect(function(input: InputObject)
		-- (audit 2026-11-12, client_gameplay#35) the F6 overlay is a tester tool: Studio, or an admin (IsAdmin)
		if
			input.KeyCode == DEBUG_TOGGLE_KEY
			and UserInputService:GetFocusedTextBox() == nil
			and (RunService:IsStudio() or localPlayer:GetAttribute(Keys.PlayerAttributes.IsAdmin) == true)
		then
			overlay.SetEnabled(not overlay.IsEnabled())
			refreshOverlay()
		end
	end)
end

--------------------------------------------------------------------------------------------------
-- Public API (CONTRACTS §7)
--------------------------------------------------------------------------------------------------

-- The predicted locomotion state (or the adopted server-owned state).
function MovementController:GetState(): StateId
	return predictedState
end

function MovementController:GetVelocity(): Vector3
	local current = driver
	return if current ~= nil then current.Motor.Velocity else Vector3.zero
end

function MovementController:IsGrounded(): boolean
	local current = driver
	return current ~= nil and current.Motor.Grounded
end

-- The client's ground sample from the last step (prediction only; the server keeps its own).
function MovementController:GetGroundSample(): GroundSample
	local current = driver
	if current == nil or not current.Motor.Grounded then
		return { Grounded = false, OwnerId = 0, Relation = "Neutral", Normal = nil, Part = nil }
	end
	local motor = current.Motor
	local instance = motor.GroundInstance
	local part = if instance ~= nil and instance:IsA("BasePart") then instance else nil
	return {
		Grounded = true,
		OwnerId = if part ~= nil then sampleInk(part, motor.GroundPosition, motor.GroundNormal).OwnerId else 0,
		Relation = motor.GroundRelation,
		Normal = motor.GroundNormal,
		Part = part,
	}
end

-- Kid top speed while firing/charging; nil restores the run speed.
function MovementController:SetWeaponMoveSpeed(speed: number?)
	if speed ~= nil and (type(speed) ~= "number" or not (speed >= 0) or speed == math.huge) then
		error("MovementController:SetWeaponMoveSpeed: speed must be a finite number >= 0 or nil", 2)
	end
	weaponMoveSpeed = speed
end

-- Weapon busy (charging, rolling, ...): blocks squid form (a squid pops out to kid form at once).
function MovementController:SetWeaponBusy(busy: boolean)
	if type(busy) ~= "boolean" then
		error("MovementController:SetWeaponBusy: busy must be a boolean", 2)
	end
	weaponBusy = busy
end

-- Additive (Chat 06): the simulated form ("Kid" without a character).
function MovementController:GetForm(): Form
	local current = driver
	return if current ~= nil and current.Motor.Form == "Squid" then "Squid" else "Kid"
end

-- Additive (Chat 06): swimming or wall swimming in own ink (predicted state).
function MovementController:IsSubmerged(): boolean
	return CharacterState.GetInfo(predictedState).Submerged
end

-- Additive (Chat 06): seconds before a kid that just emerged may fire (0 = ready). Weapons buffer a
-- press made during the delay (FireBuffer) instead of dropping it.
function MovementController:GetEmergeDelayRemaining(): number
	return SquidForm.EmergeRemaining(formTracker, os.clock())
end

-- Additive (Chat 06): kid form in a state that may fire, emerge delay over, controls free.
function MovementController:CanFire(): boolean
	local current = driver
	if current == nil or current.Passive or next(locks) ~= nil then
		return false
	end
	if current.Motor.Form ~= "Kid" or not CharacterState.GetInfo(predictedState).CanFire then
		return false
	end
	return SquidForm.EmergeRemaining(formTracker, os.clock()) <= 0
end

function MovementController:IsWeaponBusy(): boolean
	return weaponBusy
end

-- Adds a velocity change at the next step (an upward push leaves the ground).
function MovementController:ApplyImpulse(velocity: Vector3)
	if typeof(velocity) ~= "Vector3" or velocity.X ~= velocity.X or velocity.Y ~= velocity.Y or velocity.Z ~= velocity.Z then
		error("MovementController:ApplyImpulse: velocity must be a finite Vector3", 2)
	end
	if velocity.Magnitude == math.huge then
		error("MovementController:ApplyImpulse: velocity must be a finite Vector3", 2)
	end
	local current = driver
	if current ~= nil then
		MovementCore.ApplyImpulse(current.Motor, velocity)
	end
end

--[[
	Dualies dodge roll (Chat 12): kid form, grounded, free control, no roll running. Owns horizontal
	velocity for `duration` with INKWAVE's profile. The server sets the DodgeRoll state itself.
]]
function MovementController:StartDodgeRoll(direction: Vector3, distance: number, duration: number): boolean
	if typeof(direction) ~= "Vector3" or type(distance) ~= "number" or type(duration) ~= "number" then
		error("MovementController:StartDodgeRoll: expected (Vector3, number, number)", 2)
	end
	local current = driver
	if current == nil or current.Passive or next(locks) ~= nil then
		return false
	end
	local motor = current.Motor
	if motor.Form ~= "Kid" or not motor.Grounded or motor.Roll ~= nil then
		return false
	end
	return MovementCore.StartRoll(motor, direction, distance, duration)
end

--[[
	(GameplayNew slide 2026-10-14) Starts a slide (Shared/Movement/Slide, SlideConfig): kid form, on the ground, moving
	(move input >= MinMoveInput), controls free, cooldown over. The velocity jumps to PeakScale x the run speed along the
	move input at once (a flat impulse in the next step), the server is asked for the burst's envelope (RequestSlide)
	and SlideChanged(true) fires. Returns whether it started (DevBridge "State".Slide.LastRefusal says why not).
]]
function MovementController:TrySlide(): boolean
	local now = os.clock()
	local current = driver
	local motor = if current ~= nil and not current:IsDestroyed() then current.Motor else nil
	local move = worldMove()
	local flat = Vector3.new(move.X, 0, move.Z)
	local why = Slide.WhyNotStart({
		HasCharacter = motor ~= nil,
		Passive = current ~= nil and current.Passive,
		ServerOwned = not CharacterState.GetInfo(serverState).ClientRequestable,
		Locked = next(locks) ~= nil,
		Flying = flyOn,
		Form = if motor ~= nil then motor.Form else "None",
		Grounded = motor ~= nil and motor.Grounded,
		State = if motor ~= nil then motor.State else Id.None,
		Rolling = motor ~= nil and motor.Roll ~= nil,
		WantSquid = wantSquid,
		MoveMagnitude = flat.Magnitude,
		Active = slide.Active,
		Now = now,
		ReadyAt = slide.ReadyAt,
	})
	if why ~= nil or motor == nil then
		slide.LastRefusal = why or "NoCharacter"
		return false
	end
	local direction = flat.Unit
	local velocity = Vector3.new(motor.Velocity.X, 0, motor.Velocity.Z)
	MovementCore.ApplyImpulse(motor, Slide.StartVelocity(direction, adminScale.Speed) - velocity) -- flat: stays grounded
	slide.Active = true
	slide.StartedAt = now
	slide.ReadyAt = now + Slide.Config.Cooldown
	slide.Direction = direction
	slide.Count += 1
	slide.LastRefusal = ""
	pcall(Net.Client.Fire, "RequestSlide", {}) -- the server grants the burst's envelope (no remote: nothing)
	MovementController.SlideChanged:Fire(true)
	return true
end

-- (GameplayNew slide) Seconds until the next slide may start, and the whole cooldown (SlideConfig.Cooldown).
function MovementController:GetSlideCooldown(): (number, number)
	return math.max(0, slide.ReadyAt - os.clock()), Slide.Config.Cooldown
end

-- (GameplayNew slide) A slide is running.
function MovementController:IsSliding(): boolean
	return slide.Active
end

-- Locks steering and jumping while any reason holds it (specials, super jump, menus).
function MovementController:SetControlLocked(locked: boolean, reason: string)
	if type(locked) ~= "boolean" or type(reason) ~= "string" or reason == "" then
		error("MovementController:SetControlLocked: expected (boolean, non-empty string)", 2)
	end
	if locked then
		locks[reason] = true
	else
		locks[reason] = nil
	end
end

-- Additive: face the aim for `seconds` (weapons: 0.5 s after a shot, 0.4 s while charging...).
function MovementController:SetFireFacing(seconds: number)
	if type(seconds) ~= "number" or not (seconds >= 0) or seconds == math.huge then
		error("MovementController:SetFireFacing: seconds must be a finite number >= 0", 2)
	end
	fireFacingUntil = math.max(fireFacingUntil, os.clock() + seconds)
end

-- Additive: visual feet offset (INKWAVE smoothY) for the puppet and camera; never physics.
function MovementController:GetVisualOffset(): number
	local current = driver
	return if current ~= nil then current:GetVisualOffset() else 0
end

-- Additive: the body yaw (radians, Roblox convention) the driver is holding.
function MovementController:GetFacingYaw(): number?
	local current = driver
	return if current ~= nil then current:GetFacingYaw() else nil
end

-- Additive (admin panel 2026-10-08): the character is in admin fly mode (the last step flew).
function MovementController:IsFlying(): boolean
	local current = driver
	return flyOn and current ~= nil and current.Flying
end

-- Additive: shows/hides the developer overlay (also toggled with F6).
function MovementController:SetDebugOverlay(enabled: boolean)
	overlay.SetEnabled(enabled == true)
	refreshOverlay()
end

return MovementController
