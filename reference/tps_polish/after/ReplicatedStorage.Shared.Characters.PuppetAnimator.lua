--!strict
--!native
--[[
	PuppetAnimator — per-combatant animation state machine (pure: no Instances).

	Owner: Chat 18. Each frame the puppet feeds it the replicated inputs (gameplay root CFrame,
	CharacterState id, aim) and reads back what to draw:
	  * which forms are visible, their world base CFrames and squash/stretch/presence scales,
	  * the kid and squid pose parameters (KidPoser / SquidPoser),
	  * the swim mound, the local "ghost" flag and the spawn-protection flash,
	  * one-frame Events ("Jumped", "Landed", "FormChanged", "Died", "Spawned").
	Animation never decides gameplay: this only reads replicated state.

	Form swaps are instant (the new form is the "shown" form in the same frame the state changes);
	the INKWAVE transform gesture (GestureCurves) only animates the crossover.

	Replication skew: for remote combatants the State attribute usually arrives a little before the
	interpolated root position, so landings are timed on the root's own vertical motion (a grounded
	state waits for the root to stop falling) and jumps are confirmed by upward root speed.

	(2026-10-10, gun inspect; reference/gun_inspect) "Inspect" { Elapsed } plays Shared/Characters/InspectMotion from
	Elapsed s (near the running clock it only sets the clock, so a hold at t can be re-sent every frame; a restart, a
	seek or a late start glides from the pose on screen) and "InspectEnd" { Snap } ends it (Snap: the hold at once, else
	a fade over InspectConfig.CancelBlend; a no-op when nothing plays). While it plays, the arm is held up in the aim
	pose by the motion's Weight (its own hold: the zoom / charge hold _aimHeld is never touched), the aim blends toward
	the motion's angles, and Kid.InspectGun is the held gun's turn (identity otherwise) that CharacterVisualController
	applies in the hand (InspectMotion.PivotAt). "Fire", "Flick", "AimStart", "ThrowWindup", "Dodge", "SpecialLeap",
	"SpecialSlam", losing the ability to fire (squid, roll, super jump, specials) and death end it.
	(2026-10-14, GameplayNew quick melee) "Melee" { Elapsed } plays Shared/Characters/MeleeMotion (the gun-butt swing)
	from Elapsed s: it snaps an inspect back into the hold, holds the arm up by its weight, adds its twist to the aim
	and multiplies its gun turns into Kid.InspectGun / Kid.InspectView; it ends at MeleeMotion.Duration or with the
	kid form.
	(GameplayNew slide 2026-10-14) "Slide" { Active } holds a low skid (SlideConfig.Pose) while Active and on the ground: the
	legs stop striding, the knees bend (Kid.Crouch) and the body tilts back (FXController sends it for the local player).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local SlideConfig = require(ReplicatedStorage.Shared.Config.SlideConfig) -- (GameplayNew slide 2026-10-14)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)
local AnimMath = require(script.Parent.AnimMath)
local Gait = require(script.Parent.Gait)
local GestureCurves = require(script.Parent.GestureCurves)
local InspectMotion = require(script.Parent.InspectMotion)
local InspectShow = require(script.Parent.InspectShow) -- (2026-11-10, weapon inspect build) the Showcase inspect
local MeleeMotion = require(script.Parent.MeleeMotion) -- (2026-10-14, GameplayNew quick melee)
local KidPoser = require(script.Parent.KidPoser)
local KidRig = require(script.Parent.KidRig)
local SquidPoser = require(script.Parent.SquidPoser)
local SquidRig = require(script.Parent.SquidRig)

type StateInfo = CharacterState.StateInfo

export type ShownForm = "Kid" | "Squid" | "None"
-- "Footstep" (Chat 28): a kid foot planted (EventData.Foot "L" | "R", EventData.FootPosition).
export type Event = "Jumped" | "Landed" | "FormChanged" | "Died" | "Spawned" | "Footstep"
--[[
	(Chat 28) Weapon / special poses: "Dodge" { Direction? } starts the dodge-roll tumble at once (local
	prediction; the DodgeRoll state continues it), "Roll" / "Spin" { Active } hold the roller push lean /
	the splatling brace, "Flick" swings the arm (roller flick), "SpecialLeap" / "SpecialSlam" hold the
	Tidal Slam rise / dive poses explicitly (else inferred from SpecialLocked and the fall speed).
	(2026-10-10, gun inspect) "Inspect" { Elapsed: number? } starts (or restarts) the gun inspect Elapsed s in (default
	0); "InspectEnd" { Snap: boolean? } ends it (see the header).
]]
export type Action =
	"Fire"
	| "AimStart"
	| "AimEnd"
	| "ThrowWindup"
	| "Throw"
	| "ThrowCancel"
	| "Flinch"
	| "Dodge"
	| "Roll"
	| "Flick"
	| "Spin"
	| "SpecialLeap"
	| "SpecialSlam"
	| "Inspect"
	| "InspectEnd"
	| "Slide" -- (GameplayNew slide 2026-10-14) { Active }
	| "Melee" -- (2026-10-14, GameplayNew quick melee) { Elapsed: number? }: the gun-butt swing (MeleeMotion)

export type Input = {
	Dt: number,
	HasRoot: boolean,
	RootCFrame: CFrame,
	FeetOffset: number, -- studs from the root centre down to the feet
	StateId: number,
	IsLocal: boolean,
	AimYaw: number?, -- world yaw (radians, Roblox convention: + = turn left); nil = body facing
	AimPitch: number?, -- radians above the horizon
	WallPoint: Vector3?, -- surface point of the wall a wall-swimming squid clings to
	WallNormal: Vector3?,
	-- (Chat 28) super-jump flight progress 0..1 (SuperJumpEvent Launch times); from
	-- CharacterVisualConfig.SuperJump.KidFormAt (INKWAVE 82 %) the flight shows the kid form
	FlightProgress: number?,
}

export type PuppetAnimator = typeof(setmetatable(
	{} :: {
		-- outputs (read after Step)
		Hidden: boolean,
		Shown: ShownForm,
		KidVisible: boolean,
		SquidVisible: boolean,
		SquidGhost: boolean,
		SquidEyesHidden: boolean,
		KidBase: CFrame,
		ShowTurn: number, -- (2026-11-11, weapon inspect in third person) radians the kid is turned from its facing this frame
		SquidBase: CFrame,
		KidScale: Vector3,
		SquidScale: Vector3,
		KidPresence: number, -- kid form presence (gesture x spawn pop): 0 gone .. 1 (may overshoot)
		KidStretch: number, -- kid vertical stretch (gesture x squash spring): < 1 squash, > 1 stretch
		RollPivotHeight: number, -- input: dodge-roll tumble pivot above the feet (set per avatar)
		MoundVisible: boolean,
		MoundCFrame: CFrame,
		MoundLength: number,
		Flash: boolean,
		Feet: Vector3,
		Velocity: Vector3,
		Kid: KidPoser.Params,
		Squid: SquidPoser.Params,
		Events: { Event },
		EventData: { [string]: any },
		Time: number,
		-- state
		_stateId: number,
		_info: StateInfo,
		_initialized: boolean,
		_gesture: GestureCurves.Kind?,
		_gestureT: number,
		_gestureStart: GestureCurves.StartShape,
		_gestureRise: number,
		_frame: GestureCurves.Frame,
		_spawnT: number,
		_deathT: number?, -- (death goo) seconds into the swell before the pop (nil: none)
		_flashT: number,
		_protected: boolean?, -- replicated spawn protection (nil = not replicated: infer from respawns)
		_protectedT: number,
		_hasTrack: boolean,
		_lastFeet: Vector3,
		_yaw: number,
		_yawRate: number,
		_vy: number,
		_vyFast: number,
		_accel: Vector3,
		_smoothY: number,
		_smoothYV: number,
		_inAir: boolean,
		_settleT: number,
		_landSpeed: number,
		_jumpWindow: number,
		_jumpDone: boolean,
		_lastJumpTime: number,
		_pending: { Event },
		_stepping: boolean,
		_grounded: number,
		_lean: number,
		_bank: number,
		_squash: number,
		_squashV: number,
		_crouch: number,
		_crouchV: number,
		_recoil: number,
		_recoilV: number,
		_flinch: number,
		_flinchV: number,
		_flinchSide: number,
		_flinchSideV: number,
		_tank: number,
		_tankV: number,
		_trail: number,
		_trailV: number,
		_aimTimer: number,
		_aimHeld: boolean,
		_throwHeld: boolean,
		_throwHeldT: number,
		_rollT: number,
		_rollDir: Vector3,
		_rolling: boolean, -- (Chat 28) "Roll" action: roller push lean
		_spinning: boolean, -- (Chat 28) "Spin" action: splatling brace
		_spinBrace: number,
		_sliding: boolean, -- (GameplayNew slide 2026-10-14) "Slide" action: the low skid is wanted
		_slide: number, -- ... and how far it is blended in (0..1)
		_leapT: number, -- (Chat 28) seconds since "SpecialLeap" (< 0 = none)
		_slamT: number, -- (Chat 28) seconds since "SpecialSlam" (< 0 = none)
		-- (2026-10-10, gun inspect) the inspect's own timed state (never the zoom / charge hold _aimHeld)
		_inspectT: number, -- seconds into the inspect motion, sampled on the next Step (< 0 = none)
		_inspectFrom: InspectMotion.Pose?, -- a cancelled / restarted inspect's pose on screen, fading out ...
		_inspectFadeT: number, -- ... for this long so far ...
		_inspectFadeTime: number, -- ... out of this long
		_inspectLast: InspectMotion.Pose, -- the inspect pose of the last Step (where a fade starts)
		-- (2026-11-10, weapon inspect build) the Showcase inspect (Shared/Characters/InspectShow): its preset (nil = the
		-- Classic motion), the held gun's id (its barrel frame), a pinned clock ("Inspect" { Hold = true }: the sender
		-- moves it), the last time it played (a fade-out keeps showing it), the left hand on the gun and the hold's sway
		_inspectPreset: string?,
		_inspectWeapon: string?,
		_inspectHold: boolean,
		_inspectShowT: number,
		_inspectLeft: number,
		_inspectSway: number,
		_inspectSwayT: number,
		-- (2026-11-11, weapon inspect in third person) the inspecting player's own 3RD PERSON view: the world yaw the body
		-- turns to while it shows the gun ("Inspect" { Face }; nil = its real facing), the turn's ease 0..1 (linear in
		-- time), the yaw difference it covers (kept continuous while the real facing moves) and its way back's length
		_showFace: number?,
		_showU: number,
		_showDelta: number,
		_showOut: number,
		_meleeT: number, -- (2026-10-14, quick melee) seconds into the swing (MeleeMotion), < 0 = none
		_emoteT: number,
		_inkTarget: number,
		_squidRot: CFrame,
		_squidPivot: Vector3?,
		_moving: number,
		-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish, reference/tps_polish) the travel direction in
		-- the body's frame (smoothed), the acceleration lean's spring, sustained fire, the gun's kick (the muzzle's rise,
		-- the punch back and the sideways jump: springs timed per shot by the gun's strength), the held gun's strength
		-- (SetRecoilStrength; kept over a Reset), the swimmer's bank, the ink-edge bounce and nod, and the squid's
		-- visual mode (a swimmer stays under for ExitHold over a hairline gap)
		_dirF: number,
		_dirS: number,
		_leanKick: number,
		_leanKickV: number,
		_fireHold: number,
		_brace: number, -- (2026-11-12) the firing stance's own blend (the inspect's arm hold raises Kid.AimBlend, not this)
		_lastShotT: number,
		_rise: number,
		_riseV: number,
		_back: number,
		_backV: number,
		_sideKick: number,
		_sideKickV: number,
		_kickOmega: number,
		_kickZeta: number,
		_kickTorso: number,
		_kickHead: number,
		_kickSign: number,
		_recoilStrength: number?,
		_swimRoll: number,
		_edge: number,
		_edgeV: number,
		_nod: number,
		_nodV: number,
		_visMode: SquidPoser.Mode?,
		_visSubmerged: boolean,
		_swimHold: number,
		_swimFor: number, -- (2026-11-12, round 3) seconds of swimming in a row, for the dive's EnterHold
		_visState: number?, -- ... the state last drawn as it is (not held, not waiting to dive)
		_edgeMode: SquidPoser.Mode?,
	},
	{} :: any
))

