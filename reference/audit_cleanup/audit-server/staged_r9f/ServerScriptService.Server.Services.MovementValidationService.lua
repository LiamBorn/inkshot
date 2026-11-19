--!strict
--[[
	MovementValidationService — server sanity checks on client-owned movement (ARCHITECTURE §9
	"trust but verify", CONTRACTS §6).

	A server tick (WorldConfig.ServerTickRate) samples every character: ground under the feet with the
	same 9-ray footprint probe as the client (walkable only, body collision group) cast from the root
	centre (a collider resting on the floor — before the client driver lifts it, or while it lags —
	still finds the floor), height above the ground, and the ink at the probe hit from TurfGridService
	(owner + relation to the combatant's PaintOwnerId: the same single-cell lookup the client does).
	The private MovementValidator checks per-state speed envelopes with tolerance and momentum grace,
	vertical rise, teleports, hovering and ink-dependent states; violations go to
	SecurityService:ReportViolation (never kicks) and to the Flagged signal. A confirmed squid state the
	server cannot support for ValidationConfig.Squid.StateTimeout is demoted (SetState) to the plausible one.
	The sample also validates client state requests (registered with
	CharacterService:SetStateRequestValidator), latency-tolerant: see MovementValidator.

	Squid support (Chat 06), computed only when a squid state needs it:
	  * FriendlyNear — friendly ink under the character or under look-ahead points along its
	    server-observed motion (InkLookahead): the replicated position trails the client's.
	  * WallFriendly — an own-inked, wall-swimmable wall within ProbeLength + WallReach of the wall
	    probe height, probed along the body facing and WallProbeDirections compass directions (and at
	    the look-ahead points).

	Public API (CONTRACTS §6): GetGroundSample(id), ValidateStateRequest(id, requested).
	Additive: Flagged: Signal<(CombatantId, category, severity, detail)>, GrantGrace(id, seconds)
	(server systems that move characters themselves: knockback, launches, scripted teleports);
	Chat 06: IsOnEnemyInk(id) (the enemy-ink exposure rule DamageService applies: grounded on hostile
	ink and not submerged, from the server sample).
	Chat 24B (security, SECURITY.md §4 M1 / M3): a teleport is pulled back (the root is moved to the last
	validated position; the move replicates to the owner). IsTrusted(id) is false while a pull-back is
	pending and for a short window after a teleport / fast speed / flight report (position consumers:
	flag touches); GetTrustedPosition(id) is the latest validated position, nil while untrusted;
	CheckNow(id) runs the checks at once (before a combatant enters a server-scripted state, S2). A
	squid that asks to become a kid needs headroom for the kid body (M3, "NoHeadroom"). Bots are
	server-simulated: always trusted, never pulled back.

	Forms (Chat 06B): every sample is taken with the probes of a form (MovementEnvironment.ApplyForm):
	the current server state's form for the tick and GetGroundSample, the REQUESTED state's form for a
	state request. Squid samples fall through grates and rails like the client's squid probes; kid
	samples stand on them and on rail tops under the footprint (RailProbe). The service also keeps
	every grate/rail in Workspace in the Grate collision group (Movement/Grates.Watch).
	Admin panel 2026-10-08 (movement helper, CONTRACT §6): SetExempt(id, on, reason?) exempts a
	combatant from the movement checks while any reason holds it (admin fly: no Speed / Rise / Teleport /
	Flight reports, no pull-back); when the last reason ends, the history resets at the body's current
	position and SecurityConfig HandBackGrace applies. IsExempt(id).
	Jump pads 2026-10-09: before each player sample is judged, the feet motion since the previous sample is
	tested against the active map's jump pads (Shared/Movement/JumpPads): passing over a pad top, or
	entering its launch column from outside, sanctions the client's launch (MovementValidator.GrantLaunch:
	the take-off rise, no Flight report until it is back at the pad's height). IsLaunching(id).
	(weekly quests, 2026-10-10, server helper; reference/quests/CONTRACT.md §5) Launched: Signal<(CombatantId)> fires
	once per jump pad launch it sanctions (the take-off frames that touch the pad again within half the pad's flight
	time are the same launch); QuestService counts the jump pad quests from it.
	Base forcefields (2026-10-11, user request: "other team members cannot go inside your base through it"): the
	validator's fence (MovementValidator.SetFence) is "the root is inside a base zone of another team than the
	combatant's" (Shared/Maps/BaseFields, BaseFieldConfig.Movement). A player there is pulled back to its last
	position outside; a bot (server-driven, never pulled back otherwise) is put back there too.
	Lag stalls (2026-10-12, live fix; reference/live_fix_movement): a root that froze while moving may catch up with up to
	PlayerConfig MaxStall (3 s) of motion without a pull-back (MovementValidator). ShouldDropCarried(id): whether a
	carried objective (the CTF flag) must drop; a stall catch-up or one Medium speed report only distrusts (IsTrusted).
	Slides (GameplayNew 2026-10-14, reference/gameplay_new_live/slide): RequestSlide (empty payload, Slide.validateRequest) from a
	client that started a slide: a player whose server state is a kid one and whose last grant is SlideConfig.Server.Cooldown
	old gets the burst's speed envelope (MovementValidator.GrantSlide: Slide.GrantSpeed for Slide.GrantSeconds); refusals are
	silent (an ungranted slide still fits the normal envelope). Off while SlideConfig's Enabled attribute is false. IsSliding(id).
	(audit 2026-11-14, round 8: server_match#50 noclip) ValidationConfig.Movement.NoclipCheck (OFF): the validator's noclip
	probe (noclipProbe, MovementValidator.ThroughWall): with the switch on, a client move whose path passes through solid
	geometry is pulled back as a teleport.
	(audit 2026-11-14, round 8b: the bot validation fast path) ValidationConfig.Movement.BotFastPath (OFF): a bot's sample stops after
	the validator's base fence (MovementValidator's header: the checks that judge client-owned motion are skipped; the
	ground sample, the ink support and demotions, the fence and the history stay). SetBotFastPath(on?) (dev / A-B) sets it
	at runtime; nil = the config's value.
	Owner: Chat 03 (ink sampling, squid rules, latency fix: Chat 06; forms, grates: Chat 06B).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Paint = require(ReplicatedStorage.Shared.Types.Paint)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local BaseFieldConfig = require(ReplicatedStorage.Shared.Config.BaseFieldConfig)
local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Grates = require(ReplicatedStorage.Shared.Movement.Grates)
local GroundProbe = require(ReplicatedStorage.Shared.Movement.GroundProbe)
local JumpPads = require(ReplicatedStorage.Shared.Movement.JumpPads)
local Slide = require(ReplicatedStorage.Shared.Movement.Slide) -- (GameplayNew slide 2026-10-14)
local Net = require(ReplicatedStorage.Shared.Networking.Net) -- (GameplayNew slide) RequestSlide
local MovementEnvironment = require(ReplicatedStorage.Shared.Movement.MovementEnvironment)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local CharacterService = require(script.Parent.CharacterService)
local SecurityService = require(script.Parent.SecurityService)
local TurfGridService = require(script.Parent.TurfGridService)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local MovementValidator = require(script.MovementValidator)

type CombatantId = Core.CombatantId
type Signal<T...> = Core.Signal<T...>
type StateId = CharacterState.StateId

-- CONTRACTS §6 shape.
export type GroundSample = {
	Grounded: boolean,
	OwnerId: number,
	Relation: Paint.InkRelation,
	Normal: Vector3?,
	Part: BasePart?,
}

local Id = CharacterState.Id
local BODY = PlayerConfig.Body
local V = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement -- (audit 2026-11-12, D4 / shared#3) server only
local SECURITY_MOVEMENT = SecurityConfig.Validation.Movement
local TICK = 1 / WorldConfig.ServerTickRate

local MovementValidationService = {
	Name = "MovementValidationService",
	Dependencies = { "CharacterService", "TurfGridService", "SecurityService" },

	Flagged = (nil :: any) :: Signal<CombatantId, string, MovementValidator.Severity, string>,
	-- (weekly quests, 2026-10-10) a player's jump pad launch was sanctioned (once per launch)
	Launched = Signal.new() :: Signal<CombatantId>,
}

local log = Log.new("MovementValidationService")
local validator: MovementValidator.Validator = nil :: any
local environment: MovementEnvironment.RobloxEnvironment = nil :: any
-- (audit 2026-11-14, round 8: server_match#50 noclip) the noclip probe's own environment (the squid form)
local noclipEnvironment: MovementEnvironment.RobloxEnvironment = nil :: any
local botFastPathOverride: boolean? = nil -- (audit 2026-11-14, round 8b: the bot validation fast path) SetBotFastPath; nil = the config's
local probe = GroundProbe.newHit()
local railHit: MovementTypes.RailHit = { Position = Vector3.zero, Normal = Vector3.yAxis, Instance = nil, Offset = Vector3.zero }
local samples: { [CombatantId]: MovementValidator.Sample } = {}
local padFeet: { [CombatantId]: Vector3 } = {} -- (jump pads) a player's feet at its previous sample
local launchedAt: { [CombatantId]: number } = {} -- (weekly quests) when Launched last fired for a player
local slideGrants: { [CombatantId]: number } = {} -- (GameplayNew slide 2026-10-14) a player's last granted slide
local feetOffset = CharacterRig.GetFeetOffset()
-- (audit 2026-11-14, round 8: server_match#50 noclip) the probe runs at the squid ball's centre above the feet (every gap
-- a squid fits through is open at that height): this far from the root (feetOffset above the feet)
local SQUID_FORM = CharacterRig.GetFormExtents("Squid")
local NOCLIP_LIFT = Vector3.new(0, SQUID_FORM.Bottom + SQUID_FORM.Radius - feetOffset, 0)
local accumulator = 0

local function now(): number
	return os.clock()
end

-- The probe form for a state (Chat 06B): squid states probe like squids (through grates).
local function formOf(state: StateId): MovementValidator.Form
	return if CharacterState.GetInfo(state).Form == "Squid" then "Squid" else "Kid"
end

local function emptySample(time: number): MovementValidator.Sample
	return {
		Grounded = false,
		OwnerId = 0,
		Relation = "Neutral",
		Normal = nil,
		Part = nil,
		Height = math.huge,
		Time = time,
		Form = "Kid",
		FriendlyNear = nil,
		WallFriendly = nil,
		HostileAhead = nil,
	}
end

local function viewerOwner(id: CombatantId): number
	local combatant = CharacterService:GetCombatant(id)
	return if combatant ~= nil then combatant.PaintOwnerId else 0
end

-- Owner of the paint cell at a raycast hit (0 = none / neutral / not a paint surface).
local function ownerAt(instance: Instance?, position: Vector3, normal: Vector3): number
	if instance == nil or not instance:IsA("BasePart") then
		return 0
	end
	return TurfGridService:GetOwnerOnSurface(instance, position, normal).OwnerId
end

-- Samples the ground under a root part with the probes of `form` (writes into `sample`).
local function sampleRoot(id: CombatantId, root: BasePart, sample: MovementValidator.Sample, time: number, form: MovementValidator.Form)
	environment.ApplyForm(form)
	sample.Form = form
	local feet = root.Position - Vector3.new(0, feetOffset, 0)
	-- Cast from the root centre (nothing can be between it and the feet but the collider itself), so a
	-- collider resting on the floor (feet below the floor) still finds it.
	local grounded = GroundProbe.Probe(
		environment,
		feet,
		feetOffset,
		V.GroundedTolerance,
		BODY.FootProbeRadius,
		BODY.WalkableNormalY,
		BODY.ClearStepThreshold,
		probe
	)
	-- Kids also stand on rail tops under the footprint circle (INKWAVE _railFeet, like the client).
	local railProbe = environment.RailProbe
	if form == "Kid" and railProbe ~= nil and railProbe(feet, feetOffset, V.GroundedTolerance, BODY.FootProbeRadius, railHit) then
		if not grounded or railHit.Position.Y > probe.Position.Y then
			grounded = true
			probe.Hit = true
			probe.Position = railHit.Position
			probe.Normal = railHit.Normal
			probe.Instance = railHit.Instance
		end
	end
	sample.Grounded = grounded
	sample.Normal = if grounded then probe.Normal else nil
	local part = if grounded then probe.Instance else nil
	sample.Part = if part ~= nil and part:IsA("BasePart") then part else nil
	sample.FriendlyNear = nil
	sample.WallFriendly = nil
	sample.HostileAhead = nil
	if grounded then
		local owner = ownerAt(probe.Instance, probe.Position, probe.Normal)
		sample.OwnerId = owner
		sample.Relation = MovementEnvironment.RelationOf(owner, viewerOwner(id))
		sample.Height = math.max(0, feet.Y - probe.Position.Y)
	else
		sample.OwnerId = 0
		sample.Relation = "Neutral"
		local position = environment.Raycast(root.Position, Vector3.new(0, -(feetOffset + V.ProbeLength), 0))
		sample.Height = if position ~= nil then math.max(0, feet.Y - position.Y) else math.huge
	end
	sample.Time = time
end

local function sampleFor(id: CombatantId, time: number): MovementValidator.Sample
	local sample = samples[id]
	if sample == nil then
		sample = emptySample(time)
		samples[id] = sample
	end
	return sample
end

local function sampleTurf(part: BasePart, position: Vector3, normal: Vector3): MovementEnvironment.InkSample
	return TurfGridService:GetOwnerOnSurface(part, position, normal)
end

-- Ink queries over the server raycasts for one combatant (TurfGrid cells relative to its owner id).
local function inkEnvironment(id: CombatantId): MovementTypes.Environment
	local viewer = viewerOwner(id)
	local env: MovementTypes.Environment = { Raycast = environment.Raycast, GroundRelation = nil, WallRelation = nil }
	MovementEnvironment.BindInk(env, sampleTurf, function(ownerId: number): Paint.InkRelation
		return MovementEnvironment.RelationOf(ownerId, viewer)
	end)
	return env
end

local function feetOf(root: BasePart): Vector3
	return root.Position - Vector3.new(0, feetOffset, 0)
end

-- Friendly ink under the character or a look-ahead point (SquidSwimming support; `generous` for
-- requests: the client asked from a position the server has not seen yet).
local function friendlyGroundNear(id: CombatantId, root: BasePart, generous: boolean): boolean
	return validator:FriendlyGroundNear(id, feetOf(root), feetOffset, inkEnvironment(id), root.CFrame.LookVector, generous)
end

-- An own-inked, swimmable wall beside the character or a look-ahead point (SquidWallSwimming support).
local function friendlyWallNear(id: CombatantId, root: BasePart, generous: boolean): boolean
	return validator:FriendlyWallNear(id, feetOf(root), root.CFrame.LookVector, inkEnvironment(id), generous)
end

-- Fills the squid support fields a state needs (only then: they cost extra raycasts).
local function addSquidSupport(id: CombatantId, root: BasePart, sample: MovementValidator.Sample, state: StateId)
	if state == Id.SquidWallSwimming then
		sample.WallFriendly = friendlyWallNear(id, root, false)
	elseif state == Id.SquidSwimming and sample.Relation ~= "Friendly" then
		sample.FriendlyNear = friendlyGroundNear(id, root, false)
	end
end

-- M1 (Chat 24B): moves a player's root back to `target` (server writes to the root replicate to its
-- owner). Bots are server-simulated and never pulled back.
local function pullBack(combatant: Core.Combatant, root: BasePart, target: Vector3)
	if combatant.Player == nil then
		return
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = root.CFrame.Rotation + target
end

--[[
	(audit 2026-11-14, round 8: server_match#50 noclip) MovementValidator's noclip probe, asked only while
	ValidationConfig.Movement.NoclipCheck is on: the straight path between two root positions, at the squid ball's height
	and with the squid collider's collision group (grates and rails never count, nor characters or non-colliding parts),
	passes through solid geometry (MovementValidator.ThroughWall). Its own environment: the shared one keeps each
	sample's form.
]]
local function noclipProbe(_id: CombatantId, from: Vector3, to: Vector3): (boolean, string?)
	noclipEnvironment.ApplyForm("Squid") -- a no-op once the squid group is applied
	return MovementValidator.ThroughWall(
		noclipEnvironment.Raycast,
		from + NOCLIP_LIFT,
		to + NOCLIP_LIFT,
		V.NoclipOppositeDot,
		V.NoclipMinDepth
	)
end

--[[
	Jump pads (2026-10-09): MovementController launches its character when the feet stand on a pad. The
	feet motion since this player's previous sample passing over a pad top, or entering the pad's launch
	column from outside (a replication gap skipped the take-off), sanctions that launch before the checks
	see the rise. Bots are server-simulated (never launched, never judged).
]]
local function notePads(id: CombatantId, root: BasePart, time: number)
	local feet = feetOf(root)
	local from = padFeet[id] or feet
	padFeet[id] = feet
	for _, pad in JumpPads.Active(time) do
		if JumpPads.Touches(pad, from, feet) or JumpPads.Enters(pad, from, feet) then
			validator:GrantLaunch(id, pad.Rise, pad.Forward, pad.Flight + JumpPads.Config.Validation.WindowSlack, time)
			local last = launchedAt[id] -- (weekly quests) one Launched per launch
			if last == nil or time - last >= pad.Flight * 0.5 then
				launchedAt[id] = time
				MovementValidationService.Launched:Fire(id)
			end
			return
		end
	end
end

-- One validation step for a combatant with a root (the tick, and CheckNow).
local function observe(combatant: Core.Combatant, root: BasePart, time: number)
	local id = combatant.Id
	if combatant.Player ~= nil then
		notePads(id, root, time)
	end
	local sample = sampleFor(id, time)
	local state = CharacterService:GetState(id)
	sampleRoot(id, root, sample, time, formOf(state))
	addSquidSupport(id, root, sample, state)
	local demote, correction, reason = validator:Observe(id, time, root.Position, sample, state)
	if correction ~= nil then
		if reason == "BaseField" and combatant.Player == nil then
			-- (2026-10-11, base forcefields) a bot in another team's base goes back out (the server drives it)
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = root.CFrame.Rotation + correction
		else
			pullBack(combatant, root, correction)
		end
	end
	if demote ~= nil and CharacterService:GetState(id) == state then
		CharacterService:SetState(id, demote, "MovementValidation")
	end
end

local function sampleAll()
	local time = now()
	for _, combatant in CharacterService:GetCombatants() do
		local root: BasePart? = CharacterService:GetRootPart(combatant.Id)
		if root ~= nil then
			observe(combatant, root, time)
		end
	end
end

--[[
	(GameplayNew slide 2026-10-14; reference/gameplay_new_live/slide) RequestSlide: the client started a slide. A player whose
	server state is a kid one and whose last grant is SlideConfig.Server.Cooldown old gets the burst's speed envelope
	(MovementValidator.GrantSlide). Returns why not (nil = granted); refusals are silent.
]]
local function onSlideRequest(player: Player): string?
	local combatant = CharacterService:GetCombatantByPlayer(player)
	if combatant == nil then
		return "NoCombatant"
	end
	local id = combatant.Id
	local time = now()
	local why = Slide.WhyNotGrant(CharacterService:GetState(id), slideGrants[id], time)
	if why ~= nil then
		return why
	end
	slideGrants[id] = time
	validator:GrantSlide(id, Slide.GrantSpeed(), Slide.GrantSeconds(), time)
	return nil
end

function MovementValidationService:Init()
	local flagged: Signal<CombatantId, string, MovementValidator.Severity, string> = Signal.new()
	self.Flagged = flagged
	validator = MovementValidator.new(function(id: CombatantId, category: string, severity: MovementValidator.Severity, detail: string)
		local combatant = CharacterService:GetCombatant(id)
		local player: Player? = if combatant then combatant.Player else nil
		SecurityService:ReportViolation(player, category, severity, string.format("combatant %d: %s", id, detail))
		log:Debug("%s %s combatant %d: %s", severity, category, id, detail)
		flagged:Fire(id, category, severity, detail)
	end)
	environment = MovementEnvironment.new({})
	-- (audit 2026-11-14, round 8: server_match#50 noclip) the probe (the validator asks it only while NoclipCheck is on)
	noclipEnvironment = MovementEnvironment.new({})
	validator:SetNoclipProbe(noclipProbe)
	-- (audit 2026-11-14, round 8b: the bot validation fast path) an override set before Init (SetBotFastPath)
	if botFastPathOverride ~= nil then
		validator:SetBotFastPath(botFastPathOverride)
	end
	-- (2026-10-11, base forcefields) nobody stays inside another team's base zone
	if BaseFieldConfig.Movement.Enabled then
		validator:SetFence(function(id: CombatantId, position: Vector3): boolean
			local combatant = CharacterService:GetCombatant(id)
			local team = if combatant ~= nil and type(combatant.TeamId) == "number" then combatant.TeamId else 0
			return BaseFields.IsEnemyZone(team, position, BaseFieldConfig.Movement.ZonePad)
		end)
	end

	CharacterService.CharacterSpawned:Connect(function(combatant: Core.Combatant, model: Model)
		local root = CharacterRig.FindRoot(model)
		-- Players: grace until the server first sees the character grounded (a joining client can
		-- stall the replicated character in the air after it landed). Bots are server-simulated.
		validator:Reset(combatant.Id, if root then root.Position else nil, now(), V.SpawnGrace, combatant.Player ~= nil)
		padFeet[combatant.Id] = nil -- (jump pads) a new life starts its pad history at the spawn
		validator:SetServerDriven(combatant.Id, combatant.Player == nil, now()) -- Chat 24B: bots
		-- (Chat 28, QA) a client still booting (no ClientReady yet) does not simulate the spawn drop:
		-- the spawn grace waits for it (at most ClientBootGraceCap), no false "no fall" flight report
		if combatant.Player ~= nil and not CharacterService:IsClientReady(combatant.Id) then
			validator:HoldForClient(combatant.Id, now() + SECURITY_MOVEMENT.ClientBootGraceCap, now())
		end
	end)
	CharacterService.ClientReady:Connect(function(combatant: Core.Combatant)
		validator:ReleaseClientHold(combatant.Id, now())
	end)
	CharacterService.CharacterRemoving:Connect(function(combatant: Core.Combatant, _model: Model)
		validator:Reset(combatant.Id, nil, now(), nil)
		samples[combatant.Id] = nil
		padFeet[combatant.Id] = nil
	end)
	CharacterService.CombatantRemoving:Connect(function(combatant: Core.Combatant)
		validator:Untrack(combatant.Id)
		samples[combatant.Id] = nil
		padFeet[combatant.Id] = nil
		launchedAt[combatant.Id] = nil
		slideGrants[combatant.Id] = nil -- (GameplayNew slide)
	end)
	CharacterService:SetStateRequestValidator(function(id: CombatantId, requested: StateId): (boolean, string?)
		return MovementValidationService:ValidateStateRequest(id, requested)
	end)
	-- (GameplayNew slide 2026-10-14) RequestSlide: the burst's speed envelope (a missing Remotes entry only logs)
	local registered, problem = pcall(function()
		Net.Server.SetValidator("RequestSlide", Slide.validateRequest)
		Net.Server.On("RequestSlide", function(player: Player, _payload: any)
			onSlideRequest(player)
		end)
	end)
	if not registered then
		log:Warn("RequestSlide is not registered: %s", tostring(problem))
	end
end

function MovementValidationService:Start()
	-- Grates and rails in Workspace join the Grate collision group (kids stand, squids pass); a map
	-- registration re-checks them (Chat 06B).
	Grates.Watch() -- for the whole session
	TurfGridService.SurfacesRegistered:Connect(function()
		Grates.ApplyAll()
	end)
	RunService.Heartbeat:Connect(PerfProbe.Wrap("MovementValidationService", function(dt: number)
		accumulator += dt
		if accumulator < TICK then
			return
		end
		accumulator = math.min(accumulator - TICK, TICK)
		sampleAll()
	end))
end

--[[
	The server's latest ground sample for a combatant (refreshed on demand when older than a tick).
	Relation is the ink under the feet relative to the combatant (Friendly / Hostile / Neutral).
	Enemy-ink damage and ink refill use this, never the client's claim.
]]
function MovementValidationService:GetGroundSample(id: CombatantId): GroundSample
	local time = now()
	local sample = samples[id]
	local form: MovementValidator.Form = formOf(CharacterService:GetState(id))
	if sample == nil or time - sample.Time > TICK or sample.Form ~= form then
		local root: BasePart? = CharacterService:GetRootPart(id)
		if root == nil then
			return emptySample(time)
		end
		sample = sampleFor(id, time)
		sampleRoot(id, root, sample, time, form)
	end
	return sample :: any
end

--[[
	Additive (Chat 06): the enemy-ink exposure rule (INKWAVE onEnemy = grounded AND enemy ink AND NOT
	submerged) from the server sample and the server state. DamageService applies the damage.
]]
function MovementValidationService:IsOnEnemyInk(id: CombatantId): boolean
	local info = CharacterState.GetInfo(CharacterService:GetState(id))
	if not info.Alive or info.Submerged then
		return false
	end
	local sample = MovementValidationService:GetGroundSample(id)
	return sample.Grounded == true and sample.Relation == "Hostile"
end

-- Physical plausibility of a client state request (CharacterService calls it before confirming).
function MovementValidationService:ValidateStateRequest(id: CombatantId, requested: StateId): (boolean, string?)
	local time = now()
	local root: BasePart? = CharacterService:GetRootPart(id)
	local sample = samples[id]
	-- The requested state's own probes decide (a squid request is checked through grates).
	local form: MovementValidator.Form = if CharacterState.IsValidId(requested) then formOf(requested) else "Kid"
	if sample == nil or time - sample.Time > TICK or sample.Form ~= form then
		if root == nil then
			return false, "NoCharacter"
		end
		sample = sampleFor(id, time)
		sampleRoot(id, root, sample, time, form)
	end
	local current = sample :: MovementValidator.Sample
	-- The shared environment may hold another combatant's form: the support probes use this one's.
	environment.ApplyForm(form)
	if root ~= nil and CharacterState.IsValidId(requested) then
		if requested == Id.SquidWallSwimming and current.WallFriendly ~= true then
			current.WallFriendly = friendlyWallNear(id, root, true)
		elseif requested == Id.SquidSwimming and current.Relation ~= "Friendly" and current.FriendlyNear ~= true then
			current.FriendlyNear = friendlyGroundNear(id, root, true)
		elseif (requested == Id.KidGround or requested == Id.SquidDry) and current.Grounded and current.Relation == "Hostile" then
			current.HostileAhead = validator:HostileAllAround(id, feetOf(root), feetOffset, inkEnvironment(id))
		end
		-- M3 (Chat 24B): a squid turning into a kid needs room for the kid body (the kid probes applied
		-- above see grates). Players only: a bot's driver runs FormFit on the server itself.
		local combatant = CharacterService:GetCombatant(id)
		local isPlayer = combatant ~= nil and combatant.Player ~= nil
		if isPlayer and form == "Kid" and formOf(CharacterService:GetState(id)) == "Squid" then
			if not validator:KidHeadroomNear(id, feetOf(root), environment) then
				return false, "NoHeadroom"
			end
		end
	end
	return validator:ValidateStateRequest(id, requested, current, time)
end

--[[
	Chat 24B (M1): whether the combatant's position can be trusted right now (false while a teleport
	pull-back is pending and for SecurityConfig.Validation.Movement.DistrustSeconds after a teleport,
	fast speed / rise or flight report). Bots (server-simulated) and unknown ids are trusted.
]]
function MovementValidationService:IsTrusted(id: CombatantId): boolean
	local combatant = CharacterService:GetCombatant(id)
	if combatant == nil or combatant.Player == nil then
		return true
	end
	return validator:IsTrusted(id, now())
end

--[[
	(2026-10-12, live fix: lag stalls) Whether a carried objective (ObjectiveService: the CTF flag) must drop: the movement
	failed in a way a lag spike does not explain (a teleport, flight, a grace-window displacement, a base-field pull-back,
	repeated Medium speed / rise reports). A stall catch-up or a single lag-type report only distrusts the carrier
	(IsTrusted: no capture meanwhile). Bots (server-simulated) and unknown ids: false.
]]
function MovementValidationService:ShouldDropCarried(id: CombatantId): boolean
	local combatant = CharacterService:GetCombatant(id)
	if combatant == nil or combatant.Player == nil then
		return false
	end
	return validator ~= nil and validator:ShouldDropCarried(id, now())
end

--[[
	Chat 24B (M1 / F): the latest root position that passed the movement checks (a teleported position
	never does), or nil while the combatant is not trusted or has not been sampled. Bots: their root.
]]
function MovementValidationService:GetTrustedPosition(id: CombatantId): Vector3?
	local combatant = CharacterService:GetCombatant(id)
	if combatant == nil then
		return nil
	end
	if combatant.Player == nil then
		return CharacterService:GetPosition(id)
	end
	if not validator:IsTrusted(id, now()) then
		return nil
	end
	return validator:GetValidatedPosition(id)
end

--[[
	Chat 24B (B1): the horizontal speed the movement checks allow the combatant right now (its state's
	envelope with momentum and tolerance, the Movement.Speed limit): a client-replicated velocity above it
	is not real. Bots and untracked combatants: math.huge.
]]
function MovementValidationService:GetSpeedEnvelope(id: CombatantId): number
	local combatant = CharacterService:GetCombatant(id)
	if combatant == nil or combatant.Player == nil then
		return math.huge
	end
	return validator:AllowedSpeed(id, now()) * V.SpeedTolerance + V.SpeedSlack
end

--[[
	Chat 24B (S2): runs the movement checks for `id` right now (a teleport is reported and pulled back at
	once) and returns IsTrusted. Callers: systems about to put the combatant into a server-scripted
	state, which the checks exempt (a teleport made just before would otherwise be laundered).
]]
function MovementValidationService:CheckNow(id: CombatantId): boolean
	local combatant = CharacterService:GetCombatant(id)
	local root: BasePart? = CharacterService:GetRootPart(id)
	if combatant ~= nil and root ~= nil then
		observe(combatant, root, now())
	end
	return self:IsTrusted(id)
end

-- Additive: suspends checks for `seconds` (server-applied launches, knockback, teleports).
function MovementValidationService:GrantGrace(id: CombatantId, seconds: number)
	if type(seconds) ~= "number" or not (seconds > 0) then
		error("MovementValidationService:GrantGrace: seconds must be a positive number", 2)
	end
	validator:GrantGrace(id, seconds, now())
end

--[[
	Admin panel 2026-10-08 (CONTRACT §6): exempts `id` from the movement checks while any `reason`
	(default "Admin") holds it. Turning the last reason off resets the history at the current root
	position with HandBackGrace (the checks resume from where the body is).
]]
function MovementValidationService:SetExempt(id: CombatantId, on: boolean, reason: string?)
	if type(id) ~= "number" then
		error("MovementValidationService:SetExempt: id must be a number", 2)
	end
	if type(on) ~= "boolean" then
		error("MovementValidationService:SetExempt: on must be a boolean", 2)
	end
	if reason ~= nil and (type(reason) ~= "string" or reason == "") then
		error("MovementValidationService:SetExempt: reason must be a non-empty string or nil", 2)
	end
	local root: BasePart? = if on then nil else CharacterService:GetRootPart(id)
	validator:SetExempt(id, on, reason or "Admin", now(), if root ~= nil then root.Position else nil)
end

-- Admin panel 2026-10-08: whether any SetExempt reason holds `id`.
function MovementValidationService:IsExempt(id: CombatantId): boolean
	return validator ~= nil and validator:IsExempt(id)
end

-- Jump pads 2026-10-09: whether a sanctioned jump pad launch (MovementValidator.GrantLaunch) is in the air.
function MovementValidationService:IsLaunching(id: CombatantId): boolean
	return validator ~= nil and validator:IsLaunching(id, now())
end

-- (GameplayNew slide 2026-10-14) whether a granted slide (RequestSlide -> MovementValidator.GrantSlide) still lifts the envelope.
function MovementValidationService:IsSliding(id: CombatantId): boolean
	return validator ~= nil and validator:IsSliding(id, now())
end

--[[
	(audit 2026-11-14, round 8b: the bot validation fast path) Dev / A-B measurements only (a playtest probe): turns the bot
	fast path (ValidationConfig.Movement.BotFastPath) on or off for this server's validator; nil = the config's value.
]]
function MovementValidationService:SetBotFastPath(on: boolean?)
	if on ~= nil and type(on) ~= "boolean" then
		error("MovementValidationService:SetBotFastPath: on must be a boolean or nil", 2)
	end
	botFastPathOverride = on
	if validator ~= nil then
		validator:SetBotFastPath(on)
	end
end

return MovementValidationService
