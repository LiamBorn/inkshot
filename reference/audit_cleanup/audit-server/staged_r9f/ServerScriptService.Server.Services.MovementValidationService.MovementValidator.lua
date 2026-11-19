--!strict
--[[
	MovementValidator — the testable core of MovementValidationService: per-combatant position
	history from server samples, and the sanity checks on client-owned movement.

	  Speed     average horizontal speed over SpeedWindow above the state's envelope
	            (cap * SpeedTolerance + SpeedSlack) for SpeedStrikes consecutive evaluations.
	            The envelope is the largest cap among the current state, states seen within
	            RecentStateWindow (momentum: swim-exit glide, pop-outs), and — while airborne — the
	            envelope carried from the ground (air control keeps momentum).
	  Rise      average upward speed over the window above MaxRiseSpeed (fly/teleport-up).
	  Teleport  a single displacement larger than the envelope allows for the time since the last
	            movement (capped at MaxStall) plus TeleportSlack.
	  Flight    airborne more than HoverMinHeight above the ground for HoverTime without falling
	            HoverMaxDrop (wall swimming and scripted states exempt).
	  Ink       (Chat 06) the server tracks when it last saw friendly ink under the character (ground
	            probe cell, or the service's look-ahead search) and an own-inked wall beside it. A
	            confirmed SquidSwimming / SquidWallSwimming without such support for
	            ValidationConfig.Squid.StateTimeout, or KidGround / SquidDry while the server keeps seeing
	            enemy ink under the feet, is reported (Movement.State) and Observe returns the
	            plausible state to demote to (honest clients converge long before: same grid).
	Server-owned scripted states (Locked profile), dead/respawning combatants and grace windows
	(spawns, server teleports) are never checked. Corrections: the demotion, and (Chat 24B) the pull-back.

	Security fixes (Chat 24B, Documentation/SECURITY.md §4; knobs in SecurityConfig.Validation.Movement):
	  M1  a teleport is pulled back: Observe returns the last validated position (the service moves the
	      root there; it replicates to the owner) and keeps the pull-back pending for CorrectionHold while
	      the client receives it. IsTrusted is false while it is pending and for DistrustSeconds after a
	      teleport, a fast (Medium) speed or rise report or a flight report; GetValidatedPosition is the
	      latest position that passed the checks (a teleported position never does).
	  E   separate teleport budgets: horizontal from the fastest locomotion, vertical from the rise speed
	      (up) and terminal velocity (down), each over the time since the last movement (<= MaxStall).
	  D   the spawn grace "until grounded" lasts at most SpawnGraceCap; grace windows are not judged, but
	      a displacement no locomotion explains still makes the position untrusted (silently).
	  C   KidAir / SquidAir while the server keeps seeing the character grounded is demoted after
	      StateTimeout; the ground envelope carried into the air expires after AirCarrySeconds.
	  B   a submerged / wall state accepted only through the recent-support window no longer refreshes
	      that window (it refreshed itself forever).
	  M2  no Movement.Flight while the root has not moved at all for FrozenSeconds (frozen client).
	  M3  KidHeadroomNear: room for the kid body above a squid that asks to become a kid.
	  (audit 2026-11-13, decision 8; switches ValidationConfig.Movement.GracePullBack / FlightPullBack, ON in WIP)
	  #19 a spawn's grace is judged from the spawn point: a move past the budget for the whole time since the spawn is a
	      teleport, pulled back there (a scripted state or an exemption moves the point along; a jump-pad arc that fits too).
	  #22 a second flight report without touching the ground pulls back to the last grounded position. Bots: never.
	  (audit 2026-11-14, round 8: server_match#50 noclip) switch ValidationConfig.Movement.NoclipCheck, OFF:
	  #50 continuous motion whose straight path passes through solid geometry (SetNoclipProbe; the service's probe is
	      ThroughWall) is a teleport: reported (Movement.Teleport, Medium) and pulled back. Bots, grace windows,
	      exemptions, scripted states and stall catch-ups (more than NoclipMaxGap since the last movement): never.
	  (audit 2026-11-14, round 8b: the bot validation fast path) switch ValidationConfig.Movement.BotFastPath, OFF:
	      a bot's (ServerDriven) sample stops after the base fence. The state bookkeeping, the grounded and spawn windows,
	      the ink support and its demotions, the fence and the position history run as before; the speed, teleport,
	      stall, flight and spawn-grace checks (client-owned motion: a bot's reports go nowhere, the service never pulls
	      it back) do not. SetBotFastPath(on?) sets this validator's copy (nil = the config's).

	State requests: grounded states are accepted within GroundedStateLeniency of the ground, shortly
	after the server saw the character grounded, during grace windows, or — the latency fix — when
	the server-observed fall reaches the ground within GroundContactTime (the replicated position lags
	the client's landing). Submerged states need friendly ink now, at the look-ahead, or within
	InkRecentWindow; wall swimming needs an own-inked, swimmable wall beside the character (or one
	seen within InkRecentWindow).
	Exemptions (movement helper, admin panel 2026-10-08, CONTRACT §6): SetExempt(id, on, reason, now,
	position?) holds a set of reasons per combatant (admin fly). While any reason holds, the combatant is
	exempt like a grace window (no Speed / Rise / Teleport / Flight reports, no pull-back, no ink-state
	demotion, lenient grounded requests); the history follows the body. When the last reason ends,
	the history resets at `position` with SecurityConfig HandBackGrace. IsExempt(id).
	Launches (jump pads 2026-10-09): GrantLaunch(id, rise, speed, seconds, now) sanctions a launch the
	service saw start on a jump pad (Shared/Movement/JumpPads). Until it lands back at the pad's height
	(+ slack) the rise limit and the vertical teleport budget use the take-off speed `rise` when larger,
	`speed` (the pad's horizontal push) is added to the speed envelope, and Flight is not judged. The other
	checks still run. Reset ends it. IsLaunching(id, now).
	Base forcefields (2026-10-11, user request: "other team members cannot go inside your base through it"):
	SetFence(fence?) installs fence(id, position) -> boolean (the service: the root is inside another team's base
	zone, Shared/Maps/BaseFields). A free-moving combatant (not exempt, not in a scripted state) whose sample is
	fenced is pulled back to its last recorded position (fenced positions never enter the history), reported as
	Movement.BaseField (BaseFieldConfig.Movement, throttled) and distrusted while the pull-back is pending; Observe's
	third result is then "BaseField" (the service also moves bots back). A history point that is itself fenced (a
	team change inside the old base) is never a pull-back target.
	Lag stalls (2026-10-12, live fix; reference/live_fix_movement): a replication stall freezes the root on the server
	while the client moves on, then releases the motion at once. A root that froze while moving (MoveSpeed >=
	StallMoveSpeed) may catch up with up to MaxStall (3 s) of motion: not reported, not pulled back, and a speed window
	that starts inside the stall is measured from the stall's start (the Hold fields), so the catch-up reads as the
	speed of the whole stall. A root that stood still keeps the TrustedStall (1 s) allowance, as before. A catch-up
	past TrustedStall is distrusted only (a stall and a client that moved, froze and hopped look the same: no flag
	pickup or capture for DistrustSeconds). ShouldDropCarried(id, now): a carried flag drops only after a teleport, a
	flight report, a displacement no locomotion explains in a grace window, a base-field pull-back, or a second
	Medium speed / rise report within DropRepeatWindow (one can be a lag burst).
	Sustained over-speed (2026-10-12): Movement.Speed reports no longer promote to evidence (SecurityConfig LagArtefacts),
	so the average horizontal speed over SustainWindow above the fastest envelope that window allowed x
	SustainTolerance (never below the run speed; friendly ink under the character allows swimming) is pulled back to
	the window's start (a carried flag drops). A window that starts inside the latest stall starts at the stall's
	start, so a catch-up averages out. Bots are never pulled back.
	Slides (GameplayNew 2026-10-14, reference/gameplay_new_live/slide): GrantSlide(id, speed, seconds, now) sanctions a slide the
	service accepted (RequestSlide, Shared/Movement/Slide): until now + seconds AllowedSpeed is at least `speed` (the burst's
	peak), so the speed window and GetSpeedEnvelope allow it. The sustained-speed cap and the envelope carried into the air
	leave it out (allowedWithoutSlide): a real slide adds ~3 studs, far inside them, and grants chained every server cooldown
	cannot lift the long-run limit. Reset ends it. IsSliding(id, now).
	Owner: Chat 03 (ink and wall-swim rules, latency fix: Chat 06).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Paint = require(ReplicatedStorage.Shared.Types.Paint)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local BaseFieldConfig = require(ReplicatedStorage.Shared.Config.BaseFieldConfig)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract) -- (audit 2026-11-12, shared#46) the Form type's owner

type CombatantId = Core.CombatantId
type StateId = CharacterState.StateId

export type Severity = "Info" | "Low" | "Medium" | "High"
export type Form = RigContract.Form -- probe form of a sample (Chat 06B: squid probes pass grates); one owner (audit 2026-11-12, shared#46)
export type Reporter = (combatantId: CombatantId, category: string, severity: Severity, detail: string) -> ()
-- (2026-10-11, base forcefields) true = `position` is off-limits for the combatant (another team's base zone)
export type Fence = (combatantId: CombatantId, position: Vector3) -> boolean
-- (audit 2026-11-14, round 8: server_match#50 noclip) true = the straight path between two root positions passes through solid
-- geometry (the service: ThroughWall over its squid-collider raycast), with what it hit
export type NoclipProbe = (combatantId: CombatantId, from: Vector3, to: Vector3) -> (boolean, string?)
-- (audit 2026-11-14, round 8: server_match#50 noclip) a raycast as MovementTypes.Environment has it
export type Raycast = (origin: Vector3, direction: Vector3) -> (Vector3?, Vector3?, Instance?)

-- A server ground sample (the CONTRACTS shape plus Height/Time used by the checks).
export type Sample = {
	Grounded: boolean,
	OwnerId: number,
	Relation: Paint.InkRelation,
	Normal: Vector3?,
	Part: BasePart?,
	Height: number, -- feet above the ground found below (math.huge when none within the probe)
	Time: number,
	Form: Form?, -- Chat 06B: the probe form the sample was taken with (nil = Kid)
	-- Filled by the service only when a squid state needs them (Chat 06):
	FriendlyNear: boolean?, -- friendly ink under a look-ahead point of the server-observed motion
	WallFriendly: boolean?, -- an own-inked, swimmable wall within reach beside the character
	HostileAhead: boolean?, -- enemy ink under the feet and every look-ahead point (nil = not computed)
}

type Point = { Time: number, Position: Vector3, Allowed: number? } -- (2026-10-12) Allowed: the sustained-speed cap then

type Track = {
	Points: { Point },
	LastMoveTime: number,
	State: StateId,
	RecentCaps: { { Cap: number, Until: number } },
	AirCarry: number,
	GraceUntil: number,
	SpeedStrikes: number,
	NextSpeedReport: number,
	AirSince: number?,
	AirStartY: number,
	LastGroundedTime: number,
	LastFriendlyGround: number, -- Chat 06: last time friendly ink was seen under the character
	LastFriendlyWall: number, -- Chat 06: last time an own-inked wall was seen beside it
	HostileSince: number?, -- Chat 06: standing on enemy ink (server sample) since
	StateSince: number, -- Chat 06: when the current confirmed state was first observed
	SpawnPending: boolean, -- Chat 06: spawn grace lasts until the server first sees the character grounded
	SpawnDeadline: number,
	-- Chat 24B (security):
	ServerDriven: boolean, -- a bot: its state comes from the server's own motor (no air-state demotion)
	SpawnCheckDeadline: number, -- D: the pending spawn stops exempting the movement checks then
	DistrustUntil: number, -- M1: IsTrusted is false until then
	Correction: Vector3?, -- M1: pending pull-back target (the last validated position)
	CorrectionUntil: number, -- M1: when the pending pull-back is judged
	AirCarryUntil: number, -- C: the carried ground envelope expires then
	GroundedSince: number?, -- C: grounded (server sample) continuously since
	ClientHold: boolean, -- (Chat 28) the spawn grace waits for the booting client (HoldForClient)
	Exempt: { [string]: boolean }, -- (admin panel 2026-10-08) exemption reasons (SetExempt); empty = checked
	LaunchUntil: number, -- (jump pads 2026-10-09) a sanctioned launch (GrantLaunch) is in the air until then
	LaunchRise: number, -- ... its take-off speed (studs/s up)
	LaunchSpeed: number, -- ... its horizontal push (studs/s), added to the speed envelope
	SlideUntil: number, -- (GameplayNew slide 2026-10-14) a granted slide (GrantSlide) lifts AllowedSpeed until then...
	SlideSpeed: number, -- ... to at least this (studs/s)
	-- (2026-10-12, live fix: lag stalls)
	DropUntil: number, -- ShouldDropCarried is true until then
	LastLagDistrust: number, -- the last Medium speed / rise distrust (a second within DropRepeatWindow drops)
	MoveSpeed: number, -- horizontal speed when the root last moved (kept while it stands still)
	HoldStart: number, -- the latest stall: the root stood still at HoldPosition from HoldStart...
	HoldEnd: number, -- ...until HoldEnd (the catch-up sample)
	HoldPosition: Vector3,
	-- (audit 2026-11-13, decision 8)
	SpawnAnchor: Vector3?, -- server_match#19: a spawn's point, its grace is judged from it (nil: none)
	SpawnAnchorTime: number, -- ... the time it holds from
	FlightStrikes: number, -- server_match#22: flight reports since the server last saw the character grounded
	LastGroundedPosition: Vector3?, -- ... the root at the latest grounded sample that passed the checks (or the spawn point)
}

local Id = CharacterState.Id
local MOVEMENT = PlayerConfig.Movement
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local V = ValidationConfig.Movement
local SQUID_V = ValidationConfig.Squid
local SECURITY = SecurityConfig.Validation.Movement

-- E: the fastest free locomotion (swimming); a teleport is a displacement no locomotion explains.
local FASTEST_LOCOMOTION = math.max(MOVEMENT.Swim.TopSpeed, MOVEMENT.Run.TopSpeed, MOVEMENT.DrySquid.TopSpeed)
-- M3: FormFit's headroom ray (from the squid ball's centre up to the kid's top, plus the skin).
local SQUID_EXTENTS = CharacterRig.GetFormExtents("Squid")
local KID_EXTENTS = CharacterRig.GetFormExtents("Kid")
local HEADROOM_START = SQUID_EXTENTS.Bottom + SQUID_EXTENTS.Radius
local HEADROOM_RISE = KID_EXTENTS.Top + PlayerConfig.Body.FormFitSkin - HEADROOM_START

-- Compass directions for the wall-support search.
local WALL_DIRECTIONS: { Vector3 } = {}
for index = 1, SQUID_V.WallProbeDirections do
	local angle = (index - 1) * (2 * math.pi / SQUID_V.WallProbeDirections)
	table.insert(WALL_DIRECTIONS, Vector3.new(math.cos(angle), 0, math.sin(angle)))
end

local MovementValidator = {}
MovementValidator.__index = MovementValidator

type ValidatorData = {
	_report: Reporter,
	_tracks: { [CombatantId]: Track },
	_fence: Fence?, -- (2026-10-11, base forcefields)
	_fenceReports: { [CombatantId]: number }, -- last Movement.BaseField report per combatant
	-- (audit 2026-11-13, decision 8) this validator's copy of the ValidationConfig.Movement switches (a spec turns one off)
	_gracePullBack: boolean, -- server_match#19 GracePullBack
	_flightPullBack: boolean, -- server_match#22 FlightPullBack
	-- (audit 2026-11-14, round 8: server_match#50 noclip) NoclipCheck's copy (a spec turns it on) and the probe (SetNoclipProbe)
	_noclipCheck: boolean,
	_noclipProbe: NoclipProbe?,
	_botFastPath: boolean, -- (audit 2026-11-14, round 8b: the bot validation fast path) BotFastPath's copy (SetBotFastPath)
}

export type Validator = typeof(setmetatable({} :: ValidatorData, MovementValidator))

-- Horizontal speed cap for a state's speed profile (nil = never checked).
function MovementValidator.CapFor(state: StateId): number?
	local info = CharacterState.GetInfo(state)
	if not info.Alive then
		return nil
	end
	local profile = info.Speed
	if profile == "Run" then
		return MOVEMENT.Run.TopSpeed
	elseif profile == "Air" then
		return math.max(MOVEMENT.Run.TopSpeed, MOVEMENT.Air.KidMinTargetSpeed, MOVEMENT.Air.SquidMinTargetSpeed)
	elseif profile == "EnemyInk" then
		return PlayerConfig.EnemyInk.SpeedCap
	elseif profile == "DrySquid" then
		return MOVEMENT.DrySquid.TopSpeed
	elseif profile == "Swim" then
		return MOVEMENT.Swim.TopSpeed
	elseif profile == "WallSwim" then
		local wall = PlayerConfig.WallSwim
		return math.sqrt(wall.ClimbSpeed * wall.ClimbSpeed + wall.SideSpeed * wall.SideSpeed)
	elseif profile == "Roll" then
		return V.RollMaxSpeed
	end
	return nil -- "Locked" (server-scripted motion) and "None"
end

function MovementValidator.new(report: Reporter): Validator
	return setmetatable({
		_report = report,
		_tracks = {},
		_fence = nil,
		_fenceReports = {},
		_gracePullBack = V.GracePullBack, -- (audit 2026-11-13, decision 8)
		_flightPullBack = V.FlightPullBack,
		_noclipCheck = V.NoclipCheck, -- (audit 2026-11-14, round 8: server_match#50 noclip)
		_noclipProbe = nil,
		_botFastPath = V.BotFastPath == true, -- (audit 2026-11-14, round 8b: the bot validation fast path)
	} :: ValidatorData, MovementValidator)
end

-- (2026-10-11, base forcefields) installs (or with nil removes) the fence Observe applies (see the header).
function MovementValidator.SetFence(self: Validator, fence: Fence?)
	self._fence = fence
end

-- (audit 2026-11-14, round 8: server_match#50 noclip) installs (or with nil removes) the probe Observe asks while
-- NoclipCheck is on (see the header).
function MovementValidator.SetNoclipProbe(self: Validator, probe: NoclipProbe?)
	self._noclipProbe = probe
end

-- (audit 2026-11-14, round 8b: the bot validation fast path) turns the bot fast path on or off for this validator (see the
-- header); nil = ValidationConfig.Movement.BotFastPath.
function MovementValidator.SetBotFastPath(self: Validator, on: boolean?)
	self._botFastPath = if on == nil then V.BotFastPath == true else on
end

--[[
	(audit 2026-11-14, round 8: server_match#50 noclip) Whether the straight path from `origin` to `target` passes
	THROUGH solid geometry as `raycast` sees it: the forward cast hits, and then either the backward cast from `target`
	hits a face roughly opposite the entry face (the normals' dot at most `oppositeDot`: through a wall, not a corner or
	an edge a long chord clipped), or finds nothing because `target` is inside the solid, at least `minDepth` behind the
	entry face. Returns (true, the hit part's name) or (false, nil). One cast, a second only after a hit.
]]
function MovementValidator.ThroughWall(
	raycast: Raycast,
	origin: Vector3,
	target: Vector3,
	oppositeDot: number,
	minDepth: number
): (boolean, string?)
	local path = target - origin
	local entry, entryNormal, entryPart = raycast(origin, path)
	if entry == nil or entryNormal == nil then
		return false, nil
	end
	local exit, exitNormal = raycast(target, -path)
	local through = false
	if exit ~= nil and exitNormal ~= nil then
		through = entryNormal:Dot(exitNormal) <= oppositeDot
	else
		through = (target - entry):Dot(-entryNormal) >= minDepth
	end
	if not through then
		return false, nil
	end
	local name = if entryPart ~= nil then (entryPart :: any).Name else nil
	return true, if type(name) == "string" then name else "solid geometry"
end

function MovementValidator._track(self: Validator, id: CombatantId, now: number): Track
	local track = self._tracks[id]
	if track == nil then
		track = {
			Points = {},
			LastMoveTime = now,
			State = Id.None,
			RecentCaps = {},
			AirCarry = 0,
			GraceUntil = -math.huge,
			SpeedStrikes = 0,
			NextSpeedReport = -math.huge,
			AirSince = nil,
			AirStartY = 0,
			LastGroundedTime = -math.huge,
			LastFriendlyGround = -math.huge,
			LastFriendlyWall = -math.huge,
			HostileSince = nil,
			StateSince = now,
			SpawnPending = false,
			SpawnDeadline = -math.huge,
			ServerDriven = false,
			SpawnCheckDeadline = -math.huge,
			DistrustUntil = -math.huge,
			Correction = nil,
			CorrectionUntil = -math.huge,
			AirCarryUntil = -math.huge,
			GroundedSince = nil,
			ClientHold = false,
			Exempt = {},
			LaunchUntil = -math.huge,
			LaunchRise = 0,
			LaunchSpeed = 0,
			SlideUntil = -math.huge,
			SlideSpeed = 0,
			DropUntil = -math.huge,
			LastLagDistrust = -math.huge,
			MoveSpeed = 0,
			HoldStart = -math.huge,
			HoldEnd = -math.huge,
			HoldPosition = Vector3.zero,
			SpawnAnchor = nil, -- (audit 2026-11-13, decision 8)
			SpawnAnchorTime = now,
			FlightStrikes = 0,
			LastGroundedPosition = nil,
		}
		self._tracks[id] = track
	end
	return track
end

--[[
	The locomotion state the server sample supports for a form (Chat 06): what an honest client
	would predict there. Used for demotions.
]]
function MovementValidator.PlausibleState(form: CharacterState.Form, sample: Sample): StateId
	if form == "Squid" then
		if sample.WallFriendly == true then
			return Id.SquidWallSwimming
		elseif not sample.Grounded then
			return Id.SquidAir
		elseif sample.Relation == "Friendly" then
			return Id.SquidSwimming
		elseif sample.Relation == "Hostile" then
			return Id.SquidEnemyInk
		end
		return Id.SquidDry
	end
	if not sample.Grounded then
		return Id.KidAir
	end
	return if sample.Relation == "Hostile" then Id.KidEnemyInk else Id.KidGround
end

--[[
	Server-observed velocity from the two latest samples (studs/s), or nil without a recent pair.
	Used for latency look-ahead only (never trusted for anything else).
]]
function MovementValidator.GetObservedVelocity(self: Validator, id: CombatantId): Vector3?
	local track = self._tracks[id]
	if track == nil then
		return nil
	end
	local points = track.Points
	local count = #points
	if count < 2 then
		return nil
	end
	local newest = points[count]
	-- The oldest point at most ~0.2 s back gives a steadier estimate than one 1/30 s step.
	local index = count - 1
	while index > 1 and newest.Time - points[index - 1].Time <= 0.2 do
		index -= 1
	end
	local oldest = points[index]
	local span = newest.Time - oldest.Time
	if span <= 1e-3 or span > 0.5 then
		return nil
	end
	return (newest.Position - oldest.Position) / span
end

--[[
	Feet positions to search for squid support (Chat 06): the current one, then look-ahead points
	(InkLookaheadSamples) along the server-observed horizontal motion: the replicated position trails
	what the client saw when it asked.
	  continuous checks (generous = false): InkLookahead seconds at the observed speed;
	  request checks (generous = true): as far as the fastest locomotion could have gone in
	  InkLookahead (the observed speed right after a fall or a turn says little), along the observed
	  motion or, when the character is not moving, along `facing`.
	Always bounded by the fastest locomotion, so a crafted position history cannot stretch it.
]]
function MovementValidator.SupportPoints(self: Validator, id: CombatantId, feet: Vector3, facing: Vector3?, generous: boolean?): { Vector3 }
	local points = { feet }
	local cap = MOVEMENT.Swim.TopSpeed * V.SpeedTolerance
	local direction: Vector3? = nil
	local speed = 0
	local velocity = self:GetObservedVelocity(id)
	if velocity ~= nil then
		local flat = Vector3.new(velocity.X, 0, velocity.Z)
		speed = math.min(flat.Magnitude, cap)
		if flat.Magnitude >= SQUID_V.LookaheadMinSpeed then
			direction = flat.Unit
		end
	end
	if direction == nil and generous == true and facing ~= nil then
		local flat = Vector3.new(facing.X, 0, facing.Z)
		if flat.Magnitude > 1e-3 then
			direction = flat.Unit
		end
	end
	if direction == nil then
		return points
	end
	local reach = (if generous == true then cap else speed) * SQUID_V.InkLookahead
	if reach < 1e-3 then
		return points
	end
	local count = SQUID_V.InkLookaheadSamples
	for index = 1, count do
		table.insert(points, feet + (direction :: Vector3) * (reach * index / count))
	end
	return points
end

--[[
	Friendly ink on walkable ground under the feet or under a look-ahead point (SquidSwimming
	support). `env.GroundRelation` answers for the combatant; the ray starts `rootHeight` above each
	point (the collider centre). The inked ground counts when it is within InkProbeDepth below the
	feet, or when the server-observed fall reaches it within GroundContactTime (a squid dropping into
	its ink: the replicated position is still in the air when the client lands).
]]
function MovementValidator.FriendlyGroundNear(
	self: Validator,
	id: CombatantId,
	feet: Vector3,
	rootHeight: number,
	env: MovementTypes.Environment,
	facing: Vector3?,
	generous: boolean?
): boolean
	local relation = env.GroundRelation
	if relation == nil then
		return false
	end
	for _, point in self:SupportPoints(id, feet, facing, generous) do
		local position, normal, instance =
			env.Raycast(point + Vector3.new(0, rootHeight, 0), Vector3.new(0, -(rootHeight + V.ProbeLength), 0))
		if position ~= nil and normal ~= nil and normal.Y >= PlayerConfig.Body.WalkableNormalY then
			local height = point.Y - position.Y
			local reachable = height <= SQUID_V.InkProbeDepth
			if not reachable then
				local timeToGround = self:_timeToGround(id, height)
				reachable = timeToGround ~= nil and timeToGround <= V.GroundContactTime
			end
			if reachable and relation(instance, position, normal) == "Friendly" then
				return true
			end
		end
	end
	return false
end

--[[
	True when the ground under the feet AND under every look-ahead point along the observed motion is
	enemy ink (walkable ground within InkProbeDepth). A request for KidGround / SquidDry is only
	refused as "OnEnemyInk" then: a character that is leaving the enemy ink has clean ground ahead
	while the lagging server view still shows it standing in the ink. No facing: standing still
	gives no look-ahead.
]]
function MovementValidator.HostileAllAround(self: Validator, id: CombatantId, feet: Vector3, rootHeight: number, env: MovementTypes.Environment): boolean
	local relation = env.GroundRelation
	if relation == nil then
		return false
	end
	for _, point in self:SupportPoints(id, feet, nil, true) do
		local position, normal, instance =
			env.Raycast(point + Vector3.new(0, rootHeight, 0), Vector3.new(0, -(rootHeight + SQUID_V.InkProbeDepth), 0))
		if position == nil or normal == nil or normal.Y < PlayerConfig.Body.WalkableNormalY then
			return false -- a ledge or a wall ahead: not provably still in the ink
		end
		if relation(instance, position, normal) ~= "Hostile" then
			return false
		end
	end
	return true
end

--[[
	An own-inked, swimmable wall (env.WallRelation "Friendly") within ProbeLength + WallReach at the
	wall probe height, along `facing` (the body faces into the wall while climbing) and
	WallProbeDirections compass directions, at the feet and the look-ahead points
	(SquidWallSwimming support). `generous` (request checks): from the feet the probes also reach as
	far as the fastest locomotion could have gone in InkLookahead, in every direction (a squid that
	lands and turns toward the wall has an observed motion pointing the wrong way).
]]
function MovementValidator.FriendlyWallNear(
	self: Validator,
	id: CombatantId,
	feet: Vector3,
	facing: Vector3?,
	env: MovementTypes.Environment,
	generous: boolean?
): boolean
	local relation = env.WallRelation
	if relation == nil then
		return false
	end
	local wall = PlayerConfig.WallSwim
	local reach = wall.ProbeLength + SQUID_V.WallReach
	local directions: { Vector3 } = {}
	if facing ~= nil then
		local flat = Vector3.new(facing.X, 0, facing.Z)
		if flat.Magnitude > 1e-3 then
			table.insert(directions, flat.Unit)
		end
	end
	for _, direction in WALL_DIRECTIONS do
		table.insert(directions, direction)
	end
	local wideReach = if generous == true then reach + MOVEMENT.Swim.TopSpeed * V.SpeedTolerance * SQUID_V.InkLookahead else reach
	for index, point in self:SupportPoints(id, feet, facing, generous) do
		local origin = point + Vector3.new(0, wall.ProbeHeight, 0)
		local probeReach = if index == 1 then wideReach else reach
		for _, direction in directions do
			local position, normal, instance = env.Raycast(origin, direction * probeReach)
			if position ~= nil and normal ~= nil and math.abs(normal.Y) < wall.WallMaxNormalY then
				if relation(instance, position, normal) == "Friendly" then
					return true
				end
			end
		end
	end
	return false
end

-- Seconds until the server-observed fall reaches the ground `height` below (nil when unknown).
function MovementValidator._timeToGround(self: Validator, id: CombatantId, height: number): number?
	if not (height < math.huge) then
		return nil
	end
	local velocity = self:GetObservedVelocity(id)
	if velocity == nil then
		return nil
	end
	local gravity = MOVEMENT.Gravity * MOVEMENT.FallGravityMultiplier
	local vy = velocity.Y
	-- height + vy t - g t^2 / 2 = 0
	return (vy + math.sqrt(vy * vy + 2 * gravity * math.max(0, height))) / gravity
end

-- Ink support bookkeeping from one server sample (Chat 06).
local function noteSupport(track: Track, sample: Sample, now: number)
	if (sample.Grounded and sample.Relation == "Friendly") or sample.FriendlyNear == true then
		track.LastFriendlyGround = now
	end
	if sample.WallFriendly == true then
		track.LastFriendlyWall = now
	end
	if sample.Grounded and sample.Relation == "Hostile" then
		track.HostileSince = track.HostileSince or now
	else
		track.HostileSince = nil
	end
end

-- Forget everything about a combatant (left the game).
function MovementValidator.Untrack(self: Validator, id: CombatantId)
	self._tracks[id] = nil
	self._fenceReports[id] = nil
end

--[[
	Clears the history at a new position (spawns and server teleports) and grants `grace` seconds
	without checks. `untilGrounded` (spawns, Chat 06): the grace also lasts until the server first
	sees the character grounded (+ SpawnGraceTail), at most SpawnGraceMax — the replicated character
	can hang at the spawn height while a joining client loads, although the client already landed.
]]
function MovementValidator.Reset(self: Validator, id: CombatantId, position: Vector3?, now: number, grace: number?, untilGrounded: boolean?)
	local track = self:_track(id, now)
	track.SpawnPending = untilGrounded == true
	track.SpawnDeadline = now + V.SpawnGraceMax
	-- D (Chat 24B): the movement checks resume after SpawnGraceCap, however long the character stays up;
	-- grounded state requests stay lenient while the spawn is pending (the join-time view hang).
	track.SpawnCheckDeadline = now + math.min(V.SpawnGraceMax, SECURITY.SpawnGraceCap)
	track.ClientHold = false -- (Chat 28) the caller re-holds a spawn whose client is still booting
	table.clear(track.Points)
	if position ~= nil then
		table.insert(track.Points, { Time = now, Position = position })
	end
	track.LastMoveTime = now
	track.SpeedStrikes = 0
	track.AirSince = nil
	track.AirCarry = 0
	track.AirCarryUntil = -math.huge
	track.GroundedSince = nil
	track.Correction = nil -- a new life / a server teleport starts from a server-chosen position
	track.LaunchUntil = -math.huge -- (jump pads) a new life / a server teleport is not in a launch
	track.SlideUntil = -math.huge -- (GameplayNew slide) nor in a slide
	track.MoveSpeed = 0 -- (2026-10-12) a new history: no stall to measure from
	track.HoldEnd = -math.huge
	table.clear(track.RecentCaps)
	track.LastFriendlyGround = -math.huge
	track.LastFriendlyWall = -math.huge
	track.HostileSince = nil
	-- (audit 2026-11-13, decision 8, server_match#19 #22) a spawn's point: its grace is judged from it, and it is the first
	-- flight pull-back target; a server move or a hand-back has none
	track.SpawnAnchor = if untilGrounded == true then position else nil
	track.SpawnAnchorTime = now
	track.LastGroundedPosition = track.SpawnAnchor
	track.FlightStrikes = 0
	if grace ~= nil and grace > 0 then
		track.GraceUntil = math.max(track.GraceUntil, now + grace)
	end
end

--[[
	(Chat 28, QA) A player whose client is still booting (ClientReady not sent: menus, controllers)
	does not simulate its spawn drop yet, so the replicated character hangs at the spawn height and the
	flight check reported it ("airborne 1.8 s ... no fall") in most sessions. The current spawn's grace
	holds until `untilTime` (the caller caps it); ReleaseClientHold ends the hold when the client is ready.
]]
function MovementValidator.HoldForClient(self: Validator, id: CombatantId, untilTime: number, now: number)
	local track = self:_track(id, now)
	if not track.SpawnPending then
		return
	end
	track.SpawnDeadline = math.max(track.SpawnDeadline, untilTime)
	track.SpawnCheckDeadline = math.max(track.SpawnCheckDeadline, untilTime)
	track.ClientHold = true
end

-- (Chat 28) The client is ready: the normal spawn grace rules apply from now on (Reset's windows).
function MovementValidator.ReleaseClientHold(self: Validator, id: CombatantId, now: number)
	local track = self._tracks[id]
	if track == nil or not track.ClientHold then
		return
	end
	track.ClientHold = false
	if track.SpawnPending then
		track.SpawnDeadline = math.min(track.SpawnDeadline, now + V.SpawnGraceMax)
		track.SpawnCheckDeadline = math.min(track.SpawnCheckDeadline, now + math.min(V.SpawnGraceMax, SECURITY.SpawnGraceCap))
	end
end

-- Chat 24B: marks a combatant whose movement and state the server itself drives (bots).
function MovementValidator.SetServerDriven(self: Validator, id: CombatantId, serverDriven: boolean, now: number)
	self:_track(id, now).ServerDriven = serverDriven
end

function MovementValidator.GrantGrace(self: Validator, id: CombatantId, seconds: number, now: number)
	local track = self:_track(id, now)
	track.GraceUntil = math.max(track.GraceUntil, now + seconds)
	track.SpawnAnchor = nil -- (audit 2026-11-13, decision 8, server_match#19) a server move: this grace is not judged
end

--[[
	(Jump pads 2026-10-09) Sanctions a launch the service saw start on a jump pad: until `now + seconds`
	the rise limit and the vertical teleport budget use `rise` (the take-off speed, studs/s) when larger,
	`speed` (the pad's horizontal push) is added to the speed envelope, and the flight check is off (the
	arc stays far above the ground for longer than HoverTime). A launch granted while another one is in
	the air keeps the larger values. Invalid numbers are ignored.
]]
function MovementValidator.GrantLaunch(self: Validator, id: CombatantId, rise: number, speed: number, seconds: number, now: number)
	if not (rise >= 0 and rise < math.huge and speed >= 0 and speed < math.huge and seconds > 0 and seconds < math.huge) then
		return
	end
	local track = self:_track(id, now)
	local active = now < track.LaunchUntil
	track.LaunchRise = if active then math.max(track.LaunchRise, rise) else rise
	track.LaunchSpeed = if active then math.max(track.LaunchSpeed, speed) else speed
	track.LaunchUntil = math.max(track.LaunchUntil, now + seconds)
	track.AirSince = nil
end

-- (Jump pads 2026-10-09) Whether a sanctioned launch (GrantLaunch) is still in the air.
function MovementValidator.IsLaunching(self: Validator, id: CombatantId, now: number): boolean
	local track = self._tracks[id]
	return track ~= nil and now < track.LaunchUntil
end

--[[
	(GameplayNew slide 2026-10-14) Sanctions a slide the service accepted (RequestSlide): until `now + seconds` AllowedSpeed
	is at least `speed` (studs/s, the burst's peak). A grant while another one runs keeps the later end and the larger
	speed. Invalid numbers are ignored.
]]
function MovementValidator.GrantSlide(self: Validator, id: CombatantId, speed: number, seconds: number, now: number)
	if not (speed >= 0 and speed < math.huge and seconds > 0 and seconds < math.huge) then
		return
	end
	local track = self:_track(id, now)
	local active = now < track.SlideUntil
	track.SlideSpeed = if active then math.max(track.SlideSpeed, speed) else speed
	track.SlideUntil = math.max(track.SlideUntil, now + seconds)
end

-- (GameplayNew slide 2026-10-14) Whether a granted slide still lifts the speed envelope.
function MovementValidator.IsSliding(self: Validator, id: CombatantId, now: number): boolean
	local track = self._tracks[id]
	return track ~= nil and now < track.SlideUntil
end

-- (Jump pads 2026-10-09) The upward speed the checks allow right now: MaxRiseSpeed, or a launch's take-off.
local function riseCap(track: Track, now: number): number
	if now < track.LaunchUntil then
		return math.max(V.MaxRiseSpeed, track.LaunchRise)
	end
	return V.MaxRiseSpeed
end

--[[
	(Admin panel 2026-10-08, CONTRACT §6) Turns one exemption reason on or off. Returns true when the
	exemption as a whole changed (the first reason began / the last one ended). Ending the last reason
	resets the history at `position` (the body's current root position) with HandBackGrace.
]]
function MovementValidator.SetExempt(self: Validator, id: CombatantId, on: boolean, reason: string, now: number, position: Vector3?): boolean
	if on then
		local track = self:_track(id, now)
		local reasons = track.Exempt
		local was = next(reasons) ~= nil
		reasons[reason] = true
		if not was then
			track.Correction = nil
			track.SpeedStrikes = 0
			track.AirSince = nil
		end
		return not was
	end
	local track = self._tracks[id] -- an untracked combatant (left the game) has nothing to end
	if track == nil or track.Exempt[reason] == nil then
		return false
	end
	track.Exempt[reason] = nil
	if next(track.Exempt) ~= nil then
		return false
	end
	self:Reset(id, position, now, SECURITY.HandBackGrace)
	return true
end

function MovementValidator.IsExempt(self: Validator, id: CombatantId): boolean
	local track = self._tracks[id]
	return track ~= nil and next(track.Exempt) ~= nil
end

-- Largest horizontal speed the combatant may legitimately have right now.
function MovementValidator.AllowedSpeed(self: Validator, id: CombatantId, now: number): number
	local track = self._tracks[id]
	if track == nil then
		return math.huge
	end
	local allowed = MovementValidator.CapFor(track.State) or math.huge
	for _, recent in track.RecentCaps do
		if recent.Until >= now then
			allowed = math.max(allowed, recent.Cap)
		end
	end
	-- C (Chat 24B): the carried envelope expires, or a client that never claims a grounded state keeps
	-- the swim / roll cap forever.
	if CharacterState.GetInfo(track.State).Speed == "Air" and now <= track.AirCarryUntil then
		allowed = math.max(allowed, track.AirCarry)
	end
	-- (GameplayNew slide 2026-10-14) a granted slide's burst (left out of the sustained cap and the air carry)
	if now < track.SlideUntil then
		allowed = math.max(allowed, track.SlideSpeed)
	end
	-- (Jump pads 2026-10-09) a launch's horizontal push comes on top of the run momentum.
	if now < track.LaunchUntil then
		allowed += track.LaunchSpeed
	end
	return allowed
end

-- (GameplayNew slide 2026-10-14) AllowedSpeed without a granted slide's burst: the sustained-speed cap and the envelope
-- carried into the air use it, so chained grants never lift the long-run limit (the grant covers a slide jump itself).
local function allowedWithoutSlide(self: Validator, track: Track, id: CombatantId, now: number): number
	local slideUntil = track.SlideUntil
	if now >= slideUntil then
		return self:AllowedSpeed(id, now)
	end
	track.SlideUntil = -math.huge
	local allowed = self:AllowedSpeed(id, now)
	track.SlideUntil = slideUntil
	return allowed
end

function MovementValidator._noteState(self: Validator, track: Track, id: CombatantId, state: StateId, now: number)
	if state == track.State then
		return
	end
	local before = allowedWithoutSlide(self, track, id, now) -- (GameplayNew slide) the burst is not carried into the air
	local oldCap = MovementValidator.CapFor(track.State)
	if oldCap ~= nil then
		table.insert(track.RecentCaps, { Cap = oldCap, Until = now + V.RecentStateWindow })
	end
	local newInfo = CharacterState.GetInfo(state)
	if newInfo.Speed == "Air" then
		if CharacterState.GetInfo(track.State).Speed ~= "Air" and before < math.huge then
			track.AirCarry = before
			track.AirCarryUntil = now + SECURITY.AirCarrySeconds
		end
	else
		track.AirCarry = 0
	end
	track.State = state
	track.StateSince = now
	-- Drop expired entries so the list stays tiny.
	for index = #track.RecentCaps, 1, -1 do
		if track.RecentCaps[index].Until < now then
			table.remove(track.RecentCaps, index)
		end
	end
end

local function exempt(track: Track, now: number): boolean
	if now < track.GraceUntil or next(track.Exempt) ~= nil then
		return true
	end
	return MovementValidator.CapFor(track.State) == nil
end

--[[
	Chat 06: a confirmed ink-dependent state the server has not been able to support for
	StateTimeout is reported and demoted to the plausible state (returned; nil = fine).
]]
function MovementValidator._checkInkState(self: Validator, track: Track, id: CombatantId, now: number, sample: Sample, state: StateId): StateId?
	if now < track.GraceUntil or next(track.Exempt) ~= nil then
		return nil
	end
	local timeout = SQUID_V.StateTimeout
	local since: number? = nil
	local why = ""
	if state == Id.SquidSwimming then
		since = track.LastFriendlyGround
		why = "no friendly ink under it"
	elseif state == Id.SquidWallSwimming then
		since = math.max(track.LastFriendlyWall, track.LastFriendlyGround)
		why = "no own-inked wall beside it"
	elseif state == Id.KidGround or state == Id.SquidDry then
		local hostile = track.HostileSince
		if hostile ~= nil then
			since = hostile -- claiming no enemy ink while the server keeps seeing it under the feet
			why = "standing on enemy ink"
		end
	elseif (state == Id.KidAir or state == Id.SquidAir) and not track.ServerDriven then
		-- C (Chat 24B): claiming the air while the server keeps seeing the character on the ground (a
		-- client; a bot's state comes from the server's own motor).
		local grounded = track.GroundedSince
		if grounded ~= nil then
			since = grounded
			why = "the server sees it on the ground"
		end
	end
	-- The clock starts no earlier than the state itself (a state is given StateTimeout to be supported).
	if since == nil or now - math.max(since, track.StateSince) <= timeout then
		return nil
	end
	local target = MovementValidator.PlausibleState(CharacterState.GetInfo(state).Form, sample)
	if target == state then
		return nil
	end
	self._report(
		id,
		"Movement.State",
		"Low",
		string.format("%s with %s: demoted to %s", CharacterState.GetName(state), why, CharacterState.GetName(target))
	)
	-- If the caller does not apply the demotion, report again only after another StateTimeout.
	track.StateSince = now
	return target
end

--[[
	E (Chat 24B): how far past its teleport budgets a displacement from `from` to `to` is (<= 1: within).
	Horizontal: the fastest locomotion (or the state envelope when larger: rolls, carried momentum);
	vertical: the rise speed up, terminal velocity down; each over the time since the last movement
	(capped at MaxStall: a replication stall releases the motion made meanwhile at once) plus the slack.
	(2026-10-12) `stallCap` replaces MaxStall (TrustedStall: the allowance of a root that stood still).
	Returns (ratio, detail).
]]
function MovementValidator._teleportRatio(
	self: Validator,
	track: Track,
	id: CombatantId,
	now: number,
	from: Vector3,
	to: Vector3,
	stallCap: number?,
	since: number? -- (audit 2026-11-13, decision 8, server_match#19) the elapsed time itself (uncapped), else the rule above
): (number, string)
	local elapsed = if since ~= nil then math.max(since, 0) else math.min(math.max(now - track.LastMoveTime, 0), stallCap or V.MaxStall)
	local speed = math.max(self:AllowedSpeed(id, now), FASTEST_LOCOMOTION)
	local horizontalBudget = speed * V.SpeedTolerance * elapsed + V.TeleportSlack
	local upBudget = riseCap(track, now) * V.SpeedTolerance * elapsed + V.TeleportSlack -- (jump pads) launches
	local downBudget = MOVEMENT.TerminalVelocity * elapsed + V.TeleportSlack
	local delta = to - from
	local horizontal = Vector3.new(delta.X, 0, delta.Z).Magnitude
	local ratio = horizontal / horizontalBudget
	local detail = string.format("moved %.1f studs (budget %.1f)", horizontal, horizontalBudget)
	local vertical = if delta.Y >= 0 then delta.Y / upBudget else -delta.Y / downBudget
	if vertical > ratio then
		ratio = vertical
		detail = string.format(
			"moved %.1f studs %s (budget %.1f)",
			math.abs(delta.Y),
			if delta.Y >= 0 then "up" else "down",
			if delta.Y >= 0 then upBudget else downBudget
		)
	end
	return ratio, detail
end

--[[
	M1 (Chat 24B): positions stop being trusted (flag touches, landings) for DistrustSeconds.
	(2026-10-12, live fix: lag stalls) A carried flag drops (ShouldDropCarried) for as long, by `kind`:
	  nil        a teleport, flight, a grace-window displacement: always
	  "Lag"      a Medium speed / rise report (a lag burst can cause one): only the second within DropRepeatWindow
	  "CatchUp"  a stall catch-up past the TrustedStall allowance: never (distrusted only)
]]
-- (audit 2026-11-12, server_match#21) every component a real number (no NaN, no infinity)
local function finite(v: Vector3): boolean
	return v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < math.huge
		and math.abs(v.Y) < math.huge
		and math.abs(v.Z) < math.huge
end

local function distrust(track: Track, now: number, kind: ("Lag" | "CatchUp")?)
	track.DistrustUntil = math.max(track.DistrustUntil, now + SECURITY.DistrustSeconds)
	if kind == "CatchUp" then
		return
	elseif kind == "Lag" then
		local previous = track.LastLagDistrust
		track.LastLagDistrust = now
		if not (now - previous <= V.DropRepeatWindow) then
			return
		end
	end
	track.DropUntil = math.max(track.DropUntil, now + SECURITY.DistrustSeconds)
end

-- (audit 2026-11-13, decision 8, server_match#19 #22) pulls back to `target`: it becomes the history (the last validated
-- position) and stays pending for CorrectionHold; distrusted (a carried flag drops)
local function pullBackTo(track: Track, now: number, target: Vector3)
	track.Correction = target
	track.CorrectionUntil = now + SECURITY.CorrectionHold
	table.clear(track.Points)
	table.insert(track.Points, { Time = now, Position = target })
	track.LastMoveTime = now
	track.SpeedStrikes = 0
	track.AirSince = nil
	track.MoveSpeed = 0
	track.HoldEnd = -math.huge
	distrust(track, now)
end

--[[
	One server sample for a combatant: `position` is the root position the server sees, `state` the
	server-confirmed CharacterState. Returns the state to demote to when the current one is no longer
	plausible (Chat 06 ink rules), else nil, and (Chat 24B, M1) the position to pull the root back to
	after a teleport, else nil.
]]
function MovementValidator.Observe(
	self: Validator,
	id: CombatantId,
	now: number,
	position: Vector3,
	sample: Sample,
	state: StateId
): (StateId?, Vector3?, string?)
	local track = self:_track(id, now)
	-- (audit 2026-11-12, server_match#21) a non-finite position would slip past every check below (NaN compares false):
	-- a teleport, pulled back to the last recorded position, never recorded
	if not finite(position) then
		self._report(id, "Movement.Teleport", "High", "non-finite position")
		local recorded = track.Points[#track.Points]
		if recorded ~= nil then
			track.Correction = recorded.Position
			track.CorrectionUntil = now + SECURITY.CorrectionHold
			distrust(track, now)
			return nil, recorded.Position
		end
		return nil, nil
	end
	self:_noteState(track, id, state, now)
	if sample.Grounded then
		track.LastGroundedTime = now
		track.GroundedSince = track.GroundedSince or now
		track.FlightStrikes = 0 -- (audit 2026-11-13, decision 8, server_match#22) the ground ends a flight streak
	else
		track.GroundedSince = nil
	end
	-- Spawn grace until the server first sees the character on the ground (see Reset).
	if track.SpawnPending then
		local landed = sample.Grounded
		if landed or now >= track.SpawnDeadline then
			track.SpawnPending = false
		end
		-- D (Chat 24B): the grace is extended while hanging only until SpawnCheckDeadline; the first
		-- grounded sample (the view catching up) still gets the short tail.
		if landed or now < track.SpawnCheckDeadline then
			track.GraceUntil = math.max(track.GraceUntil, now + V.SpawnGraceTail)
		end
	end
	noteSupport(track, sample, now)
	local demote = self:_checkInkState(track, id, now, sample, state)

	local points = track.Points
	local last = points[#points]
	-- (2026-10-11, base forcefields) a free-moving combatant inside another team's base zone goes back to its last
	-- position outside it; the fenced position is never recorded
	local fence = self._fence
	if
		fence ~= nil
		and last ~= nil
		and next(track.Exempt) == nil
		and MovementValidator.CapFor(state) ~= nil
		and fence(id, position)
		and not fence(id, last.Position)
	then
		local reported = self._fenceReports[id]
		if reported == nil or now - reported >= BaseFieldConfig.Movement.ReportInterval or now < reported then
			self._fenceReports[id] = now
			self._report(
				id,
				"Movement.BaseField",
				BaseFieldConfig.Movement.ReportSeverity :: any,
				string.format("inside another team's base at (%.1f, %.1f, %.1f): pulled back", position.X, position.Y, position.Z)
			)
		end
		track.Correction = last.Position
		track.CorrectionUntil = now + SECURITY.CorrectionHold
		track.DropUntil = math.max(track.DropUntil, track.CorrectionUntil) -- (2026-10-12) a carried flag drops, as before
		track.LastMoveTime = now
		track.SpeedStrikes = 0
		track.AirSince = nil
		track.MoveSpeed = 0
		track.HoldEnd = -math.huge
		return demote, last.Position, "BaseField"
	end
	-- (audit 2026-11-14, round 8b: the bot validation fast path) ValidationConfig.Movement.BotFastPath: a bot (server-driven) stops
	-- here. Everything below judges client-owned motion: a bot's reports go nowhere, the service never pulls a bot back
	-- (pullBack) and answers IsTrusted / ShouldDropCarried / GetTrustedPosition / GetSpeedEnvelope for bots without this
	-- track. Kept above, as for everyone: the state bookkeeping, the grounded and spawn windows, the ink support and its
	-- demotions, the base fence. Kept here: the position history as the full path records it (GetObservedVelocity: the
	-- squid look-ahead, the fall timing of a state request) and a pending correction's expiry; not the speed bookkeeping.
	if self._botFastPath and track.ServerDriven then
		if exempt(track, now) or last == nil then
			track.Correction = nil
			table.clear(points)
			table.insert(points, { Time = now, Position = position })
			return demote, nil
		end
		if track.Correction ~= nil and now >= track.CorrectionUntil then
			track.Correction = nil
		end
		table.insert(points, { Time = now, Position = position })
		while #points > 2 and now - points[1].Time > V.HistorySeconds do
			table.remove(points, 1)
		end
		return demote, nil
	end
	if exempt(track, now) or last == nil then
		-- (audit 2026-11-13, decision 8, server_match#19) a spawn's grace is still judged from the spawn point: a move past
		-- the budget for the whole time since then (uncapped: a join-time hang catches up) is a teleport, pulled back to
		-- it. A scripted state or an exemption moves the body itself: the point follows it (a jump-pad arc that fits too).
		local anchor = track.SpawnAnchor
		if anchor ~= nil and self._gracePullBack then
			if next(track.Exempt) ~= nil or MovementValidator.CapFor(track.State) == nil then
				track.SpawnAnchor = position
				track.SpawnAnchorTime = now
			elseif now < track.GraceUntil then
				local ratio, detail = self:_teleportRatio(track, id, now, anchor, position, nil, now - track.SpawnAnchorTime)
				if ratio > 1 then
					local pending = track.Correction
					if pending ~= nil and now < track.CorrectionUntil then
						return demote, pending -- M1: the client has not received it yet: pulled back again, silently
					end
					self._report(id, "Movement.Teleport", "Medium", detail .. " from the spawn point: pulled back")
					pullBackTo(track, now, anchor)
					track.SpawnAnchorTime = now -- the client moves on from the spawn point once it has it
					return demote, anchor
				elseif now < track.LaunchUntil then
					track.SpawnAnchor = position -- (jump pads) the launch budget is spent along the arc, not after it
					track.SpawnAnchorTime = now
				end
			end
		end
		-- D / M1: a grace window is not judged, but a displacement no locomotion explains during it still
		-- makes the position untrusted. Server-scripted states move the character themselves (trusted).
		if last ~= nil and now < track.GraceUntil and MovementValidator.CapFor(track.State) ~= nil then
			if (self:_teleportRatio(track, id, now, last.Position, position)) > 1 then
				distrust(track, now)
			end
		end
		track.Correction = nil
		table.clear(points)
		table.insert(points, { Time = now, Position = position })
		track.LastMoveTime = now
		track.MoveSpeed = 0 -- (2026-10-12) the history restarts here
		track.HoldEnd = -math.huge
		track.SpeedStrikes = 0
		track.AirSince = nil
		return demote, nil
	end

	local allowed = self:AllowedSpeed(id, now)

	-- Teleport: one displacement larger than anything possible since the last movement.
	local displacement = (position - last.Position).Magnitude
	if displacement > 1e-3 then
		-- (2026-10-12, live fix: lag stalls) a root that froze while moving (a replication stall) may catch up with
		-- up to MaxStall of motion; a root that stood still keeps the TrustedStall allowance (an idle hop, as before)
		local still = now - track.LastMoveTime
		local stalled = track.MoveSpeed >= V.StallMoveSpeed
		local ratio, detail =
			self:_teleportRatio(track, id, now, last.Position, position, if stalled then V.MaxStall else V.TrustedStall)
		local pending = track.Correction
		if ratio > 1 then
			if pending ~= nil and now < track.CorrectionUntil then
				-- M1: the client has not received the pull-back yet: pull back again, silently.
				return demote, pending
			end
			-- M1: report, pull back to the last validated position (the history keeps it) and distrust.
			local severity: Severity = if ratio > V.TeleportHighFactor then "High" else "Medium"
			if pending ~= nil then
				detail ..= "; still there after a pull-back"
			end
			self._report(id, "Movement.Teleport", severity, detail)
			track.Correction = last.Position
			track.CorrectionUntil = now + SECURITY.CorrectionHold
			track.LastMoveTime = now -- the client moves on from the pull-back target once it has it
			track.SpeedStrikes = 0
			track.AirSince = nil
			track.MoveSpeed = 0
			track.HoldEnd = -math.huge
			distrust(track, now)
			return demote, last.Position
		end
		-- (audit 2026-11-14, round 8: server_match#50 noclip) ValidationConfig.Movement.NoclipCheck: continuous motion (at most
		-- NoclipMaxGap after the previous movement; a stall catch-up's straight line is not its path) through solid geometry
		-- (the probe) is a teleport: reported and pulled back like the one above. Bots: never.
		local noclipProbe = self._noclipProbe
		if self._noclipCheck and noclipProbe ~= nil and not track.ServerDriven and still <= V.NoclipMaxGap then
			local blocked, wall = noclipProbe(id, last.Position, position)
			if blocked then
				if pending ~= nil and now < track.CorrectionUntil then
					return demote, pending -- M1: the client has not received the pull-back yet: pull back again, silently
				end
				self._report(
					id,
					"Movement.Teleport",
					"Medium",
					string.format("moved %.1f studs through solid geometry (%s)", displacement, wall or "solid geometry")
				)
				track.Correction = last.Position
				track.CorrectionUntil = now + SECURITY.CorrectionHold
				track.LastMoveTime = now -- the client moves on from the pull-back target once it has it
				track.SpeedStrikes = 0
				track.AirSince = nil
				track.MoveSpeed = 0
				track.HoldEnd = -math.huge
				distrust(track, now)
				return demote, last.Position
			end
		end
		-- (2026-10-12) the catch-up after a stall (or a stand): it anchors the speed windows below (Hold: the average
		-- over the whole stall); a stall catch-up past the TrustedStall allowance is distrusted, never dropping a flag
		-- (a stall and a client that moved, froze and hopped look the same)
		if still >= V.SpeedWindow * 0.5 then
			track.HoldStart = track.LastMoveTime
			track.HoldEnd = now
			track.HoldPosition = last.Position
			if
				stalled
				and still > V.TrustedStall
				and (self:_teleportRatio(track, id, now, last.Position, position, V.TrustedStall)) > 1
			then
				distrust(track, now, "CatchUp")
			end
		end
		track.LastMoveTime = now
	end
	if track.Correction ~= nil and now >= track.CorrectionUntil then
		track.Correction = nil -- M1: the client took the pull-back (its positions are consistent again)
	end

	-- (2026-10-12) the sustained-speed cap this sample allows (the sustained check below)
	local sustainCap = math.max(allowedWithoutSlide(self, track, id, now), MOVEMENT.Run.TopSpeed) -- (slide) without the burst
	if (sample.Grounded and sample.Relation == "Friendly") or sample.FriendlyNear == true or sample.WallFriendly == true then
		sustainCap = math.max(sustainCap, FASTEST_LOCOMOTION)
	end
	table.insert(points, { Time = now, Position = position, Allowed = sustainCap })
	while #points > 2 and now - points[1].Time > V.HistorySeconds do
		table.remove(points, 1)
	end
	if displacement > 1e-3 then
		-- (2026-10-12) the horizontal speed it moves at, kept while it stands still (was it moving when it froze?)
		local velocity = self:GetObservedVelocity(id)
		track.MoveSpeed = if velocity ~= nil then Vector3.new(velocity.X, 0, velocity.Z).Magnitude else 0
	end

	-- Speed and rise over the window.
	local oldest: Point? = nil
	for _, point in points do
		if now - point.Time <= V.SpeedWindow then
			oldest = point
			break
		end
	end
	if oldest ~= nil then
		-- (2026-10-12, live fix: lag stalls) a window that starts inside the latest stall (the root frozen at
		-- HoldPosition) starts at the stall's start instead (at most MaxStall + SpeedWindow back): the catch-up is
		-- the motion of the whole stall (over SpeedWindow alone it read as 2-6x the speed: Medium reports, distrust)
		local fromTime, fromPosition = oldest.Time, oldest.Position
		if oldest.Time >= track.HoldStart and oldest.Time < track.HoldEnd and (fromPosition - track.HoldPosition).Magnitude <= 1e-3 then
			fromTime = math.max(track.HoldStart, now - (V.MaxStall + V.SpeedWindow))
			fromPosition = track.HoldPosition
		end
		local span = now - fromTime
		if span >= V.SpeedWindow * 0.8 then
			local delta = position - fromPosition
			local horizontal = Vector3.new(delta.X, 0, delta.Z).Magnitude / span
			local limit = allowed * V.SpeedTolerance + V.SpeedSlack
			if horizontal > limit then
				track.SpeedStrikes += 1
				if track.SpeedStrikes >= V.SpeedStrikes and now >= track.NextSpeedReport then
					local severity: Severity = if horizontal > 2 * limit then "Medium" else "Low"
					self._report(
						id,
						"Movement.Speed",
						severity,
						string.format("%.1f studs/s in %s (limit %.1f)", horizontal, CharacterState.GetName(state), limit)
					)
					track.NextSpeedReport = now + V.SpeedWindow
					if severity == "Medium" then
						distrust(track, now, "Lag") -- M1: more than twice the envelope (2026-10-12: a lag burst can do it once)
					end
				end
			else
				track.SpeedStrikes = 0
			end
			local rise = delta.Y / span
			if rise > riseCap(track, now) * V.SpeedTolerance + V.SpeedSlack and now >= track.NextSpeedReport then
				self._report(id, "Movement.Speed", "Medium", string.format("rising %.1f studs/s", rise))
				track.NextSpeedReport = now + V.SpeedWindow
				distrust(track, now, "Lag") -- M1 (2026-10-12: a lag burst can do it once)
			end
		end
	end

	-- (2026-10-12, sustained over-speed; see the header) a steady speed hack is no lag artefact: pulled back to the
	-- window's start, which becomes the last validated position (hard: a carried flag drops). Bots: never.
	if not track.ServerDriven and track.Correction == nil then
		local first: Point? = nil
		local firstIndex = 0
		local cap = 0
		for index, point in points do
			if now - point.Time <= V.SustainWindow then
				if first == nil then
					first = point
					firstIndex = index
				end
				cap = math.max(cap, point.Allowed or 0)
			end
		end
		if first ~= nil then
			local fromTime, fromPosition = first.Time, first.Position
			if first.Time >= track.HoldStart and first.Time < track.HoldEnd and (fromPosition - track.HoldPosition).Magnitude <= 1e-3 then
				fromTime = math.max(track.HoldStart, now - (V.MaxStall + V.SustainWindow)) -- inside the latest stall
			end
			local span = now - fromTime
			local delta = position - fromPosition
			local speed = Vector3.new(delta.X, 0, delta.Z).Magnitude / math.max(span, 1e-3)
			local limit = cap * V.SustainTolerance
			if span >= V.SustainWindow * 0.9 and speed > limit then
				self._report(
					id,
					"Movement.Speed",
					"Medium",
					string.format(
						"%.1f studs/s for %.1f s in %s (sustained limit %.1f): pulled back",
						speed,
						span,
						CharacterState.GetName(state),
						limit
					)
				)
				for index = #points, firstIndex + 1, -1 do
					table.remove(points, index)
				end
				track.Correction = fromPosition
				track.CorrectionUntil = now + SECURITY.CorrectionHold
				track.LastMoveTime = now
				track.SpeedStrikes = 0
				track.AirSince = nil
				track.MoveSpeed = 0
				track.HoldEnd = -math.huge
				distrust(track, now)
				return demote, fromPosition
			end
		end
	end

	if sample.Grounded then
		track.LastGroundedPosition = position -- (audit 2026-11-13, decision 8, server_match#22) the flight pull-back target
	end
	-- Flight: hovering well above the ground without falling.
	local profile = CharacterState.GetInfo(state).Speed
	if now - track.LastMoveTime >= SECURITY.FrozenSeconds then
		-- M2 (Chat 24B): a root that has not moved at all is a frozen client (mobile backgrounding, a
		-- stall), not a flying one: the hover clock restarts when it moves again.
		track.AirSince = nil
	elseif not sample.Grounded and sample.Height > V.HoverMinHeight and profile ~= "WallSwim" and now >= track.LaunchUntil then
		-- (jump pads 2026-10-09: a sanctioned launch is not judged; its hover clock starts after it)
		local since = track.AirSince
		if since == nil then
			track.AirSince = now
			track.AirStartY = position.Y
		elseif now - since >= V.HoverTime then
			if position.Y > track.AirStartY - V.HoverMaxDrop then
				self._report(
					id,
					"Movement.Flight",
					"Medium",
					string.format("airborne %.1fs, %.1f studs up, no fall", now - since, sample.Height)
				)
				distrust(track, now) -- M1
				-- (audit 2026-11-13, decision 8, server_match#22) the second report without touching the ground pulls the root
				-- back to its last grounded position (bots: never)
				track.FlightStrikes += 1
				local grounded = track.LastGroundedPosition
				if self._flightPullBack and track.FlightStrikes >= 2 and grounded ~= nil and not track.ServerDriven then
					pullBackTo(track, now, grounded)
					return demote, grounded
				end
			end
			track.AirSince = now
			track.AirStartY = position.Y
		end
	else
		track.AirSince = nil
	end
	return demote, nil
end

--[[
	M1 (Chat 24B): false while a pull-back is pending and for DistrustSeconds after a teleport, a fast
	speed or rise report or a flight report (also after a displacement no locomotion explains during a
	grace window). Position consumers (flag touches) ignore untrusted positions.
]]
function MovementValidator.IsTrusted(self: Validator, id: CombatantId, now: number): boolean
	local track = self._tracks[id]
	if track == nil then
		return true
	end
	return track.Correction == nil and now >= track.DistrustUntil
end

--[[
	(2026-10-12, live fix: lag stalls) Whether a carried objective (the CTF flag) must drop: the movement failed in a
	way a lag spike does not explain (a teleport, flight, a grace-window displacement, a base-field pull-back, or a
	second Medium speed / rise report within DropRepeatWindow). A stall catch-up or one Medium report only distrusts.
]]
function MovementValidator.ShouldDropCarried(self: Validator, id: CombatantId, now: number): boolean
	local track = self._tracks[id]
	return track ~= nil and now < track.DropUntil
end

-- M1 (Chat 24B): the latest position that passed the checks (a teleported one never does), or nil.
function MovementValidator.GetValidatedPosition(self: Validator, id: CombatantId): Vector3?
	local track = self._tracks[id]
	if track == nil then
		return nil
	end
	local last = track.Points[#track.Points]
	return if last ~= nil then last.Position else nil
end

--[[
	M3 (Chat 24B): room for the kid body above the squid (FormFit's headroom ray, cast with `env`'s kid
	probes: world and grates) at the feet or at a look-ahead point along the server-observed motion (the
	replicated position trails a client that just left a low gap). A squid under a grate or in a low
	gap cannot become a kid.
]]
function MovementValidator.KidHeadroomNear(self: Validator, id: CombatantId, feet: Vector3, env: MovementTypes.Environment): boolean
	for _, point in self:SupportPoints(id, feet, nil, false) do
		if env.Raycast(point + Vector3.new(0, HEADROOM_START, 0), Vector3.new(0, HEADROOM_RISE, 0)) == nil then
			return true
		end
	end
	return false
end

--[[
	Physical plausibility of a client-requested state against the server's sample. Lenient about
	latency (the replicated position lags what the client saw when it asked), strict about
	impossible states:
	  grounded states   near the ground (GroundedStateLeniency), grounded within RecentGroundedWindow,
	                    in a grace window, or falling onto the ground within GroundContactTime
	  SquidSwimming     friendly ink under the character, at the look-ahead (FriendlyNear) or within
	                    InkRecentWindow ("NoFriendlyInk")
	  SquidWallSwimming an own-inked, swimmable wall beside it now or within InkRecentWindow
	                    ("NoFriendlyWall")
	  KidGround/SquidDry rejected while the server has seen enemy ink under the feet for longer than
	                    StateTimeout ("OnEnemyInk": the enemy-ink slowdown cannot be skipped)
]]
function MovementValidator.ValidateStateRequest(self: Validator, id: CombatantId, requested: StateId, sample: Sample, now: number): (boolean, string?)
	if not CharacterState.IsValidId(requested) then
		return false, "InvalidState"
	end
	local info = CharacterState.GetInfo(requested)
	if not info.Alive or not info.ClientRequestable then
		return false, "NotRequestable"
	end
	local track = self._tracks[id]

	if requested == Id.SquidWallSwimming then
		local observed = sample.WallFriendly == true
		local recent = track ~= nil and now - track.LastFriendlyWall <= SQUID_V.InkRecentWindow
		if not (observed or recent) then
			return false, "NoFriendlyWall"
		end
		-- B (Chat 24B): only a wall the server saw for this request refreshes the recent window (else
		-- alternating requests would keep refreshing it off the wall forever).
		if observed and track ~= nil then
			track.LastFriendlyWall = now
		end
		return true, nil
	end

	if info.Grounded then
		-- Right after a spawn or server teleport the replicated position lags the client's landing (D:
		-- the pending spawn keeps grounded requests lenient after its movement-check exemption ended).
		local inGrace = track ~= nil and (now < track.GraceUntil or track.SpawnPending or next(track.Exempt) ~= nil)
		local recentlyGrounded = track ~= nil and now - track.LastGroundedTime <= V.RecentGroundedWindow
		if not (inGrace or sample.Grounded or sample.Height <= V.GroundedStateLeniency or recentlyGrounded) then
			-- Latency fix: the server still sees the fall, but it touches down within GroundContactTime.
			local timeToGround = self:_timeToGround(id, sample.Height)
			if timeToGround == nil or timeToGround > V.GroundContactTime then
				return false, "NotGrounded"
			end
		end
	end

	if info.Submerged then
		local observed = sample.Relation == "Friendly" or sample.FriendlyNear == true
		local recent = track ~= nil and now - track.LastFriendlyGround <= SQUID_V.InkRecentWindow
		if not (observed or recent) then
			return false, "NoFriendlyInk"
		end
		if observed and track ~= nil then
			track.LastFriendlyGround = now -- B (Chat 24B): observed ink only
		end
	elseif (requested == Id.KidGround or requested == Id.SquidDry) and track ~= nil then
		-- Long on enemy ink and still enemy ink along the observed motion (leaving it is fine).
		local hostile = track.HostileSince
		if hostile ~= nil and now - hostile > SQUID_V.StateTimeout and sample.HostileAhead ~= false then
			return false, "OnEnemyInk"
		end
	end
	return true, nil
end

return MovementValidator