local PuppetAnimator = {}
PuppetAnimator.__index = PuppetAnimator

local CFG = CharacterVisualConfig
local KID = CFG.Kid
local SQUID = CFG.Squid
local FOLLOW = CFG.Follow
local VIS = CFG.Visibility
local SPAWN = CFG.Spawn
local DEATH = (CFG :: any).Death -- (death goo) the swell before the pop (nil: hide at once)
local GESTURE: GestureCurves.Timing = CFG.Gesture :: any
-- (2026-10-10, gun inspect) a restart or a seek glides from the pose on screen into the new time over the lift's
-- length; an "Inspect" within the tolerance of the running clock just sets the clock (a hold at t re-sent every frame:
-- the clock moves at most Follow.MaxDt per Step; a real restart is at least RestartSpacing away)
local INSPECT_DURATION = InspectConfig.Duration
local INSPECT_GLIDE = math.max(InspectConfig.CancelBlend, InspectConfig.Beats.FirstSide)
local INSPECT_SEEK_TOLERANCE = 0.25
-- a start from the hold later than this (a remote inspect seen one latency late) glides in instead of popping
local INSPECT_LATE_START = 0.05
local INSPECT_REST: InspectMotion.Pose = table.freeze(InspectMotion.rest())
local SHOWCASE = InspectConfig.Showcase -- (2026-11-10, weapon inspect build)
-- (2026-11-11, weapon inspect in third person; reference/weapon_inspect/build/third) the body's turn to the camera
-- (nil-safe: an older InspectConfig has no Third section)
local SHOW_THIRD = (SHOWCASE :: any).Third
local SHOW_TURN_IN: number = if SHOW_THIRD ~= nil then SHOW_THIRD.TurnIn else 0.45
local SHOW_TURN_OUT: number = if SHOW_THIRD ~= nil then SHOW_THIRD.TurnOut else 0.5
local SHOW_HALF_TURN = math.pi - 0.35 -- a turn this near a half turn goes round to the right
local SLIDE_POSE = SlideConfig.Pose -- (GameplayNew slide 2026-10-14)
-- (2026-11-11, third-person polish; reference/tps_polish/REVIEW.md) CharacterVisualConfig.Polish: each part is nil
-- while its switch is off (or the section is missing: an older config restored); nothing below then changes anything
local POLISH = (CFG :: any).Polish
local RUN = if POLISH ~= nil and POLISH.Run ~= nil and POLISH.Run.Enabled == true then POLISH.Run else nil
local SHOOT = if POLISH ~= nil and POLISH.Shoot ~= nil and POLISH.Shoot.Enabled == true then POLISH.Shoot else nil
local RECOIL = if POLISH ~= nil and POLISH.Recoil ~= nil and POLISH.Recoil.Enabled == true then POLISH.Recoil else nil
local SQUID_POLISH = if POLISH ~= nil and POLISH.Squid ~= nil and POLISH.Squid.Enabled == true then POLISH.Squid else nil

local ID = CharacterState.Id
local UP = Vector3.yAxis
local TAU = 2 * math.pi

local clamp = MathUtil.clamp
local clamp01 = AnimMath.clamp01
local springDamped = Spring.stepDamped
local springCritical = Spring.step

-- MathUtil.damp for numbers without the generic path (called many times per puppet per frame).
local function damp(a: number, b: number, lambda: number, dt: number): number
	return a + (b - a) * (1 - math.exp(-lambda * dt))
end

-- A spring pulled toward 0 that costs nothing once it has settled (squash, recoil, flinch, tank).
local function settle(x: number, v: number, omega: number, zeta: number, dt: number): (number, number)
	if x == 0 and v == 0 then
		return 0, 0
	end
	local nx, nv = springDamped(x, v, 0, omega, zeta, dt)
	if math.abs(nx) < 1e-4 and math.abs(nv) < 1e-3 then
		return 0, 0
	end
	return nx, nv
end

-- (Chat 28) True when a phase in [0, 1) moved from `before` to `after` (forward, wrapping) over `mark`.
local function crossed(before: number, after: number, mark: number): boolean
	if after >= before then
		return before < mark and after >= mark
	end
	return before < mark or after >= mark -- wrapped past 1
end

local function shownFormOf(info: StateInfo): ShownForm
	if not info.Alive or info.Form == "None" then
		return "None"
	end
	return info.Form :: ShownForm
end

-- Coarse locomotion class used for landing/jump detection.
local function classOf(stateId: number, vy: number): "Ground" | "Air" | "Wall" | "Hidden"
	if stateId == ID.KidAir or stateId == ID.SquidAir or stateId == ID.SuperJumpTravel then
		return "Air"
	elseif stateId == ID.SquidWallSwimming then
		return "Wall"
	elseif stateId == ID.SpecialLocked then
		return if math.abs(vy) > 4 then "Air" else "Ground"
	elseif stateId == ID.Dead or stateId == ID.Respawning or stateId == ID.None then
		return "Hidden"
	end
	return "Ground"
end

-- Rotation whose +Y is `up` and whose face (-Z) leans toward the horizontal facing `forward`.
local function orientUp(up: Vector3, forward: Vector3): CFrame?
	local right = forward:Cross(UP)
	if right.Magnitude < 1e-3 then
		return nil
	end
	right = right.Unit
	local back = right:Cross(up)
	if back.Magnitude < 0.1 then
		return nil
	end
	back = back.Unit
	local newRight = up:Cross(back)
	return CFrame.fromMatrix(Vector3.zero, newRight, up, back)
end

function PuppetAnimator.new(): PuppetAnimator
	local self = setmetatable({}, PuppetAnimator) :: any
	self.Kid = KidPoser.newParams()
	self.Squid = SquidPoser.newParams()
	self.Events = {}
	self._pending = {}
	self._stepping = false
	self.EventData = {}
	self.RollPivotHeight = KidRig.RollPivotHeight
	PuppetAnimator.Reset(self, ID.None)
	return self :: PuppetAnimator
end

-- Forgets everything (pool reuse / rebinding) and adopts `stateId` without any transition.
function PuppetAnimator.Reset(self: PuppetAnimator, stateId: number)
	local id = if CharacterState.IsValidId(stateId) then stateId else ID.None
	local info = CharacterState.GetInfo(id)
	self.Hidden = true
	self.Shown = shownFormOf(info)
	self.KidVisible = false
	self.SquidVisible = false
	self.SquidGhost = false
	self.SquidEyesHidden = false
	self.KidBase = CFrame.identity
	self.ShowTurn = 0 -- (2026-11-11, weapon inspect in third person)
	self.SquidBase = CFrame.identity
	self.KidScale = Vector3.one
	self.SquidScale = Vector3.one
	self.KidPresence = 0
	self.KidStretch = 1
	self.MoundVisible = false
	self.MoundCFrame = CFrame.identity
	self.MoundLength = VIS.MoundBaseLength
	self.Flash = false
	self.Feet = Vector3.zero
	self.Velocity = Vector3.zero
	self.Time = 0
	table.clear(self.Events)
	table.clear(self.EventData)
	table.clear(self._pending)
	self._stateId = id
	self._info = info
	self._initialized = false
	self._gesture = nil
	self._gestureT = 0
	self._gestureStart = GestureCurves.restShape(self.Shown ~= "Squid")
	self._gestureRise = 0
	self._frame = {
		KidPresence = if self.Shown == "Kid" then 1 else 0,
		KidScaleY = 1,
		KidOffsetY = 0,
		SquidPresence = if self.Shown == "Squid" then 1 else 0,
		SquidScaleY = 1,
		SquidOffsetY = 0,
		Done = true,
	}
	self._spawnT = math.huge
	self._deathT = nil
	self._flashT = 0
	self._protected = nil
	self._protectedT = 0
	self._hasTrack = false
	self._lastFeet = Vector3.zero
	self._yaw = 0
	self._yawRate = 0
	self._vy = 0
	self._vyFast = 0
	self._accel = Vector3.zero
	self._smoothY = 0
	self._smoothYV = 0
	self._inAir = classOf(id, 0) == "Air"
	self._settleT = 0
	self._landSpeed = 0
	self._jumpWindow = 0
	self._jumpDone = true
	self._lastJumpTime = -math.huge
	self._grounded = if self._inAir then 0 else 1
	self._lean = 0
	self._bank = 0
	self._squash, self._squashV = 0, 0
	self._crouch, self._crouchV = 0, 0
	self._recoil, self._recoilV = 0, 0
	self._flinch, self._flinchV = 0, 0
	self._flinchSide, self._flinchSideV = 0, 0
	self._tank, self._tankV = 0, 0
	self._trail, self._trailV = 0, 0
	self._aimTimer = 0
	self._aimHeld = false
	self._throwHeld = false
	self._throwHeldT = 0
	self._rollT = -1
	self._rollDir = Vector3.new(0, 0, -1)
	self._rolling = false
	self._spinning = false
	self._spinBrace = 0
	self._sliding = false -- (GameplayNew slide)
	self._slide = 0
	self._leapT = -1
	self._slamT = -1
	self._inspectT = -1 -- (2026-10-10, gun inspect)
	self._inspectFrom = nil
	self._inspectFadeT = 0
	self._inspectFadeTime = InspectConfig.CancelBlend
	self._inspectLast = INSPECT_REST
	self._inspectPreset = nil -- (2026-11-10, weapon inspect build)
	self._inspectWeapon = nil
	self._inspectHold = false
	self._inspectShowT = 0
	self._inspectLeft = 0
	self._inspectSway = 0
	self._inspectSwayT = 0
	self._showFace = nil -- (2026-11-11, weapon inspect in third person)
	self._showU = 0
	self._showDelta = 0
	self._showOut = SHOW_TURN_OUT
	self._meleeT = -1 -- (2026-10-14, quick melee)
	self._emoteT = 0
	self._inkTarget = 1
	self._squidRot = CFrame.identity
	self._squidPivot = nil
	self._moving = 0
	-- (2026-11-11, third-person polish) the held gun's strength (_recoilStrength) is the puppet's to set: kept
	self._dirF, self._dirS = 1, 0
	self._leanKick, self._leanKickV = 0, 0
	self._fireHold = 0
	self._brace = 0
	self._lastShotT = -math.huge
	self._rise, self._riseV = 0, 0
	self._back, self._backV = 0, 0
	self._sideKick, self._sideKickV = 0, 0
	self._kickOmega, self._kickZeta = 40, 0.78
	self._kickTorso, self._kickHead = 0, 0
	self._kickSign = 1
	self._swimRoll = 0
	self._edge, self._edgeV = 0, 0
	self._nod, self._nodV = 0, 0
	self._visMode = nil
	self._visSubmerged = false
	self._swimHold = 0
	self._swimFor = 0
	self._visState = nil
	self._edgeMode = nil
	local kid = self.Kid
	kid.GaitPhase = 0
	kid.Crouch = 0
	kid.AimBlend = 0
	kid.ThrowTime = -1
	kid.ThrowHold = 0
	kid.Special = 0
	kid.SpecialDive = 0
	kid.Roll = -1
	kid.Emote = "None"
	kid.EnemyInk = 0
	kid.Stretch = 0
	kid.InkFill = 1
	kid.InspectGun = CFrame.identity -- (2026-10-10, gun inspect)
	kid.InspectView = CFrame.identity -- (2026-10-10, gun inspect: first person)
	kid.InspectWeight = 0 -- (2026-10-11, walk anim polish)
	kid.Unarmed = nil -- (2026-10-18, lobby camera) a pooled puppet is armed again for its next owner
	kid.MoveForward, kid.MoveSide = nil, nil -- (2026-11-11, third-person polish)
	kid.Brace, kid.FireHold = nil, nil
	kid.RecoilRise, kid.RecoilBack, kid.RecoilSide, kid.RecoilTorso, kid.RecoilHead = nil, nil, nil, nil, nil
	self.Squid.HopPhase = 0
	self.Squid.Undulation = 0
end

function PuppetAnimator.GetStateId(self: PuppetAnimator): number
	return self._stateId
end

-- Events raised inside Step are reported by that Step; events raised between frames (local
-- controller signals, respawn detection) are queued and reported by the next Step.
local function pushEvent(self: PuppetAnimator, event: Event)
	table.insert(if self._stepping then self.Events else self._pending, event)
end

-- Current shape of both forms (start of a gesture that interrupts another one).
local function currentShape(self: PuppetAnimator): GestureCurves.StartShape
	local frame = self._frame
	return {
		KidPresence = frame.KidPresence,
		KidScaleY = frame.KidScaleY,
		KidOffsetY = frame.KidOffsetY,
		SquidPresence = frame.SquidPresence,
		SquidScaleY = frame.SquidScaleY,
		SquidOffsetY = frame.SquidOffsetY,
	}
end

-- Kid <-> squid crossover gesture from the current shapes (the shown form is set by the caller).
local function startFormSwap(self: PuppetAnimator, newShown: ShownForm, fromId: number)
	local kind: GestureCurves.Kind = if newShown == "Squid" then "ToSquid" else "ToKid"
	local origin: GestureCurves.RiseOrigin = if fromId == ID.SquidSwimming
		then "Swim"
		elseif fromId == ID.SquidWallSwimming then "Wall"
		else "Dry"
	self._gestureStart = currentShape(self)
	self._gesture = kind
	self._gestureT = 0
	self._gestureRise = GestureCurves.riseDepth(origin, CFG.Gesture.RiseDepth)
	pushEvent(self, "FormChanged")
end

-- (death goo, 2026-10-09) The swell is over (or cut short): "Died" fires (the ink bursts out); `hide` hides the
-- form (not when the combatant is already alive again).
local function finishSwell(self: PuppetAnimator, hide: boolean)
	self._deathT = nil
	pushEvent(self, "Died")
	if hide then
		self._gesture = nil
		self._frame.KidPresence, self._frame.SquidPresence = 0, 0
		self.Shown = "None"
	end
end

-- (2026-11-10, weapon inspect build) No Showcase inspect is on screen: its channels at rest.
local function clearShow(self: PuppetAnimator)
	self._inspectPreset = nil
	self._inspectHold = false
	local kid = self.Kid
	kid.InspectShow = 0
	kid.InspectLeft = 0
	kid.InspectLook = 0
	kid.InspectFade = 0
	kid.InspectPreset = ""
	kid.InspectSway = 0
end

-- (2026-10-10, gun inspect) Ends the inspect: `snap` puts the gun back in the hold at once (a shot, a zoom, death);
-- otherwise the pose on screen fades into the hold over InspectConfig.CancelBlend. Nothing playing: a no-op (a fade
-- already running finishes by itself; only a snap cuts it short).
local function endInspect(self: PuppetAnimator, snap: boolean)
	-- (2026-11-11, weapon inspect in third person) the body turns back to its real facing: at once with a snap, with
	-- the cancel's blend otherwise
	self._showFace = nil
	if snap then
		self._showU = 0
	elseif self._inspectT >= 0 and self._inspectPreset ~= nil then
		self._showOut = SHOWCASE.CancelBlend
	end
	if self._inspectT < 0 then
		if snap and self._inspectFrom ~= nil then
			self._inspectFrom = nil
			self._inspectLast = INSPECT_REST
			self.Kid.InspectGun = CFrame.identity
			self.Kid.InspectView = CFrame.identity
			self.Kid.InspectWeight = 0
			clearShow(self)
		end
		return
	end
	self._inspectT = -1
	self._inspectHold = false
	if snap then
		self._inspectFrom = nil
		self._inspectLast = INSPECT_REST
		self.Kid.InspectGun = CFrame.identity
		self.Kid.InspectView = CFrame.identity
		self.Kid.InspectWeight = 0
		clearShow(self)
	else
		self._inspectFrom = self._inspectLast
		self._inspectFadeT = 0
		self._inspectFadeTime = if self._inspectPreset ~= nil then SHOWCASE.CancelBlend else InspectConfig.CancelBlend
	end
end

-- (2026-10-10, gun inspect) Plays the inspect from `elapsed` s. While one plays, a call near its clock only sets the
-- clock (a hold at t re-sent every frame), and a restart (decision I4 = A) or a seek glides from the pose on screen
-- into the new time over the lift's length; so does a late start (a remote inspect seen part-way or one latency late).
local function startInspect(self: PuppetAnimator, elapsed: number, preset: string?, weapon: string?, hold: boolean?)
	local t = if elapsed == elapsed then math.max(elapsed, 0) else 0
	if t >= InspectShow.duration(preset) then
		endInspect(self, false)
		return
	end
	-- (2026-11-10, weapon inspect build) the Showcase preset (nil = the Classic motion), the held gun and a pinned clock
	self._inspectPreset = preset
	self._inspectWeapon = weapon
	self._inspectHold = hold == true
	local current = self._inspectT
	local glide = if current >= 0
		then math.abs(t - current) > INSPECT_SEEK_TOLERANCE
		else t > INSPECT_LATE_START or self._inspectFrom ~= nil
	if glide then
		self._inspectFrom = self._inspectLast
		self._inspectFadeT = 0
		self._inspectFadeTime = INSPECT_GLIDE
	end
	self._inspectT = t
end

-- (2026-11-10, weapon inspect build) The Showcase inspect's third-person pose `t` s in: the chest hold's weight (the
-- arm comes up by it), a level aim, and the held gun's turn in the hand (InspectShow.third); the left hand's share.
local function showPose(self: PuppetAnimator, preset: string, t: number): InspectMotion.Pose
	local weight, gun, left = InspectShow.third(preset, t, self._inspectWeapon)
	self._inspectLeft = left
	return { Weight = weight, AimPitch = SHOWCASE.Chest.AimPitch, AimYaw = SHOWCASE.Chest.AimYaw, Gun = gun, View = CFrame.identity }
end

--[[
	(2026-11-11, weapon inspect in third person; the user: "build the Weapon Inspect for players that are in 3rd person
	also") The inspecting player's own 3RD PERSON view. While a Showcase inspect plays and its sender names a yaw to
	face ("Inspect" { Face }: toward the camera, WeaponController.InspectThird), the kid turns from its real facing to
	that yaw over Third.TurnIn (smoothstep) and stays on it while the real facing moves. Without one (the sender let
	go: the player moves, the Return beat came) or once the inspect is over it turns back over Third.TurnOut (a blended
	cancel: over the cancel's blend; a snap: at once, in endInspect). Returns the radians to add to the body's yaw.
]]
local function stepShowTurn(self: PuppetAnimator, dt: number): number
	local face = self._showFace
	local u = self._showU
	if face ~= nil and self._inspectT >= 0 and self._inspectPreset ~= nil then
		local raw = MathUtil.wrapAngle(face - self._yaw)
		if u <= 0 then
			-- a fresh turn: the short way round; a half turn goes to the right (the gun hand passes the camera)
			self._showDelta = if raw > SHOW_HALF_TURN then raw - TAU else raw
		else
			self._showDelta += MathUtil.wrapAngle(raw - self._showDelta) -- continuous while the real facing moves
		end
		u = math.min(1, u + dt / math.max(SHOW_TURN_IN, 1e-3))
	elseif u > 0 then
		u = math.max(0, u - dt / math.max(self._showOut, 1e-3))
	end
	self._showU = u
	if u <= 0 then
		self._showDelta = 0
		return 0
	end
	return self._showDelta * (u * u * (3 - 2 * u))
end

-- (2026-10-10, gun inspect) This frame's inspect pose: the motion `_inspectT` s in (sampled before the clock moves on,
-- so an "Inspect" { Elapsed = t } sent every frame holds the pose at t), faded from a cancelled or restarted one, or
-- the hold (INSPECT_REST, shared: never written).
local function stepInspect(self: PuppetAnimator, dt: number): InspectMotion.Pose
	local pose = INSPECT_REST
	local t = self._inspectT
	if t >= 0 then
		local preset = self._inspectPreset
		if t >= InspectShow.duration(preset) then
			self._inspectT = -1 -- played out: its last key is exactly the hold
			self._inspectHold = false
		else
			if preset ~= nil then
				pose = showPose(self, preset, t) -- (2026-11-10, weapon inspect build) the Showcase inspect
				self._inspectShowT = t
			else
				pose = InspectMotion.sample(t)
			end
			if not self._inspectHold then -- a pinned clock ("Inspect" { Hold = true }) is the sender's to move
				self._inspectT = t + dt
			end
		end
	end
	local from = self._inspectFrom
	if from ~= nil then
		self._inspectFadeT += dt
		local w = self._inspectFadeT / self._inspectFadeTime
		if w >= 1 then
			self._inspectFrom = nil
		else
			-- (2026-10-10, smoother) eased (smoothstep), not linear: no jolt where a fade or a glide starts and ends
			pose = InspectMotion.blend(from, pose, w * w * (3 - 2 * w))
		end
	end
	self._inspectLast = pose
	return pose
end

local function onStateChanged(self: PuppetAnimator, newId: number, oldId: number)
	local newInfo = CharacterState.GetInfo(newId)
	local oldInfo = CharacterState.GetInfo(oldId)
	local newShown: ShownForm = shownFormOf(newInfo)
	local oldShown: ShownForm = self.Shown
	self._stateId = newId
	self._info = newInfo

	local swelling = false
	if newShown ~= oldShown then
		if newShown == "None" then
			if self._deathT ~= nil then
				finishSwell(self, true) -- (death goo) left Dead during the swell: it pops now
			elseif newId == ID.Dead and oldShown ~= "None" then
				if DEATH ~= nil and DEATH.SwellTime > 0 and self._initialized and not oldInfo.Submerged then
					-- (death goo, 2026-10-09) a quick swell before the pop: the form stays shown DEATH.SwellTime longer,
					-- puffing up; Step then hides it and fires "Died" (the ink bursts out of it). A submerged squid pops
					-- at once: posed in the Dead state, it would surface (and leave its wall) for the swell
					self._deathT = 0
					swelling = true
				else
					pushEvent(self, "Died")
				end
			end
			if not swelling then
				self._gesture = nil
				self._frame.KidPresence, self._frame.SquidPresence = 0, 0
			end
		elseif oldShown == "None" then
			-- (Re)appearing: pop in; a respawn also gets the spawn-protection flash.
			self._gesture = nil
			local rest = GestureCurves.restShape(newShown == "Kid")
			local frame = self._frame
			frame.KidPresence, frame.KidScaleY, frame.KidOffsetY = rest.KidPresence, 1, 0
			frame.SquidPresence, frame.SquidScaleY, frame.SquidOffsetY = rest.SquidPresence, 1, 0
			if self._initialized then
				self._spawnT = 0
				pushEvent(self, "Spawned")
				if oldId == ID.Respawning or oldId == ID.Dead then
					self._flashT = SPAWN.FlashDuration
				end
			end
		else
			-- Kid <-> squid: the gameplay form is already the new one; animate the crossover.
			startFormSwap(self, newShown, oldId)
		end
		if not swelling then
			self.Shown = newShown
		end
	end

	if newId == ID.DodgeRoll then
		-- (Chat 28) a roll the local "Dodge" action already started keeps going (no restart hitch)
		if self._rollT < 0 or self._rollT > KID.RollDuration * 0.5 then
			self._rollT = 0
			local flat = Vector3.new(self.Velocity.X, 0, self.Velocity.Z)
			self._rollDir = if flat.Magnitude > 2 then flat.Unit else Vector3.new(-math.sin(self._yaw), 0, -math.cos(self._yaw))
		end
	elseif oldId == ID.DodgeRoll then
		self._rollT = -1
	end
	if not newInfo.CanFire then
		self._aimTimer = 0
		self._rolling = false -- (Chat 28) weapon holds end with the ability to fire
		self._spinning = false
		self._sliding = false -- (GameplayNew slide) a squid / roll / death ends the skid
		endInspect(self, not newInfo.Alive) -- (2026-10-10, gun inspect) so does the inspect; death snaps
	end
	if not oldInfo.Alive and newInfo.Alive then
		self._squash, self._squashV = 0, 0
		self._crouch, self._crouchV = 0, 0
	end
end

--[[
	(2026-11-11, third-person polish; CharacterVisualConfig.Polish.Recoil; the user: "Adding recoil to all the weapons")
	One shot's kick on the body: springs for the muzzle's rise, the punch back toward the shoulder and a small sideways
	jump, sized and timed by the gun's strength, 0..1. The strength is the shot's own when the action carries it
	("Fire" { Recoil = { Strength } }: WeaponController's local shots, from the shared recoil model), else the held
	gun's (SetRecoilStrength: remote players and bots). A light gun kicks small and fast, a heavy one big and slow
	(INKWAVE's per-weapon recoil springs: shooter 6.5 Hz, blaster 3.4 Hz). The sideways jump alternates shot by shot:
	no random numbers, so every viewer and every run sees the same. False: the part is off or the gun is unknown (the
	caller then plays the old kick, the same for every gun).
]]
local function kickShot(self: PuppetAnimator, data: { [string]: any }?): boolean
	local c = RECOIL
	if c == nil then
		return false
	end
	local strength = self._recoilStrength
	local shot = if data ~= nil then data.Recoil else nil
	if type(shot) == "table" and type(shot.Strength) == "number" and shot.Strength == shot.Strength then
		strength = shot.Strength
	elseif type(shot) == "number" and shot == shot then
		strength = shot
	end
	if strength == nil or strength <= 0 then
		return false
	end
	local heavy = clamp01((strength - c.LightAt) / (1 - c.LightAt)) ^ c.Curve
	local light = clamp01(strength / c.LightAt) -- under LightAt the smallest kick fades out with the strength
	local omega = TAU * MathUtil.lerp(c.Hz[1], c.Hz[2], heavy)
	local gain = c.ImpulseGain * omega * light
	self._kickOmega = omega
	self._kickZeta = MathUtil.lerp(c.Zeta[1], c.Zeta[2], heavy)
	self._kickTorso = MathUtil.lerp(c.Torso[1], c.Torso[2], heavy)
	self._kickHead = MathUtil.lerp(c.Head[1], c.Head[2], heavy)
	self._riseV += MathUtil.lerp(c.Kick[1], c.Kick[2], heavy) * gain
	self._backV += MathUtil.lerp(c.Back[1], c.Back[2], heavy) * gain
	self._kickSign = -self._kickSign
	self._sideKickV += self._kickSign * MathUtil.lerp(c.Jitter[1], c.Jitter[2], heavy) * gain
	return true
end
-- Cosmetic actions reported by other systems (weapons, bombs, damage feedback).
function PuppetAnimator.PlayAction(self: PuppetAnimator, action: Action, data: { [string]: any }?)
	if action == "Fire" then
		self._aimTimer = KID.AimHold
		self._lastShotT = self.Time -- (2026-11-11, third-person polish) sustained fire leans into the gun
		-- (2026-11-11) the gun's own kick (kickShot) in place of one impulse for every gun
		if not kickShot(self, data) then
			self._recoilV += KID.RecoilImpulse
		end
		endInspect(self, true) -- (2026-10-10, gun inspect) the shot leaves the gun in the hold, this frame
	elseif action == "AimStart" then
		self._aimHeld = true
		endInspect(self, true) -- (2026-10-10, gun inspect) a zoom / charge aims from the hold at once
	elseif action == "AimEnd" then
		self._aimHeld = false
		self._aimTimer = math.max(self._aimTimer, KID.AimHold * 0.5)
	elseif action == "ThrowWindup" then
		self._throwHeld = true
		self._throwHeldT = 0
		endInspect(self, false) -- (2026-10-10, gun inspect)
	elseif action == "Throw" then
		self._throwHeld = false
		self.Kid.ThrowTime = 0
	elseif action == "ThrowCancel" then
		self._throwHeld = false
	elseif action == "Inspect" then
		-- (2026-10-10, gun inspect) start (or restart) the inspect Elapsed s in
		local elapsed = if data ~= nil then data.Elapsed else nil
		-- (2026-11-10, weapon inspect build) Preset = the Showcase preset (none: the Classic motion), Weapon = the held
		-- gun's id, Hold = true pins the clock at Elapsed until the next "Inspect", Sway / SwayT = the hold's sway
		local preset = if data ~= nil and type(data.Preset) == "string" and InspectShow.Presets[data.Preset] ~= nil
			then data.Preset
			else nil
		startInspect(
			self,
			if type(elapsed) == "number" then elapsed else 0,
			preset,
			if data ~= nil and type(data.Weapon) == "string" then data.Weapon else nil,
			data ~= nil and data.Hold == true
		)
		self._inspectSway = if data ~= nil and type(data.Sway) == "number" then data.Sway else 0
		self._inspectSwayT = if data ~= nil and type(data.SwayT) == "number" then data.SwayT else 0
		-- (2026-11-11, weapon inspect in third person) Face = the world yaw the body turns to while it shows the gun
		-- (the sender's own 3RD PERSON view; none = it keeps, or goes back to, its real facing)
		local face = if data ~= nil then data.Face else nil
		self._showFace = if type(face) == "number" and face == face then face else nil
		self._showOut = SHOW_TURN_OUT
	elseif action == "InspectEnd" then
		endInspect(self, data ~= nil and data.Snap == true) -- (2026-10-10, gun inspect)
	elseif action == "Melee" then
		-- (2026-10-14, GameplayNew quick melee) the gun-butt swing from Elapsed s (MeleeMotion; a remote one seen late
		-- starts part-way); it takes the gun out of an inspect at once, like a shot
		local elapsed = if data ~= nil then data.Elapsed else nil
		self._meleeT = if type(elapsed) == "number" and elapsed == elapsed then math.max(elapsed, 0) else 0
		endInspect(self, true)
	elseif action == "Dodge" then
		endInspect(self, false) -- (2026-10-10, gun inspect)
		-- (Chat 28) the local dodge starts its tumble now; the replicated DodgeRoll state continues it
		if self._rollT < 0 or self._rollT > KID.RollDuration * 0.5 then
			self._rollT = 0
			local direction = if data ~= nil then data.Direction else nil
			local flat = if typeof(direction) == "Vector3" then Vector3.new(direction.X, 0, direction.Z) else Vector3.zero
			if flat.Magnitude > 0.1 then
				self._rollDir = flat.Unit
			else
				local velocity = Vector3.new(self.Velocity.X, 0, self.Velocity.Z)
				self._rollDir = if velocity.Magnitude > 2
					then velocity.Unit
					else Vector3.new(-math.sin(self._yaw), 0, -math.cos(self._yaw))
			end
		end
	elseif action == "Roll" then
		self._rolling = not (data ~= nil and data.Active == false)
	elseif action == "Spin" then
		self._spinning = not (data ~= nil and data.Active == false)
	elseif action == "Slide" then
		self._sliding = not (data ~= nil and data.Active == false) -- (GameplayNew slide 2026-10-14)
	elseif action == "Flick" then
		-- the roller's overhead swing: the throw arm arc plus a forward snap
		self.Kid.ThrowTime = 0
		self._recoilV += KID.RecoilImpulse
		endInspect(self, true) -- (2026-10-10, gun inspect) a roller's shot, like "Fire"
	elseif action == "SpecialLeap" then
		self._leapT = 0
		self._slamT = -1
		endInspect(self, false) -- (2026-10-10, gun inspect)
	elseif action == "SpecialSlam" then
		self._slamT = 0
		endInspect(self, false) -- (2026-10-10, gun inspect)
	elseif action == "Flinch" then
		local amount = if data and type(data.Amount) == "number" then data.Amount else 25
		local strength = clamp(amount * KID.FlinchPerDamage, 0.15, 1.5)
		local from = if data and typeof(data.From) == "Vector3" then data.From :: Vector3 else nil
		local back, side = 1, 0
		if from ~= nil then
			local offset = Vector3.new(from.X - self.Feet.X, 0, from.Z - self.Feet.Z)
			if offset.Magnitude > 0.1 then
				local dir = offset.Unit
				local forward = Vector3.new(-math.sin(self._yaw), 0, -math.cos(self._yaw))
				local right = Vector3.new(math.cos(self._yaw), 0, -math.sin(self._yaw))
				back = dir:Dot(forward) -- hit from the front knocks the torso back
				side = -dir:Dot(right) -- ... and away from the attacker's side
			end
		end
		self._flinchV += KID.FlinchImpulse * strength * back
		self._flinchSideV += KID.FlinchImpulse * strength * side
	end
end

-- (2026-10-10, gun inspect) Whether the inspect motion plays (a cancel's fade-out does not count) and the time the
-- next Step shows (seconds; 0 when it does not play).
function PuppetAnimator.GetInspect(self: PuppetAnimator): (boolean, number)
	local t = self._inspectT
	if t >= 0 and t < InspectShow.duration(self._inspectPreset) then
		return true, t
	end
	return false, 0
end

function PuppetAnimator.SetEmote(self: PuppetAnimator, emote: KidPoser.EmoteKind)
	if self.Kid.Emote ~= emote then
		self.Kid.Emote = emote
		self._emoteT = 0
	end
end

--[[
	Plays the (re)appearance pop, plus the spawn-protection flash when `flash` is true. The
	controller calls it when a combatant gets a new character shortly after losing its previous one
	(a respawn through a new character model), which state transitions alone cannot see.
]]
function PuppetAnimator.PlaySpawn(self: PuppetAnimator, flash: boolean)
	self._spawnT = 0
	if flash then
		self._flashT = SPAWN.FlashDuration
	end
	pushEvent(self, "Spawned")
end

--[[
	Replicated spawn protection (record attribute SpawnProtected, GAMEPLAY Q5): while it is known,
	the 6 Hz flash follows it exactly and starts "on"; nil falls back to the inferred flash after a
	respawn.
]]
function PuppetAnimator.SetSpawnProtected(self: PuppetAnimator, protected: boolean?)
	if protected == true and self._protected ~= true then
		self._protectedT = 0
	end
	self._protected = protected
end

-- (2026-11-11, third-person polish) The held gun's kick strength (0..1; nil = unknown: the old kick), for "Fire"
-- actions that carry none (remote players, bots). The puppet sets it with the held weapon model (Puppet.SetWeaponModel).
function PuppetAnimator.SetRecoilStrength(self: PuppetAnimator, strength: number?)
	self._recoilStrength = if type(strength) == "number" and strength == strength then math.clamp(strength, 0, 1.5) else nil
end
function PuppetAnimator.SetInkFill(self: PuppetAnimator, fill: number)
	self._inkTarget = clamp01(fill)
end

--[[
	Jump stretch and tank bounce. Called by the air detection when the root rises, or directly for
	the local player from MovementController.Jumped (exact timing); either way a jump is only played
	once per air phase.
]]
function PuppetAnimator.TriggerJump(self: PuppetAnimator)
	if self.Time - self._lastJumpTime < KID.JumpWindow then
		return
	end
	self._lastJumpTime = self.Time
	self._jumpDone = true
	self._jumpWindow = 0
	self._squashV += KID.JumpStretchImpulse
	self._tankV += KID.TankJumpKick
	pushEvent(self, "Jumped")
end

local function land(self: PuppetAnimator, speed: number)
	local amplitude = AnimMath.landingAmplitude(speed)
	local full = if speed >= KID.LandFxSpeed then 1 else 0.45
	amplitude *= full
	self._squashV += KID.LandSquashImpulse * amplitude
	self._crouch = math.max(self._crouch, KID.LandCrouch * amplitude)
	self._tankV += KID.TankLandKick * amplitude
	self.EventData.LandSpeed = speed
	pushEvent(self, "Landed")
end

local function trackRoot(self: PuppetAnimator, input: Input, dt: number)
	local rootCFrame = input.RootCFrame
	local feet = rootCFrame.Position - Vector3.new(0, input.FeetOffset - FOLLOW.RootBottomOffset, 0)
	local look = rootCFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	local newYaw = self._yaw
	if flatLook.Magnitude > 0.2 then
		newYaw = math.atan2(-flatLook.X, -flatLook.Z)
	end

	local teleported = not self._hasTrack or (feet - self._lastFeet).Magnitude > FOLLOW.TeleportDistance
	if teleported or dt <= 0 then
		self._hasTrack = true
		self.Velocity = Vector3.zero
		self._vy = 0
		self._vyFast = 0
		self._accel = Vector3.zero
		self._smoothY, self._smoothYV = 0, 0
		self._yawRate = 0
	else
		local raw = (feet - self._lastFeet) / dt
		-- smoothY (INKWAVE visual step smoothing): a grounded height pop that the vertical speed does
		-- not explain (a curb or step, not a ramp) is absorbed visually and sprung back. The velocity
		-- estimate may only move a bounded amount toward the pop, so a real ramp is learned within a
		-- few frames while a one-frame step does not leave a fake vertical speed behind.
		local pop = (feet.Y - self._lastFeet.Y) - self._vy * dt
		if classOf(self._stateId, self._vy) == "Ground" and not self._inAir and math.abs(pop) > KID.SmoothYThreshold then
			self._smoothY = clamp(self._smoothY - pop, -KID.SmoothYClamp, KID.SmoothYClamp)
			local limit = KID.SmoothYThreshold / dt
			raw = Vector3.new(raw.X, self._vy + clamp(raw.Y - self._vy, -limit, limit), raw.Z)
		end
		local previous = self.Velocity
		self.Velocity = previous:Lerp(raw, 1 - math.exp(-FOLLOW.VelocityLambda * dt))
		self._vy = damp(self._vy, raw.Y, FOLLOW.VerticalLambda, dt)
		self._vyFast = damp(self._vyFast, raw.Y, FOLLOW.FastVerticalLambda, dt)
		self._accel = self._accel:Lerp((self.Velocity - previous) / dt, 1 - math.exp(-12 * dt))
		self._yawRate = damp(self._yawRate, MathUtil.wrapAngle(newYaw - self._yaw) / dt, 12, dt)
	end
	self._smoothY, self._smoothYV = springCritical(self._smoothY, self._smoothYV, 0, KID.SmoothYOmega, dt)
	self._yaw = newYaw
	self._lastFeet = feet
	self.Feet = feet
end

local function updateAirGround(self: PuppetAnimator, dt: number)
	local class = classOf(self._stateId, self._vy)
	if class == "Air" then
		if not self._inAir then
			self._inAir = true
			self._landSpeed = 0
			self._jumpWindow = KID.JumpWindow
			-- A jump the local controller already reported must not play twice.
			self._jumpDone = self.Time - self._lastJumpTime < KID.JumpWindow
		end
		self._settleT = 0
	elseif class == "Ground" then
		if self._inAir then
			-- Wait for the (interpolated) root to actually stop falling before landing.
			self._settleT += dt
			if self._vyFast > KID.GroundedSettleVy or self._settleT >= KID.GroundedSettleMax then
				self._inAir = false
				self._settleT = 0
				land(self, self._landSpeed)
			end
		end
	else
		self._inAir = false
		self._settleT = 0
	end
	if self._inAir then
		self._landSpeed = math.max(self._landSpeed, -self._vyFast)
		if not self._jumpDone then
			self._jumpWindow -= dt
			if self._vyFast > KID.JumpMinVy then
				PuppetAnimator.TriggerJump(self)
			elseif self._jumpWindow <= 0 then
				self._jumpDone = true -- walked off a ledge: no jump stretch
			end
		end
	end
end

-- Springs of the kid form only (skipped while the kid is not shown).
local function updateKidSprings(self: PuppetAnimator, dt: number)
	if self._crouch ~= 0 or self._crouchV ~= 0 then
		self._crouch, self._crouchV = springCritical(self._crouch, self._crouchV, 0, KID.CrouchOmega, dt)
		if math.abs(self._crouch) < 1e-4 and math.abs(self._crouchV) < 1e-3 then
			self._crouch, self._crouchV = 0, 0
		end
	end
	self._recoil, self._recoilV = settle(self._recoil, self._recoilV, KID.RecoilOmega, KID.RecoilZeta, dt)
	self._flinch, self._flinchV = settle(self._flinch, self._flinchV, KID.FlinchOmega, KID.FlinchZeta, dt)
	self._flinchSide, self._flinchSideV = settle(self._flinchSide, self._flinchSideV, KID.FlinchOmega, KID.FlinchZeta, dt)
	self._tank, self._tankV = settle(self._tank, self._tankV, KID.TankOmega, KID.TankZeta, dt)
	-- (2026-11-11, third-person polish) the gun's kick: under-damped springs back to rest (nothing to do at rest)
	if self._rise ~= 0 or self._riseV ~= 0 or self._back ~= 0 or self._backV ~= 0 or self._sideKick ~= 0 or self._sideKickV ~= 0 then
		local omega, zeta = self._kickOmega, self._kickZeta
		self._rise, self._riseV = settle(self._rise, self._riseV, omega, zeta, dt)
		self._back, self._backV = settle(self._back, self._backV, omega, zeta, dt)
		self._sideKick, self._sideKickV = settle(self._sideKick, self._sideKickV, omega * 1.3, 0.5, dt)
	end
end

local function updateSquidSprings(self: PuppetAnimator, dt: number)
	local accel = self._accel
	local accelForward = -accel.X * math.sin(self._yaw) - accel.Z * math.cos(self._yaw)
	local trailTarget = clamp(accelForward * 0.004, -0.3, 0.5)
	self._trail, self._trailV = springDamped(self._trail, self._trailV, trailTarget, 12, 0.35, dt)
end

local function updateKidParams(self: PuppetAnimator, input: Input, dt: number, horizontalSpeed: number)
	local kid = self.Kid
	-- (GameplayNew slide 2026-10-14) "Slide": a low skid (SlideConfig.Pose): the gait, the lean and the footsteps see the
	-- speed fade out (the legs stop striding), the knees bend and the body tilts back
	self._slide = damp(self._slide, if self._sliding and not self._inAir then 1 else 0, SLIDE_POSE.Rate, dt)
	horizontalSpeed *= 1 - self._slide
	local info = self._info
	local stateId = self._stateId
	kid.Time = self.Time
	kid.Speed = horizontalSpeed
	-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Run) the travel direction in the body's frame, for the
	-- legs (Gait.travel): kept while the body barely moves, smoothed so a change of direction crosses over
	local run = RUN
	if run ~= nil then
		local velocity = self.Velocity
		local travel = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
		if travel > run.MinSpeed then
			local sinYaw, cosYaw = math.sin(self._yaw), math.cos(self._yaw)
			local alpha = 1 - math.exp(-run.DirectionRate * dt)
			self._dirF += ((-velocity.X * sinYaw - velocity.Z * cosYaw) / travel - self._dirF) * alpha
			self._dirS += ((velocity.X * cosYaw - velocity.Z * sinYaw) / travel - self._dirS) * alpha
		end
		kid.MoveForward, kid.MoveSide = self._dirF, self._dirS
	else
		kid.MoveForward, kid.MoveSide = nil, nil
	end
	local groundedTarget = if self._inAir then 0 else 1
	self._grounded = damp(self._grounded, groundedTarget, 20, dt)
	kid.Grounded = self._grounded
	if not self._inAir and info.Form == "Kid" then
		local before = kid.GaitPhase
		kid.GaitPhase = Gait.advance(before, horizontalSpeed, dt, CFG.Gait)
		-- (Chat 28) "Footstep": a heel strikes when its thigh reaches the front of the swing (left leg
		-- phase 0.25, right 0.75: Gait.pose); audio / FX follow the real foot contacts.
		if horizontalSpeed >= KID.FootstepMinSpeed and self.Shown == "Kid" and stateId ~= ID.DodgeRoll then
			local foot: string? = nil
			if crossed(before, kid.GaitPhase, 0.25) then
				foot = "L"
			elseif crossed(before, kid.GaitPhase, 0.75) then
				foot = "R"
			end
			if foot ~= nil then
				local right = Vector3.new(math.cos(self._yaw), 0, -math.sin(self._yaw))
				self.EventData.Foot = foot
				self.EventData.FootPosition = self.Feet + right * (if foot == "L" then -KID.FootSpacing else KID.FootSpacing)
				self.EventData.FootSpeed = horizontalSpeed
				pushEvent(self, "Footstep")
			end
		end
	end
	kid.AirRise = clamp(self._vy / KID.AirRiseSpeed, -1, 1)
	-- (Chat 28) "Spin": the splatling brace (a slight knee bend while spinning / streaming)
	self._spinBrace = damp(self._spinBrace, if self._spinning then KID.SpinCrouch else 0, 10, dt)
	kid.Crouch = math.max(clamp01(self._crouch), self._spinBrace, self._slide * SLIDE_POSE.Crouch)

	-- Whole-body lean into speed/acceleration and bank into turns (grounded kid only).
	local forward = Vector3.new(-math.sin(self._yaw), 0, -math.cos(self._yaw))
	local speed01 = clamp01(horizontalSpeed / CFG.Gait.RunSpeed)
	local leanTarget, bankTarget = 0, 0
	local kickTarget = 0 -- (2026-11-11, third-person polish) the acceleration's lean, on its own spring
	if not self._inAir and stateId ~= ID.DodgeRoll then
		if run ~= nil then
			-- (2026-11-11) the lean follows the travel: less while aiming, backward on a backpedal (INKWAVE: 55 % less,
			-- x -0.3); a burst or a brake rocks the body on a spring; a strafe banks into its direction
			local back = MathUtil.smoothstep(-0.1, 0.7, -self._dirF)
			local drive = (1 - (1 - run.BackLean) * back) * (1 - (1 - run.AimLean) * clamp01(kid.AimBlend))
			leanTarget = speed01 * KID.LeanPerSpeed * drive
			kickTarget = clamp(self._accel:Dot(forward) * run.AccelLean, run.AccelLeanMin, run.AccelLeanMax)
			bankTarget = clamp(self._yawRate * horizontalSpeed * KID.BankPerTurn, -KID.MaxBank, KID.MaxBank)
				- run.StrafeBank * self._dirS * speed01
		else
			leanTarget = speed01 * KID.LeanPerSpeed + clamp(self._accel:Dot(forward) * KID.LeanPerAccel, -0.08, 0.15)
			bankTarget = clamp(self._yawRate * horizontalSpeed * KID.BankPerTurn, -KID.MaxBank, KID.MaxBank)
		end
		if self._rolling and info.Form == "Kid" then
			leanTarget += KID.RollerLean -- (Chat 28) "Roll": pushing the roller drum
		end
		leanTarget += self._slide * SLIDE_POSE.Lean -- (GameplayNew slide) leaning back into the skid
	end
	self._lean = damp(self._lean, clamp(leanTarget, -KID.MaxLean, KID.MaxLean), KID.LeanLambda, dt)
	self._bank = damp(self._bank, bankTarget, KID.LeanLambda, dt)
	if run ~= nil then
		self._leanKick, self._leanKickV =
			springDamped(self._leanKick, self._leanKickV, kickTarget, TAU * run.AccelHz, run.AccelZeta, dt)
		kid.LeanForward = clamp(self._lean + self._leanKick, -KID.MaxLean, KID.MaxLean)
	else
		kid.LeanForward = self._lean
	end
	kid.EnemyInk = damp(kid.EnemyInk, if stateId == ID.KidEnemyInk then 1 else 0, 12, dt)

	-- Aim: recent shots / held aim raise the weapon; the head always follows the aim a bit.
	self._aimTimer = math.max(0, self._aimTimer - dt)
	local aiming = (self._aimTimer > 0 or self._aimHeld) and info.Form == "Kid" and stateId ~= ID.DodgeRoll
	kid.AimBlend = damp(kid.AimBlend, if aiming then 1 else 0, KID.AimLambda, dt)
	-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Shoot) the firing stance comes up with the aim (a
	-- shot, a zoom, a charge; not the inspect's arm hold below), and sustained fire leans into the gun
	local shoot = SHOOT
	if shoot ~= nil then
		local firing = aiming and self.Time - self._lastShotT < shoot.FireWindow
		self._fireHold = damp(self._fireHold, if firing then 1 else 0, if firing then shoot.FireHoldIn else shoot.FireHoldOut, dt)
		-- (2026-11-12, the on-screen check) its own blend: Kid.AimBlend is raised by the inspect's arm hold further down
		-- and kept from frame to frame, so the stance leaked into a weapon inspect (the body leaned while showing the gun)
		self._brace = damp(self._brace, if aiming then 1 else 0, KID.AimLambda, dt)
		kid.Brace, kid.FireHold = self._brace, self._fireHold
	else
		kid.Brace, kid.FireHold = nil, nil
	end
	kid.AimPitch = input.AimPitch or 0
	kid.AimYaw = if input.AimYaw ~= nil then MathUtil.wrapAngle(input.AimYaw - self._yaw) else 0
	kid.Recoil = self._recoil
	-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Recoil) the gun's own kick (kickShot), for KidPoser
	-- and the puppet's gun-in-hand turn
	local kick = RECOIL
	if kick ~= nil then
		kid.RecoilRise = clamp(self._rise, -kick.MaxRise * 0.35, kick.MaxRise)
		kid.RecoilBack = clamp(self._back, -kick.MaxBack * 0.35, kick.MaxBack)
		kid.RecoilSide = self._sideKick
		kid.RecoilTorso, kid.RecoilHead = self._kickTorso, self._kickHead
	else
		kid.RecoilRise, kid.RecoilBack, kid.RecoilSide, kid.RecoilTorso, kid.RecoilHead = nil, nil, nil, nil, nil
	end
	-- (2026-10-10, gun inspect) the inspect holds the arm up by its weight (its own hold, not _aimHeld), takes the aim
	-- toward its angles and turns the held gun (CharacterVisualController applies Kid.InspectGun)
	local inspect = stepInspect(self, dt)
	local inspectWeight = inspect.Weight
	if inspectWeight > 0 then
		kid.AimBlend = math.max(kid.AimBlend, inspectWeight)
		kid.AimPitch += (inspect.AimPitch - kid.AimPitch) * inspectWeight
		kid.AimYaw += (inspect.AimYaw - kid.AimYaw) * inspectWeight
	end
	kid.InspectGun = inspect.Gun
	kid.InspectView = inspect.View -- (2026-10-10, first person) CharacterVisualController hands it to ViewGun
	kid.InspectWeight = inspectWeight -- (2026-10-11, walk anim polish) the free hand lets go of the turning gun
	-- (2026-11-10, weapon inspect build) the Showcase inspect (Shared/Characters/InspectShow): the chest hold's weight for
	-- the puppet's reach and the head, and what the first-person arms rig plays (FpsViewModel samples the motion itself
	-- at InspectElapsed; InspectFade takes a blended cancel back to the hip)
	local showPreset = self._inspectPreset
	if showPreset ~= nil then
		local playing = self._inspectT >= 0
		if playing or self._inspectFrom ~= nil then
			local fade = 1
			if not playing then
				local w = clamp01(self._inspectFadeT / self._inspectFadeTime)
				fade = 1 - w * w * (3 - 2 * w)
			end
			kid.InspectShow = inspectWeight
			kid.InspectLeft = self._inspectLeft
			kid.InspectLook = SHOWCASE.Chest.HeadTip * inspectWeight
			kid.InspectElapsed = self._inspectShowT
			kid.InspectFade = fade
			kid.InspectPreset = showPreset
			kid.InspectSway = self._inspectSway
			kid.InspectSwayT = self._inspectSwayT
		else
			clearShow(self) -- played out, or its fade is over
		end
	elseif kid.InspectFade ~= 0 or kid.InspectShow ~= 0 then
		clearShow(self) -- the Classic motion took over
	end
	-- (2026-10-14, GameplayNew quick melee) the swing rides the same gun channels (CharacterVisualController turns the
	-- held gun in the hand by Kid.InspectGun and hands Kid.InspectView to the first-person ViewGun), holds the arm up in
	-- the aim pose, twists the aim and lets the free hand go (KidPoser's two-handed hold); it ends with the kid form
	local meleeT = self._meleeT
	if meleeT >= 0 then
		if meleeT >= MeleeMotion.Duration or info.Form ~= "Kid" then
			self._meleeT = -1
		else
			local swing = MeleeMotion.sample(meleeT)
			self._meleeT = meleeT + dt
			kid.AimBlend = math.max(kid.AimBlend, swing.Weight)
			kid.AimPitch += swing.Pitch * swing.Weight
			kid.AimYaw += swing.Yaw * swing.Weight
			kid.InspectGun = kid.InspectGun * swing.Gun
			kid.InspectView = kid.InspectView * swing.View
			kid.InspectWeight = math.max(kid.InspectWeight, swing.Weight) -- the free hand lets go of the swinging gun
		end
	end

	if kid.ThrowTime >= 0 then
		kid.ThrowTime += dt
		if kid.ThrowTime > KID.ThrowDuration then
			kid.ThrowTime = -1
		end
	end
	if self._throwHeld then
		self._throwHeldT += dt
		if self._throwHeldT > KID.ThrowWindupTimeout then
			self._throwHeld = false
		end
	end
	kid.ThrowHold = damp(kid.ThrowHold, if self._throwHeld then 1 else 0, 18, dt)

	local special = stateId == ID.SpecialLocked
	-- (Chat 28) "SpecialLeap" / "SpecialSlam" (Tidal Slam Rise / Slam events) hold the poses
	-- explicitly; they end with the special (a short grace covers an action that beats the state).
	local leaping, slamming = false, false
	if self._leapT >= 0 then
		self._leapT += dt
		leaping = self._leapT < KID.SpecialLeapHold and (special or self._leapT < KID.SpecialActionGrace)
		if not leaping then
			self._leapT = -1
		end
	end
	if self._slamT >= 0 then
		self._slamT += dt
		slamming = self._slamT < KID.SpecialSlamHold and (special or self._slamT < KID.SpecialActionGrace)
		if not slamming then
			self._slamT = -1
		end
	end
	kid.Special = damp(kid.Special, if special or leaping or slamming then 1 else 0, 12, dt)
	local dive = slamming or (special and not leaping and self._vy < -20)
	kid.SpecialDive = damp(kid.SpecialDive, if dive then 1 else 0, if slamming then 18 else 10, dt)

	if self._rollT >= 0 then
		self._rollT += dt
		kid.Roll = clamp01(self._rollT / KID.RollDuration)
		if self._rollT > KID.RollDuration and stateId ~= ID.DodgeRoll then
			self._rollT = -1 -- (Chat 28) a predicted roll the server never confirmed ends on its own
			kid.Roll = -1
		end
	else
		kid.Roll = -1
	end

	if kid.Emote ~= "None" then
		self._emoteT += dt
	end
	kid.EmoteTime = self._emoteT
	kid.Flinch = self._flinch
	kid.FlinchSide = self._flinchSide
	kid.TankBounce = self._tank
	kid.InkFill = damp(kid.InkFill, self._inkTarget, 8, dt)
end

local function squidMode(stateId: number): SquidPoser.Mode
	if stateId == ID.SquidAir then
		return "Air"
	elseif stateId == ID.SquidSwimming then
		return "Swim"
	elseif stateId == ID.SquidWallSwimming then
		return "Wall"
	elseif stateId == ID.SuperJumpCharge then
		return "Charge"
	elseif stateId == ID.SuperJumpTravel then
		return "Travel"
	end
	return "Ground"
end

--[[
	(2026-11-11, third-person polish; CharacterVisualConfig.Polish.Squid; the user: "Polishing Squid animation when
	moving around the different slats of ink") The squid's mode as it is drawn, and whether it is under the surface.
	A swimmer that comes onto bare ground stays under for ExitHold seconds first: a hairline gap between two patches of
	ink (one or two frames of "dry" at swim speed) no longer pops it out and back (the body snapped 33 degrees a frame
	and the swim mound flickered). Any other change (a jump, the kid form, a wall) is shown at once.
]]
local function visualSquid(self: PuppetAnimator, dt: number): (SquidPoser.Mode, boolean)
	local drawn: SquidPoser.Mode = squidMode(self._stateId)
	local under = self._info.Submerged == true
	local polish = SQUID_POLISH
	if polish ~= nil and polish.ExitHold > 0 then
		-- (2026-11-12, round 3: in a bot duel the swim mound and the ghost switched 22 times in 6 s along the edge of
		-- enemy ink) the same hold over a speckle of ENEMY ink (EnemyHold), and a squid that is on the surface dives
		-- only after EnterHold s of swimming (a speckle of its own ink dived it for two or three frames)
		local stateId = self._stateId
		local longest = math.max(polish.ExitHold, polish.EnemyHold or 0)
		if drawn == "Swim" and under then
			self._swimFor += dt
			local enter = polish.EnterHold or 0
			local last = self._visState
			if enter > 0 and self._swimFor < enter and self._swimHold <= 0 and (last == ID.SquidDry or last == ID.SquidEnemyInk) then
				drawn, under = "Ground", false
			else
				self._swimHold = longest
				self._visState = stateId
			end
		else
			self._swimFor = 0
			if self._swimHold > 0 then
				self._swimHold -= dt
				local allowed = if stateId == ID.SquidEnemyInk
					then (polish.EnemyHold or polish.ExitHold)
					elseif stateId == ID.SquidDry then polish.ExitHold
					else 0
				if self._swimHold > 0 and longest - self._swimHold < allowed then
					drawn, under = "Swim", true
				else
					self._swimHold = 0
				end
			end
			if self._swimHold <= 0 then
				self._visState = stateId
			end
		end
	end
	self._visMode, self._visSubmerged = drawn, under
	return drawn, under
end
local function updateSquidParams(self: PuppetAnimator, dt: number, horizontalSpeed: number)
	local squid = self.Squid
	-- (2026-11-11, third-person polish) the mode as drawn (visualSquid, set by Step just before)
	local mode: SquidPoser.Mode = self._visMode or squidMode(self._stateId)
	squid.Time = self.Time
	squid.Mode = mode
	local speed = if mode == "Air" or mode == "Travel" or mode == "Wall" then self.Velocity.Magnitude else horizontalSpeed
	squid.Speed = speed
	self._moving = damp(self._moving, if speed > SQUID.MoveSpeed then 1 else 0, 10, dt)
	squid.Moving = self._moving
	if mode == "Ground" then
		if speed > SQUID.MoveSpeed then
			squid.HopPhase = Gait.advanceHop(squid.HopPhase, speed, dt, SQUID.HopLength)
		elseif squid.HopPhase > 0 then
			-- finish the hop in progress, then rest at phase 0
			local nextPhase = squid.HopPhase + dt * 2.5
			squid.HopPhase = if nextPhase >= 1 then 0 else nextPhase
		end
	end
	local u = clamp01(speed / SQUID.UndulationSpeed)
	squid.Undulation = (squid.Undulation + dt * TAU * MathUtil.lerp(SQUID.UndulationHzMin, SQUID.UndulationHzMax, u)) % (TAU * 64)
	squid.Struggle = damp(squid.Struggle, if self._stateId == ID.SquidEnemyInk then 1 else 0, 12, dt)
	squid.Trail = self._trail
	-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Squid) the swimmer rolls into its turns (INKWAVE
	-- sqRoll); crossing the edge of the ink, the body bounces: a dive squashes it and dips the nose, coming up onto bare
	-- ground stretches it (under-damped springs back to rest)
	local polish = SQUID_POLISH
	if polish ~= nil then
		local bank = if mode == "Swim" then clamp(-self._yawRate * polish.SwimBank, -polish.SwimBankMax, polish.SwimBankMax) else 0
		self._swimRoll = damp(self._swimRoll, bank, polish.SwimBankRate, dt)
		local last = self._edgeMode
		if last ~= mode then
			if last == "Ground" and mode == "Swim" then
				self._edgeV += polish.EdgeDive
				self._nodV += polish.EdgeNod
			elseif last == "Swim" and mode == "Ground" then
				self._edgeV += polish.EdgePop
				self._nodV -= polish.EdgeNod * 0.6
			end
			self._edgeMode = mode
		end
		self._edge, self._edgeV = settle(self._edge, self._edgeV, TAU * polish.EdgeHz, polish.EdgeZeta, dt)
		self._nod, self._nodV = settle(self._nod, self._nodV, TAU * polish.NodHz, polish.NodZeta, dt)
	end
end

-- World placement of the squid form for its current mode (smoothed so mode changes never pop).
local function composeSquid(self: PuppetAnimator, input: Input, dt: number, hopHeight: number): CFrame
	local mode = self.Squid.Mode
	local feet = self.Feet
	local forward = Vector3.new(-math.sin(self._yaw), 0, -math.cos(self._yaw))
	local velocity = self.Velocity
	local targetRot: CFrame = CFrame.Angles(0, self._yaw, 0)
	local pivot = feet + Vector3.new(0, SquidRig.CenterHeight + hopHeight + self._smoothY, 0)

	if mode == "Swim" then
		local rot = orientUp(forward, forward)
		local bob = 0
		if rot then
			targetRot = rot * CFrame.Angles(-SQUID.SwimPitch, 0, 0)
			-- (2026-11-11, third-person polish) the swimmer rolls into its turns, rocks with its stroke and bobs a little
			local polish = SQUID_POLISH
			if polish ~= nil then
				local stroke = math.min(1, velocity.Magnitude / polish.SwimRockSpeed)
				targetRot *= CFrame.Angles(0, self._swimRoll + math.sin(self.Squid.Undulation) * polish.SwimRock * stroke, 0)
				bob = polish.SwimBob * math.sin(5 * self.Time)
			end
		end
		pivot = feet - Vector3.new(0, SQUID.SwimDepth - bob, 0)
	elseif mode == "Air" or mode == "Travel" then
		local speed = velocity.Magnitude
		local w = if mode == "Travel" then 1 else clamp01((speed - SQUID.AirAlignSpeed) / SQUID.AirAlignRange) * SQUID.AirAlignMax
		if speed > 1e-3 and w > 0 then
			local up = UP:Lerp(velocity.Unit, w)
			if up.Magnitude > 1e-3 then
				local rot = orientUp(up.Unit, forward)
				if rot then
					targetRot = rot
				end
			end
		end
	elseif mode == "Wall" then
		local normal = input.WallNormal
		local point = input.WallPoint
		if normal == nil or point == nil then
			normal = -forward
			point = feet + Vector3.new(0, SquidRig.CenterHeight, 0) + forward * CFG.Squid.WallProbeDistance * 0.34
		end
		local n = (normal :: Vector3).Unit
		local up = UP - n * UP:Dot(n)
		up = if up.Magnitude > 1e-3 then up.Unit else forward
		-- climbing sideways tilts the body toward the travel direction
		local along = velocity - n * velocity:Dot(n)
		if along.Magnitude > 4 and math.abs(along.Unit:Dot(up)) < 0.7 then
			up = up:Lerp(along.Unit, 0.45).Unit
		end
		local back = -n
		local right = up:Cross(back)
		if right.Magnitude > 1e-3 then
			targetRot = CFrame.fromMatrix(Vector3.zero, right.Unit, up, back)
		end
		pivot = (point :: Vector3) - n * (SquidRig.BodyDepth * (SQUID.WallInset - 0.5))
	end

	-- (2026-11-11, third-person polish) on bare ground each hop tips the nose forward at take-off and back for the landing
	-- (INKWAVE: 0.3 cos(pi air) - 0.1); standing still it sways a little
	if mode == "Ground" and SQUID_POLISH ~= nil then
		local polish = SQUID_POLISH
		local moving = self.Squid.Moving
		local air = clamp01((AnimMath.frac(self.Squid.HopPhase) - 0.18) / 0.68)
		local tilt = (polish.HopTilt * math.cos(math.pi * air) + polish.HopTiltBias) * moving
		targetRot *= CFrame.Angles(-tilt, 0, polish.IdleSway * math.sin(2.3 * self.Time) * (1 - moving))
	end
	local alpha = 1 - math.exp(-SQUID.PoseLambda * dt)
	self._squidRot = self._squidRot:Lerp(targetRot, alpha)
	local smoothedPivot = self._squidPivot
	if smoothedPivot == nil or (smoothedPivot - pivot).Magnitude > FOLLOW.TeleportDistance then
		smoothedPivot = pivot
	else
		-- Follow tightly (the root moves fast); only mode offsets are eased.
		smoothedPivot = smoothedPivot:Lerp(pivot, 1 - math.exp(-40 * dt))
	end
	self._squidPivot = smoothedPivot
	-- (2026-11-11, third-person polish) the ink-edge nod rides on top of the smoothed pose (its spring is its own ease)
	local nod = if SQUID_POLISH ~= nil then self._nod else 0
	if nod ~= 0 then
		return CFrame.new(smoothedPivot :: Vector3) * self._squidRot * CFrame.Angles(-nod, 0, 0) * CFrame.new(0, -SquidRig.CenterHeight, 0)
	end
	return CFrame.new(smoothedPivot :: Vector3) * self._squidRot * CFrame.new(0, -SquidRig.CenterHeight, 0)
end

function PuppetAnimator.Step(self: PuppetAnimator, input: Input)
	local dt = clamp(input.Dt, 0, FOLLOW.MaxDt)
	self.Time += dt
	table.clear(self.Events)
	table.clear(self.EventData)
	for _, event in self._pending do
		table.insert(self.Events, event)
	end
	table.clear(self._pending)
	self._stepping = true

	local stateId = input.StateId
	if CharacterState.IsValidId(stateId) and stateId ~= self._stateId then
		onStateChanged(self, stateId, self._stateId)
	end
	-- (Chat 28) INKWAVE (actor.js:744): a super-jump flight shows the kid form from 82 % of the flight
	if self._stateId == ID.SuperJumpTravel and self.Shown ~= "None" then
		local progress = input.FlightProgress
		local want: ShownForm = if progress ~= nil and progress >= CFG.SuperJump.KidFormAt then "Kid" else "Squid"
		if want ~= self.Shown then
			startFormSwap(self, want, self._stateId)
			self.Shown = want
		end
	end
	-- (death goo) the swell before the pop: over after DEATH.SwellTime, or at once without a root to draw
	local swellT = self._deathT
	if swellT ~= nil then
		swellT += dt
		self._deathT = swellT
		if self._stateId ~= ID.Dead then
			finishSwell(self, false) -- alive again already (never in play): the ink still bursts
		elseif swellT >= DEATH.SwellTime or not input.HasRoot then
			finishSwell(self, true)
		end
	end
	self._initialized = true

	if not input.HasRoot then
		self.Hidden = true
		self.KidVisible, self.SquidVisible, self.MoundVisible = false, false, false
		self._hasTrack = false
		self._stepping = false
		return
	end

	trackRoot(self, input, dt)
	updateAirGround(self, dt)
	self._squash, self._squashV = settle(self._squash, self._squashV, KID.SquashOmega, KID.SquashZeta, dt)

	-- Gesture / presence.
	local frame = self._frame
	if self._gesture ~= nil then
		self._gestureT += dt
		local evaluated =
			GestureCurves.evaluate(self._gesture :: GestureCurves.Kind, self._gestureT, self._gestureStart, GESTURE, self._gestureRise)
		self._frame = evaluated
		frame = evaluated
		if evaluated.Done then
			self._gesture = nil
		end
	elseif self.Shown ~= "None" then
		frame.KidPresence = if self.Shown == "Kid" then 1 else 0
		frame.SquidPresence = if self.Shown == "Squid" then 1 else 0
		frame.KidScaleY, frame.SquidScaleY, frame.KidOffsetY, frame.SquidOffsetY = 1, 1, 0, 0
	end
	local spawnScale = 1
	if self._spawnT < SPAWN.PopTime then
		self._spawnT += dt
		spawnScale = math.max(0, AnimMath.easeOutBack(self._spawnT / SPAWN.PopTime, SPAWN.PopOvershoot))
	end
	local swelling = self._deathT
	if swelling ~= nil then
		-- (death goo) puffing up before the pop
		spawnScale *= 1 + DEATH.Swell * AnimMath.easeOut(math.min(1, swelling / DEATH.SwellTime))
	end
	if self._flashT > 0 then
		self._flashT = math.max(0, self._flashT - dt)
	end
	-- 6 Hz flash that starts "on" the moment protection begins
	local protected = self._protected
	if protected ~= nil then
		if protected then
			self.Flash = math.floor(self._protectedT * SPAWN.FlashHz * 2) % 2 == 0
			self._protectedT += dt
		else
			self.Flash = false
		end
	else
		local flashElapsed = SPAWN.FlashDuration - self._flashT
		self.Flash = self._flashT > 0 and math.floor(flashElapsed * SPAWN.FlashHz * 2) % 2 == 0
	end

	local hidden = self.Shown == "None"
	self.Hidden = hidden
	-- (2026-11-11, third-person polish) the squid's mode as drawn: a swimmer stays under over a hairline gap (visualSquid)
	local mode, submerged = visualSquid(self, dt)
	local swimming = submerged and mode == "Swim"
	local walled = submerged and mode == "Wall"

	-- Only the forms that can be seen are animated (a hidden form keeps its last pose).
	local velocity = self.Velocity
	local horizontalSpeed = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	local kidActive = not hidden and (frame.KidPresence > 0 or self.Shown == "Kid")
	local squidActive = not hidden and (frame.SquidPresence > 0 or self.Shown == "Squid")
	if kidActive then
		updateKidSprings(self, dt)
		updateKidParams(self, input, dt, horizontalSpeed)
	elseif self._inspectT >= 0 or self._inspectFrom ~= nil then
		endInspect(self, true) -- (2026-10-10, gun inspect) no kid shows it: the next appearance starts in the hold
	end
	if squidActive then
		updateSquidSprings(self, dt)
		updateSquidParams(self, dt, horizontalSpeed)
	end

	-- Kid placement: feet, step smoothing, gesture dip/rise, lean/bank, dodge-roll tumble.
	local kidPresence = frame.KidPresence * spawnScale
	local squash = 1 + self._squash
	local kidSy = frame.KidScaleY * squash
	self.KidPresence = kidPresence
	self.KidStretch = kidSy
	-- Avatars are posed, not scaled: the stretch (and a pop overshoot) drives KidPoser's shape layer.
	self.Kid.Stretch = (kidSy - 1) + math.max(0, kidPresence - 1)
	self.KidScale = Vector3.new(
		kidPresence * GestureCurves.horizontalScale(kidSy),
		kidPresence * kidSy,
		kidPresence * GestureCurves.horizontalScale(kidSy)
	)
	local feet = self.Feet
	-- (2026-11-11, weapon inspect in third person) the inspecting player's kid turns to the camera (stepShowTurn)
	local showTurn = stepShowTurn(self, dt)
	self.ShowTurn = showTurn
	local kidBase = CFrame.new(feet.X, feet.Y + self._smoothY + frame.KidOffsetY, feet.Z)
		* CFrame.Angles(0, self._yaw + showTurn, 0)
		* CFrame.Angles(-self.Kid.LeanForward, 0, self._bank) -- (2026-11-11) the lean with its acceleration spring
	if self.Kid.Roll >= 0 then
		local localDir = CFrame.Angles(0, self._yaw, 0):VectorToObjectSpace(self._rollDir)
		local axis = UP:Cross(localDir)
		if axis.Magnitude > 1e-3 then
			local angle = TAU * AnimMath.easeInOut(self.Kid.Roll)
			local h = self.RollPivotHeight
			kidBase *= CFrame.new(0, h, 0) * CFrame.fromAxisAngle(axis.Unit, angle) * CFrame.new(0, -h, 0)
		end
	end
	self.KidBase = kidBase
	self.KidVisible = kidActive and kidPresence > 0.02

	-- Squid placement: hop arc and squash, dolphin arcs, swim depth, wall inset.
	local squidPresence = frame.SquidPresence * spawnScale
	local hopHeight, hopSy = 0, 1
	if mode == "Ground" then
		local height01, sy = Gait.hop(self.Squid.HopPhase, SQUID.HopSquashIn, SQUID.HopStretch, SQUID.HopSquashOut)
		hopHeight = SQUID.HopHeight * height01 * self.Squid.Moving
		hopSy = MathUtil.lerp(1, sy, self.Squid.Moving)
		if SQUID_POLISH ~= nil then
			-- (2026-11-11, third-person polish) standing still it breathes (INKWAVE idle bob)
			local breath = SQUID_POLISH.IdleBreath
			hopSy *= 1 + (breath * math.sin(3.1 * self.Time) + breath * 0.34 * math.sin(7.3 * self.Time)) * (1 - self.Squid.Moving)
		end
	elseif mode == "Swim" and SQUID_POLISH ~= nil then
		-- (2026-11-11) a swimmer stretches along its travel with speed (INKWAVE 1 + 0.2 v / 11 m/s)
		hopSy = 1 + SQUID_POLISH.SwimStretch * clamp01(horizontalSpeed / SQUID.SwimSpeed)
	elseif mode == "Air" then
		hopSy = 1 + SQUID.AirStretch * clamp01((self.Velocity.Magnitude - SQUID.AirAlignSpeed) / SQUID.AirAlignRange)
		if SQUID_POLISH ~= nil then
			-- (2026-11-11) a slow hop off a ledge stretches with its fall as well
			hopSy = math.max(hopSy, 1 + math.min(math.abs(self._vy) * SQUID_POLISH.AirStretchPerSpeed, SQUID_POLISH.AirStretchMax))
		end
	elseif mode == "Travel" then
		hopSy = SQUID.TravelStretch
	elseif mode == "Charge" then
		hopSy = 1 - 0.1 * math.abs(math.sin(TAU * 3 * self.Time))
	end
	local squidSy = frame.SquidScaleY * hopSy * squash
	if SQUID_POLISH ~= nil and self._edge ~= 0 then
		-- (2026-11-11, third-person polish) the bounce of crossing the ink's edge
		squidSy *= 1 + clamp(self._edge, -SQUID_POLISH.EdgeMax, SQUID_POLISH.EdgeMax)
	end
	self.SquidScale = Vector3.new(
		squidPresence * GestureCurves.horizontalScale(squidSy),
		squidPresence * squidSy,
		squidPresence * GestureCurves.horizontalScale(squidSy)
	)
	if squidActive then
		self.SquidBase = composeSquid(self, input, dt, hopHeight) * CFrame.new(0, frame.SquidOffsetY, 0)
	else
		self._squidPivot = nil -- re-anchor on the next appearance
		self._edgeMode = nil -- (2026-11-11, third-person polish) the form change itself gets no ink-edge bounce
		self._visState = nil -- (2026-11-12) ... and its first dive does not wait (EnterHold is for a squid on the surface)
	end
	self.SquidGhost = input.IsLocal and (swimming or walled)
	self.SquidEyesHidden = walled and not input.IsLocal
	self.SquidVisible = squidActive and squidPresence > 0.02 and not (swimming and not input.IsLocal)

	-- Mound over a submerged (floor) swimmer: visible to everyone, longer with speed.
	self.MoundVisible = not hidden and swimming and self.Shown == "Squid"
	if self.MoundVisible then
		local flat = Vector3.new(self.Velocity.X, 0, self.Velocity.Z)
		local heading = if flat.Magnitude > 1 then math.atan2(-flat.X, -flat.Z) else self._yaw
		self.MoundLength = math.min(VIS.MoundBaseLength + VIS.MoundLengthPerSpeed * horizontalSpeed, VIS.MoundMaxLength)
		self.MoundCFrame = CFrame.new(feet.X, feet.Y + VIS.MoundLift, feet.Z) * CFrame.Angles(0, heading, 0)
	end
	self._stepping = false
end

return PuppetAnimator
