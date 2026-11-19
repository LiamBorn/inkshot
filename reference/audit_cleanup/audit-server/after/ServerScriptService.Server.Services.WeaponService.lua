--!strict
--[[
	WeaponService — equipped weapons and authoritative firing for humans (remotes) and bots (direct
	calls with the same WeaponFireRequest).

	Public API (CONTRACTS §6):
		ShotResolved: Signal<(CombatantId, WeaponFireRequest)>
		:Equip(combatantId, loadout): boolean        -- writes record WeaponId / SubWeaponId / SpecialId
		:GetLoadout(combatantId): Loadout?
		:SubmitFire(combatantId, request): (boolean, string?)
		:SubmitAction(combatantId, request): (boolean, string?)
		:SubmitDodgeRoll(combatantId, request): (boolean, string?)
		:IsBusy(combatantId): boolean
		:ResetCombatant(combatantId)
	Additive: ShotRejected: Signal<(CombatantId, reason)>, :GetMuzzlePosition(combatantId, direction),
		:SetAim(combatantId, yaw, pitch) (bots), :GetStats(), :ResetStats(), :GetFireSequence(id).
		Chat 25: :GetShotBatchStats(), :SetShotBatching(enabled), :IsShotBatching() — shots go out as
		batched ShotsFired (ShotBatcher).

	Fire pipeline (the first failure rejects; reject reasons in parentheses, security category if the
	reject is reported): schema (Malformed, Weapon.Malformed) -> combatant (NoCombatant) -> Seq
	(Duplicate / SequenceJump, Weapon.Sequence) -> equipped weapon (NotEquipped / ArchetypeUnavailable,
	Weapon.NotEquipped) -> clock skew (ClockSkew, Weapon.ClockSkew) -> match phase controls lock
	(ControlsLocked) -> character alive in a CanFire state (CannotFire) -> rate (FireRate,
	Weapon.FireRate) -> muzzle vs the server's chest history + line of sight (Muzzle, Weapon.Muzzle;
	a blocked muzzle falls back to chest + aim * 1.2) -> ink via CharacterService:TryConsumeInk (NoInk)
	-> archetype behaviour (WeaponService/Archetypes/<ArchetypeId>) -> ShotFired to the other players
	(unreliable, relevance-filtered) -> ShotResolved.
	Spread seed: ShotMath.ShotSeed(id, Seq) when Seq == previous + 1 (what an honest client predicts);
	a skipped Seq gets a server-random seed, so choosing Seqs cannot pick favourable spread.
	Equip hooks: combatants get a loadout when registered (InventoryService:GetLoadout for players,
	ItemCatalog.DefaultLoadout for bots); InventoryService.LoadoutChanged and DataService.ProfileLoaded
	re-equip players outside matches (MatchPhases.IsInMatch). Also starts CharacterService/AimRelay.
	Chat 12 (additive): the behaviour `Validate` hook (after the equip + clock checks, before the
	controls/state/rate checks; its security category is reported at Medium) and the extra
	ServerContext fields (state, ink, paint, world casts, hostile targets, relayed aim, telegraph
	ShotFired) — TeamService joined the dependencies for the hostile-target query.
	Chat 24B (security, SECURITY.md §4; knobs in SecurityConfig.Validation.Weapons):
	  W2/W7/W8  every client time anchor is bounded by the MEASURED latency: the archetype sees (shots,
	            Begin/EndPrimary, dodges) max(ClientTime, arrival - (one-way ping + TimingSlack)), lag
	            compensation (projectile SpawnTime, victim ViewDelay, muzzle history) max(ClientTime,
	            arrival - min(one-way ping + RewindSlack, MaxLagCompensation)). One-way ping =
	            Player:GetNetworkPing() / 2 (SetLatencyOverride in specs); bots keep the server clock.
	  W3        the controls lock and CanFire run before the archetype Validate (a charged shot in flight
	            at a death is no longer reported as Weapon.Charge).
	  W5        a spacing violation stays Weapon.FireRate (Medium); an arrival-budget overflow (network
	            bunching) is Weapon.FireBurst (Low, Lag class), reject reason "FireBurst".
	  W1        besides the 8.32-stud chest distance, the origin may be no higher above the highest chest
	            the server saw in the (latency-bounded) window than a muzzle can be (MuzzleForward +
	            MuzzleUp, aiming straight up) plus MuzzleSlack and the vertical motion over MuzzleLead: no
	            periscope origins over cover; line of sight from the history chest nearest the origin.
	            (2026-10-12, live fix: shots) a player's origin farther than that from every history chest is also
	            judged against the newest chest carried along the server-observed velocity (the server's copy trails
	            the client: jump pads, falls, ping) for one-way ping + Validation.OriginLeadSlack s (at most
	            OriginLeadMax 0.35 s, OriginLeadMaxDistance 36 studs; no carry through a wall; bots none).
	  Context   CanFire(id), TimingAllowance(id) for the archetypes (charges do not build while the
	            combatant cannot fire).

	Wave H (Chat 32, Documentation/WAVE_H.md §4.4; rules in Shared/Weapons/Arsenal, WeaponSlots,
	Magazine — the client predicts with the same modules):
	  Slots     every combatant carries Primary / Secondary / Utility (item ids: WeaponConfig weapons, or
	            the Ink Grenade throwable). The runtime's Definition / Behaviour / ArchetypeState are the
	            ACTIVE slot's weapon (nil for a throwable: its throws go through BombService). Players get
	            their selected loadout (InventoryService:GetLoadout: Primary / Secondary / Utility / Special
	            / Skins, profile v4) on every spawn in "Loadout" modes and on LoadoutChanged outside matches;
	            bots and modes keep using Equip(legacy loadout) (Primary = its WeaponId). EquipSlots(id, slots).
	  Switch    RequestSwitchSlot { Seq, Slot, ClientTime } / SubmitSwitchSlot: stream "Switch"; alive;
	            the slot holds an item; the switch time (Framework.Slots.SwitchTime) starts at the
	            latency-bounded ClientTime; it cancels a reload; each slot keeps its own fire-rate state
	            (switching back never skips a bolt / pump). Rejects: BadSlot / EmptySlot (Weapon.Switch).
	  Magazine  a weapon with a Magazine fires rounds, not ink (the kid refill still pauses on a shot):
	            Switching (Weapon.Switch, Low), Reloading (Weapon.Reload, Low), NoAmmo (Weapon.Ammo, Low)
	            refuse a shot. The shot that empties a magazine starts an automatic reload
	            Magazine.AutoReloadDelay later when the tank holds a round's ink.
	  Reload    RequestReload { Seq, Slot, ClientTime } / SubmitReload: stream "Reload"; the ACTIVE slot
	            (NotActive / NoMagazine: Weapon.Reload); not switching or reloading; something missing;
	            one round's ink. It completes ReloadTime after its latency-bounded start (never before
	            the slot's last shot) and draws InkPerRound x the rounds it adds from the tank THEN
	            (partial when the tank ran low). A forged early ClientTime is moved up to the allowance.
	            (2026-10-11, user request) No idle top-up: a part-used magazine keeps its rounds, across switches
	            too (each slot keeps its own Ammo), until a RequestReload; WeaponController only asks for one by
	            itself for an EMPTY magazine (its AutoReload). Bots still reload below BotConfig TacticalReload.
	            (2026-10-12, user request: "if a user stops shooting the ink bar will automatically fill up") The
	            gun in hand fills back up once its player stops shooting it: Arsenal.TopUp, every Heartbeat in
	            stepReloads, adds a round every ReloadTime / Size seconds from Arsenal.TopUpDelay after its last
	            shot, paid InkPerRound from the tank without restarting the tank's refill delay (AddInk(-cost), not
	            TryConsumeInk); no reload state (no "RELOADING", nothing waits), a shot just stops it, and a gun
	            switched into hand keeps its rounds until it fires again. R and the empty-magazine reload are
	            unchanged.
	  Spawn     every (re)spawn refills the magazines and makes slot 1 active.
	  State     record attributes WeaponPrimary / WeaponSecondary / WeaponUtility, SkinPrimary / ...,
	            ActiveSlot, Ammo, MagSize (0 = no magazine), Reloading, ReloadEndsAt (server time);
	            WeaponId = the PRIMARY (the legacy "main weapon"), SubWeaponId = a throwable utility or "".
	  Semi-auto per-click enforcement lives in the Shooter behaviour (Archetypes/Shooter).

	Zoom (2026-10-07, Shared/Weapons/Zoom): RequestWeaponAction BeginZoom / EndZoom (any archetype; the weapon
	needs a WeaponConfig `Zoom` block, else "NoZoom") mark when the gun in hand was aimed down the sights; the
	start is latency-bounded like every timing anchor (a backdated BeginZoom gains at most the measured latency +
	TimingSlack of the accuracy ramp, like a backdated charge start). Every shot's
	ValidatedShot.Zoom is the ramp at its own ClientTime: the Shooter / Blaster behaviours shrink their cones with
	it. A slot switch, an equip, ResetCombatant and every (re)spawn drop the zoom. Bots never zoom.
	Additive API: :GetZoom(combatantId, time?): number (0..1).

	Gun inspect (2026-10-10, gun inspect; reference/gun_inspect, rules in WeaponService/InspectRules): the cosmetic
	inspect other players see. RequestWeaponAction BeginInspect for the gun in hand (after the Seq / equipped / clock
	checks) starts or restarts it when the combatant is alive and can fire, the controls are unlocked, the magazine
	is not reloading, the gun is not zoomed, and its latency-bounded start is InspectConfig.Server.MinSpacing (less
	TimingSlack) after the last accepted one; refusals report as "Weapon.Inspect" (Noise class). Accepted: the
	record attribute InspectEndsAt = arrival + InspectConfig.Duration (ServerTime; other clients play the motion
	from it). It is cleared (nil) by EndInspect (accepted for any gun and any clock: it may trail a switch), a fire
	request or a gun action (Begin/EndPrimary, Secondary, BeginZoom) for the gun in hand, a reload start, a slot
	switch or equip, ResetCombatant, every (re)spawn, and on the Heartbeat once it is over (expired, dead, cannot
	fire, controls locked). Bots never inspect. Specs only: :_StepInspects(time?).
	Admin powers (2026-10-14, admin dashboard; reference/admin_dashboard/PLAN.md §5.2 N1 / N2 / N11, D11 A), each a
	no-op without its AdminService.Powers flag:
	  InfInk    a magazine weapon's magazine in hand is filled before the arsenal check (a running reload of it ends)
	            and the round comes straight back after the shot: no reload starts (the tank: CharacterService).
	  FireRate  the spacing a shot owes (FireValidator.CheckRate / CommitShot) is / Powers.Scale(id, "FireRate"); a
	            lowered rate applies FIRE_RATE_EASE s late (shots already fired at the old cadence are not refused).
	  Explosive :AdminBlast(ownerId, centre, options?) = the Ink RPG's blast (WeaponConfig InkRPG.Blaster: ServerKit.Splash
	            lerp(90, 25, d / 10), feet + 2.8, line of sight; a burst splat r 11 below; the record attribute
	            AdminBlast = "seq|x|y|z" makes every client play the RPG's fireball). The archetypes' context.Projectiles
	            wraps ProjectileService: an Explosive owner's rounds blast where they land (a combatant or the world; once
	            per shot for pellets and globs) and a hitscan blasts at its hit point. Never for a Blaster (the RPG
	            already explodes). Server only.
	Quick Melee (2026-10-14, GameplayNew; reference/gameplay_new_live/melee/CHANGES.md): RequestMelee { Seq, ClientTime,
	Direction } (owner WeaponService; no result words, Damage/NoClientDamage) -> WeaponService/Melee: shape, combatant,
	clock (before the Seq), Seq stream "Melee", Shared/Weapons/MeleeMath.judge (MeleeConfig.Enabled, the controls lock,
	an alive kid able to fire, the 0.9 s cooldown) -> the record attribute MeleeAt (the latency-bounded start; other
	clients play the swing) and a strike WindUp (0.25 s) later on the Heartbeat: the shots' lag compensation (victims
	rewound by the view delay, the attacker's chest also carried along its velocity for the origin lead), hostile
	targets only (TeamService:CanDamage), a wall drops one; the nearest in the 2.6-stud, 60-degree cone (+ Server
	slack) takes 70 through context.ApplyDamage as SourceKind "Weapon", WeaponId "Melee", Tags { "Melee" }.
	Additive API: :SubmitMelee(combatantId, request), :GetMeleeStats(), :_StepMelee(time?) (specs).
	Rollback: MeleeConfig's attribute Enabled = false (every request refused "Disabled").
	Owner: Chat 07 (archetype behaviours: Chat 12; wave H slots / magazines: Chat 32).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig) -- (2026-10-10, gun inspect)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow) -- (2026-11-10, weapon inspect build)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local ArchetypeRegistry = require(ReplicatedStorage.Shared.Weapons.ArchetypeRegistry)
local Arsenal = require(ReplicatedStorage.Shared.Weapons.Arsenal)
local Magazine = require(ReplicatedStorage.Shared.Weapons.Magazine)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)
local WeaponTuning = require(ReplicatedStorage.Shared.Weapons.WeaponTuning) -- (2026-10-13) passive effects
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery)
local Zoom = require(ReplicatedStorage.Shared.Weapons.Zoom)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local CharacterService = require(script.Parent.CharacterService)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local ModeService = require(script.Parent.ModeService)
local PaintService = require(script.Parent.PaintService)
local ProjectileService = require(script.Parent.ProjectileService)
local SecurityService = require(script.Parent.SecurityService)
local TeamService = require(script.Parent.TeamService)
local AimRelay = require(script.Parent.CharacterService.AimRelay)
local FireValidator = require(script.FireValidator)
local InspectRules = require(script.InspectRules) -- (2026-10-10, gun inspect)
local ShotBatcher = require(script.ShotBatcher)
local WeaponTypes = require(script.WeaponTypes)
local ServerKit = require(script.Archetypes.Common.ServerKit) -- (2026-10-14, admin dashboard N2) AdminBlast
local Powers = require(script.Parent.AdminService.Powers) -- (2026-10-14, admin dashboard) pure: requires only Players
local MeleeConfig = require(ReplicatedStorage.Shared.Config.MeleeConfig) -- (2026-10-14, GameplayNew quick melee)
local Melee = require(script.Melee) -- (2026-10-14, GameplayNew quick melee) the swing's server rules

type CombatantId = Core.CombatantId
type Combatant = Core.Combatant
type Loadout = Combat.Loadout
type WeaponFireRequest = Combat.WeaponFireRequest
type WeaponActionRequest = Combat.WeaponActionRequest
type DodgeRollRequest = NetTypes.DodgeRollRequest
type SwitchSlotRequest = NetTypes.SwitchSlotRequest
type ReloadRequest = NetTypes.ReloadRequest
type Runtime = WeaponTypes.Runtime
type Behaviour = WeaponTypes.Behaviour
type SlotLoadout = WeaponSlots.SlotLoadout

-- A slot's fire-rate state while another slot is active (FireValidator.Entry fields).
type SavedRate = { LastShotTime: number?, Budget: number, BudgetTime: number? }

-- Runtime + validator bookkeeping per combatant.
type Record = {
	Runtime: Runtime,
	Entry: FireValidator.Entry,
	-- Wave H (Chat 32)
	Slots: SlotLoadout?,
	Arsenal: Arsenal.Arsenal?,
	Rates: { [number]: SavedRate },
	-- (2026-10-07) the latency-bounded ClientTime of the active weapon's BeginZoom (nil = not zoomed)
	ZoomSince: number?,
	-- (2026-10-10, gun inspect) the published InspectEndsAt (ServerTime; nil = no inspect) and the latency-bounded
	-- start of the last accepted BeginInspect (InspectRules spacing)
	InspectEndsAt: number?,
	InspectAt: number?,
	-- (2026-11-10, weapon inspect build) the playing inspect's length (the held gun's Showcase preset, or the Classic
	-- 3 s), where it stands while its player holds it still (seconds in; published as InspectHoldAt) and when that
	-- hold ends by itself (ServerTime)
	InspectLength: number?,
	InspectHoldAt: number?,
	InspectHoldUntil: number?,
	-- (2026-10-13, Weapons screen) the passives each slot plays with (WeaponTuning; published as Passives_<Slot>)
	Passives: { [string]: { string } }?,
	-- (2026-10-14, admin dashboard N11) the admin fire rate last seen (Until: when a lowered rate takes over)
	AdminFireRate: { Scale: number, Until: number? }?,
}

export type Stats = {
	Accepted: number,
	Rejected: { [string]: number },
	ShotFiredSent: number,
	-- Wave H (Chat 32)
	Switches: number,
	Reloads: number,
	AutoReloads: number,
	TopUpRounds: number, -- (2026-10-12) rounds added by Arsenal.TopUp
	ReloadsCompleted: number,
	SwitchRejected: { [string]: number },
	ReloadRejected: { [string]: number },
}

-- Wave H (Chat 32): a combatant's slots, ammo and reload as the server sees them (specs, tools, bots).
export type ArsenalInfo = {
	Slots: SlotLoadout,
	ActiveSlot: number,
	Ammo: { number },
	MagSize: { number },
	Reloading: boolean,
	ReloadEndsAt: number?,
	ReadyAt: number,
}

local FRAMEWORK = WeaponData.Framework
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local VALIDATION = ValidationConfig.Weapon
local ATTRIBUTES = Keys.CombatantAttributes
local MAX_MUZZLE_DISTANCE = ValidationConfig.Network.MaxMuzzleOffset + VALIDATION.MuzzleSlack
local SEED_LIMIT = 2147483646
local WEAPON_SECURITY = SecurityConfig.Validation.Weapons
-- W1: how far above the chest a muzzle can be (aiming straight up).
local MUZZLE_RISE = FRAMEWORK.MuzzleForward + math.max(FRAMEWORK.MuzzleUp, 0)
-- Wave H: the slack on switch / reload / fire times (client and server round their clocks differently).
local TIMING_SLACK = FRAMEWORK.Magazine.TimingSlack

local MESSAGE_FIRE = "RequestWeaponFire"
local MESSAGE_ACTION = "RequestWeaponAction"
local MESSAGE_DODGE = "RequestDodgeRoll"
local MESSAGE_SWITCH = "RequestSwitchSlot"
local MESSAGE_RELOAD = "RequestReload"
local MESSAGE_MELEE = "RequestMelee" -- (2026-10-14, GameplayNew quick melee)
local STREAM_SWITCH: FireValidator.Stream = "Switch"
local STREAM_RELOAD: FireValidator.Stream = "Reload"

local log = Log.new("WeaponService")

-- Wire shapes (game-state checks happen in the pipeline).
local validateFire = Schema.table({
	Seq = Schema.number({ min = 1, integer = true }),
	WeaponId = Schema.string({ maxLength = 32 }),
	Origin = Schema.vector3(),
	Direction = Schema.unitVector(),
	ClientTime = Schema.number({ min = 0 }),
	Charge = Schema.optional(Schema.number({ min = 0, max = 1 })),
	Variant = Schema.optional(Schema.string({ maxLength = 24 })),
})
local validateAction = Schema.table({
	Seq = Schema.number({ min = 1, integer = true }),
	WeaponId = Schema.string({ maxLength = 32 }),
	-- (2026-10-10, gun inspect) BeginInspect / EndInspect; (2026-11-10, weapon inspect build) HoldInspect / ResumeInspect
	Action = Schema.string({
		oneOf = {
			"BeginPrimary",
			"EndPrimary",
			"Secondary",
			"BeginZoom",
			"EndZoom",
			"BeginInspect",
			"EndInspect",
			"HoldInspect",
			"ResumeInspect",
		},
	}),
	ClientTime = Schema.number({ min = 0 }),
})
local validateDodge = Schema.table({
	Seq = Schema.number({ min = 1, integer = true }),
	Direction = Schema.vector3({ maxMagnitude = 10 }),
	ClientTime = Schema.number({ min = 0 }),
})
-- Wave H: the contract validators (Shared/Networking/RequestSchemas).
local validateSwitch = RequestSchemas.Validators.RequestSwitchSlot
local validateReload = RequestSchemas.Validators.RequestReload
-- (2026-10-14, GameplayNew quick melee) RequestMelee: a swing starts (WeaponService/Melee checks the rest)
local validateMelee = Schema.table({
	Seq = Schema.number({ min = 1, integer = true }),
	ClientTime = Schema.number({ min = 0 }),
	Direction = Schema.unitVector(),
})

local WeaponService = {
	Name = "WeaponService",
	Dependencies = {
		"CharacterService",
		"ProjectileService",
		"PaintService",
		"DamageService",
		"InventoryService",
		"SecurityService",
		"DataService",
		"TeamService", -- Chat 12: hostile targets for splash / roll / area damage
		"ModeService", -- Chat 32: the running mode's WeaponRules decide whether a spawn applies the saved loadout
	},

	ShotResolved = Signal.new() :: Signal.Signal<CombatantId, WeaponFireRequest>,
	ShotRejected = Signal.new() :: Signal.Signal<CombatantId, string>,
	-- (2026-11-07, FFA spawn protection) an accepted quick-melee swing (RespawnService/AttackBreak ends SpawnProtected)
	MeleeSwung = Signal.new() :: Signal.Signal<CombatantId>,
	-- Wave H (Chat 32): a combatant's active slot / magazine / reload changed (also on equip and spawn).
	ArsenalChanged = Signal.new() :: Signal.Signal<CombatantId>,
}

local maid = Maid.new()
local records: { [CombatantId]: Record } = {}
local behaviours: { [string]: Behaviour } = {}
local missingBehaviours: { [string]: boolean } = {}
local serverRandom = Random.new()
local relay: AimRelay.Relay? = nil

local function freshStats(): Stats
	return {
		Accepted = 0,
		Rejected = {},
		ShotFiredSent = 0,
		Switches = 0,
		Reloads = 0,
		AutoReloads = 0,
		TopUpRounds = 0,
		ReloadsCompleted = 0,
		SwitchRejected = {},
		ReloadRejected = {},
	}
end
local stats: Stats = freshStats()

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- Chat 25: shots reach clients as batched ShotsFired buffers (ShotBatcher / Shared/Weapons/ShotCodec).
local shotBatcher = ShotBatcher.new()

local function sendShotFired(shooter: Combatant, payload: NetTypes.ShotFired)
	local origin = payload.Origin
	local recipients: { Player } = {}
	for _, player in Players:GetPlayers() do
		if player ~= shooter.Player then
			local character = player.Character
			local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
			if root == nil or not root:IsA("BasePart") or (root.Position - origin).Magnitude <= FRAMEWORK.RemoteShotMaxDistance then
				table.insert(recipients, player)
			end
		end
	end
	if #recipients > 0 then
		stats.ShotFiredSent += 1
		shotBatcher:Queue(recipients, payload)
	end
end

-- Chat 12: world casts for behaviours (the shot rules; characters excluded, refreshed every second).
local worldQuery: WorldQuery.Query? = nil
local worldQueryAge = 0

local function getWorldQuery(): WorldQuery.Query
	local current = worldQuery
	if current == nil then
		local created = WorldQuery.new()
		worldQuery = created
		worldQueryAge = 0
		return created
	end
	return current
end

-- Chat 12: hostile, alive hurtboxes near `center` as the hit history saw them at `time`.
local function getTargets(ownerId: CombatantId, center: Vector3, reach: number, time: number): { WeaponTypes.Target }
	local targets: { WeaponTypes.Target } = {}
	for _, combatant in CharacterService:GetCombatants() do
		local id = combatant.Id
		if id ~= ownerId then
			local sample = ProjectileService:GetHistorySample(id, time)
			if
				sample ~= nil
				and sample.Alive
				and math.abs(sample.Feet.X - center.X) <= reach
				and math.abs(sample.Feet.Z - center.Z) <= reach
			then
				local ok, hostile = pcall(TeamService.CanDamage, TeamService, ownerId, id)
				if ok and hostile == true then
					table.insert(targets, { CombatantId = id, Feet = sample.Feet, Height = sample.Height })
				end
			end
		end
	end
	return targets
end

------------------------------------------------------------------------------------------------
-- Chat 24B (security): client time anchors bounded by the measured latency (W2 / W7 / W8)
------------------------------------------------------------------------------------------------

local latencyOverride: ((player: Player) -> number?)? = nil -- specs: the simulated round trip

-- A player's one-way latency in seconds: Player:GetNetworkPing() (a round trip) / 2, never a claim.
local function oneWayLatency(player: Player): number
	local override = latencyOverride
	local ok, rtt = pcall(function(): any
		if override ~= nil then
			return override(player)
		end
		return (player :: any):GetNetworkPing()
	end)
	if ok and type(rtt) == "number" and rtt == rtt and rtt >= 0 and rtt < math.huge then
		return rtt / 2
	end
	return 0
end

-- Seconds a player's timing anchor (shot, charge start, roller press, dodge) may predate its arrival.
local function timingAllowance(player: Player): number
	return FireValidator.Allowance(oneWayLatency(player), WEAPON_SECURITY.TimingSlack, NetworkConfig.MaxClientTimeSkew)
end

-- Seconds a player's shot may be lag-compensated (projectile catch-up, victim rewind, muzzle history).
local function rewindAllowance(player: Player): number
	return FireValidator.Allowance(oneWayLatency(player), WEAPON_SECURITY.RewindSlack, NetworkConfig.MaxLagCompensation)
end

-- (2026-10-12, live fix: shots) Seconds the shooter's newest server position is carried forward along its observed
-- velocity when its origin is checked (the replicated position trails the client's); bots have none.
local function originLead(player: Player?): number
	if player == nil then
		return 0
	end
	return FireValidator.Allowance(oneWayLatency(player), VALIDATION.OriginLeadSlack, VALIDATION.OriginLeadMax)
end

-- `request` with its ClientTime bounded by the timing allowance (a copy only when it moves). Bots keep
-- theirs (server clock).
local function anchored<T>(player: Player?, request: T, time: number): T
	if player == nil then
		return request
	end
	local clientTime = (request :: any).ClientTime
	local bounded = FireValidator.Anchor(clientTime, time, timingAllowance(player))
	if bounded == clientTime then
		return request
	end
	local copy = table.clone(request :: any)
	copy.ClientTime = bounded
	return copy :: any
end

local function controlsLockedNow(): boolean
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	return MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil)
end

local context: WeaponTypes.ServerContext = {
	Now = now,
	Projectiles = ProjectileService,
	ApplyDamage = function(request: Combat.DamageRequest): Combat.DamageResult?
		return ProjectileService:ApplyDamage(request)
	end,
	GetPosition = function(combatantId: CombatantId): Vector3?
		return CharacterService:GetPosition(combatantId)
	end,
	GetRootPart = function(combatantId: CombatantId): BasePart?
		return CharacterService:GetRootPart(combatantId)
	end,
	GetState = function(combatantId: CombatantId): number
		return CharacterService:GetState(combatantId)
	end,
	SetState = function(combatantId: CombatantId, state: number, reason: string): boolean
		return CharacterService:SetState(combatantId, state, reason)
	end,
	GetPaintOwnerId = function(combatantId: CombatantId): number
		local combatant = CharacterService:GetCombatant(combatantId)
		return if combatant ~= nil then combatant.PaintOwnerId else 0
	end,
	GetInk = function(combatantId: CombatantId): number
		return CharacterService:GetInk(combatantId)
	end,
	ConsumeInk = function(combatantId: CombatantId, amount: number): boolean
		return CharacterService:TryConsumeInk(combatantId, amount)
	end,
	Paint = function(source, splat): number
		local ok, result = pcall(PaintService.Paint, PaintService, source, splat)
		if not ok then
			log:Error("PaintService:Paint failed for combatant %s: %s", tostring(source.CombatantId), tostring(result))
			return 0
		end
		return (result :: any).CellsClaimed or 0
	end,
	Cast = function(origin: Vector3, displacement: Vector3): WorldQuery.Hit?
		return getWorldQuery():Cast(origin, displacement)
	end,
	IsLineBlocked = function(from: Vector3, to: Vector3): boolean
		return ProjectileService:IsLineBlocked(from, to)
	end,
	GetTargets = getTargets,
	GetAim = function(combatantId: CombatantId): (number?, number?)
		local current = relay
		if current == nil then
			return nil, nil
		end
		return current:GetAim(combatantId)
	end,
	SendTelegraph = function(combatantId: CombatantId, payload: NetTypes.ShotFired)
		local shooter = CharacterService:GetCombatant(combatantId)
		if shooter ~= nil then
			sendShotFired(shooter, payload)
		end
	end,
	-- Chat 24B (W7): may the combatant fire right now (a CanFire state, controls unlocked), and how far
	-- its timing anchors may predate their arrival (0 for bots).
	CanFire = function(combatantId: CombatantId): boolean
		return CharacterState.GetInfo(CharacterService:GetState(combatantId)).CanFire and not controlsLockedNow()
	end,
	TimingAllowance = function(combatantId: CombatantId): number
		local combatant = CharacterService:GetCombatant(combatantId)
		local player = if combatant ~= nil then combatant.Player else nil
		return if player ~= nil then timingAllowance(player) else 0
	end,
}

------------------------------------------------------------------------------------------------
-- (2026-10-14, admin dashboard N2 / D11 A) The Explosive power: the Ink RPG's blast where a shot lands
------------------------------------------------------------------------------------------------

local ADMIN_BLAST = (function(): { [string]: any }
	local rpg: any = WeaponData.Get("InkRPG")
	local block: any = if rpg ~= nil then rpg.Blaster else nil
	local function pick(name: string, fallback: number): number
		local value = if type(block) == "table" then block[name] else nil
		return if type(value) == "number" then value else fallback
	end
	return table.freeze({
		SplashRadius = pick("SplashRadius", 10),
		SplashDamageNear = pick("SplashDamageNear", 90),
		SplashDamageFar = pick("SplashDamageFar", 25),
		SplashCentreOffset = pick("SplashCentreOffset", 2.8),
		BurstPaintRadius = pick("BurstPaintRadius", 11),
		BurstPaintProbe = pick("BurstPaintProbe", 16),
		BurstPaintLift = pick("BurstPaintLift", 0.8),
		BurstLosLift = pick("BurstLosLift", 0.5),
		Attribute = "AdminBlast", -- combatant record: "seq|x|y|z" (WeaponController plays the RPG's fireball there)
		Tags = table.freeze({ "Splash" }),
		Dedupe = 1, -- s: the rounds of one shot (pellets, slosh globs) landing within this blast once
	})
end)()
local adminBlasts = { Seq = 0, Shots = {} :: { [string]: number }, Size = 0 }

-- One blast per shot: the first of its rounds to land claims it, the others of that shot are skipped.
local function claimBlast(key: string, time: number): boolean
	local shots = adminBlasts.Shots
	local last = shots[key]
	if last ~= nil and time - last < ADMIN_BLAST.Dedupe then
		return false
	end
	if last == nil then
		adminBlasts.Size += 1
		if adminBlasts.Size > 128 then
			for other, at in shots do
				if time - at >= ADMIN_BLAST.Dedupe then
					shots[other] = nil
					adminBlasts.Size -= 1
				end
			end
		end
	end
	shots[key] = time
	return true
end

--[[
	The Explosive power's blast at `centre`, credited to `ownerId`: the Ink RPG's numbers (WeaponConfig InkRPG.Blaster):
	splash damage lerp(90, 25, d / 10) to hostile living victims whose feet + 2.8 lie within 10 studs with a clear line
	(ServerKit.Splash: SourceKind "Weapon", tag "Splash", through ProjectileService:ApplyDamage, so friendly fire,
	protection and One Shot all apply), a burst splat r 11 on the ground found within 16 studs below it
	(ServerKit.PaintBelow, like the RPG's), and the RPG's fireball on every client (the owner's record attribute
	AdminBlast). Server only: no remote reaches it. options: WeaponId (the kill feed's weapon; default "InkRPG"), Time
	(the victims' rewind time; default now), LosFrom (line of sight origin; default centre).
	Returns victimId -> damage requested ({} for an unknown owner).
]]
function WeaponService:AdminBlast(
	ownerId: CombatantId,
	centre: Vector3,
	options: { WeaponId: string?, Time: number?, LosFrom: Vector3? }?
): { [number]: number }
	if type(ownerId) ~= "number" then
		error("WeaponService:AdminBlast: ownerId must be a CombatantId", 2)
	end
	if typeof(centre) ~= "Vector3" or centre ~= centre or centre.Magnitude == math.huge then
		error("WeaponService:AdminBlast: centre must be a finite Vector3", 2)
	end
	local combatant = CharacterService:GetCombatant(ownerId)
	if combatant == nil then
		return {}
	end
	local opts = options or {}
	local paintOwner = combatant.PaintOwnerId
	if type(paintOwner) == "number" and paintOwner > 0 then
		ServerKit.PaintBelow(
			context,
			{ OwnerId = paintOwner, CombatantId = ownerId, Kind = "Weapon" },
			centre + Vector3.yAxis * ADMIN_BLAST.BurstPaintLift,
			ADMIN_BLAST.BurstPaintRadius,
			ADMIN_BLAST.BurstPaintProbe + ADMIN_BLAST.BurstPaintLift
		)
	end
	local applied = ServerKit.Splash(context, {
		OwnerId = ownerId,
		WeaponId = opts.WeaponId or "InkRPG",
		Center = centre,
		Radius = ADMIN_BLAST.SplashRadius,
		Near = ADMIN_BLAST.SplashDamageNear,
		Far = ADMIN_BLAST.SplashDamageFar,
		CentreOffset = ADMIN_BLAST.SplashCentreOffset,
		Time = opts.Time or now(),
		LosFrom = opts.LosFrom or centre,
		Tags = ADMIN_BLAST.Tags,
	})
	local record = combatant.Record
	if record ~= nil then
		adminBlasts.Seq += 1
		record:SetAttribute(ADMIN_BLAST.Attribute, string.format("%d|%.2f|%.2f|%.2f", adminBlasts.Seq, centre.X, centre.Y, centre.Z))
	end
	return applied
end

local function safeBlast(ownerId: CombatantId, centre: Vector3, options: { [string]: any })
	local ok, problem = pcall(WeaponService.AdminBlast, WeaponService, ownerId, centre, options :: any)
	if not ok then
		log:Error("AdminBlast failed for combatant %s: %s", tostring(ownerId), tostring(problem))
	end
end

-- A round of an Explosive owner (not a Blaster's: those explode already) blasts where it lands, once per shot.
local function explosiveRound(spec: any): any
	local ownerId = if type(spec) == "table" then spec.OwnerId else nil
	if type(ownerId) ~= "number" or not Powers.Has(ownerId, "Explosive") then
		return spec
	end
	local definition: any = WeaponData.Get(spec.WeaponId)
	if definition ~= nil and definition.Blaster ~= nil then
		return spec
	end
	local key = string.format("%d:%s:%s", ownerId, tostring(spec.Seed), tostring(spec.WeaponId))
	local function blast(projectile: any, centre: Vector3, losFrom: Vector3)
		if not claimBlast(key, now()) then
			return
		end
		local sim = if type(projectile) == "table" then projectile.Sim else nil
		local time = if type(sim) == "table" and type(sim.SimTime) == "number" then sim.SimTime - (sim.ViewDelay or 0) else now()
		safeBlast(ownerId, centre, { WeaponId = spec.WeaponId, Time = time, LosFrom = losFrom })
	end
	local wrapped = table.clone(spec)
	local onCombatant = spec.OnHitCombatant
	local onWorld = spec.OnHitWorld
	wrapped.OnHitCombatant = function(projectile: any, victimId: number, position: Vector3): boolean?
		local keep = if onCombatant ~= nil then onCombatant(projectile, victimId, position) else nil
		if keep ~= true then
			blast(projectile, position, position)
		end
		return keep
	end
	wrapped.OnHitWorld = function(projectile: any, impact: any): boolean?
		local keep = if onWorld ~= nil then onWorld(projectile, impact) else nil
		if keep ~= true then
			blast(projectile, impact.Position, impact.Position + impact.Normal * ADMIN_BLAST.BurstLosLift)
		end
		return keep
	end
	return wrapped
end

-- The archetypes' projectiles: ProjectileService, with an Explosive owner's rounds and hitscans blasting where they land.
context.Projectiles = setmetatable({
	Spawn = function(_self: any, spec: any): number
		return ProjectileService:Spawn(explosiveRound(spec))
	end,
	Hitscan = function(_self: any, ownerId: CombatantId, origin: Vector3, direction: Vector3, maxDistance: number, radius: number, viewDelay: number?): any
		local hit = ProjectileService:Hitscan(ownerId, origin, direction, maxDistance, radius, viewDelay)
		if hit ~= nil and type(ownerId) == "number" and Powers.Has(ownerId, "Explosive") then
			local record = records[ownerId]
			local definition: any = if record ~= nil then record.Runtime.Definition else nil
			if definition == nil or definition.Blaster == nil then
				local normal = hit.Normal
				safeBlast(ownerId, hit.Position, {
					WeaponId = if definition ~= nil then definition.Id else nil,
					Time = now() - math.clamp(viewDelay or 0, 0, NetworkConfig.MaxLagCompensation),
					LosFrom = if normal ~= nil then hit.Position + normal * ADMIN_BLAST.BurstLosLift else hit.Position,
				})
			end
		end
		return hit
	end,
}, { __index = ProjectileService }) :: any

------------------------------------------------------------------------------------------------
-- Archetype behaviours
------------------------------------------------------------------------------------------------

local function getBehaviour(archetype: string): Behaviour?
	local cached = behaviours[archetype]
	if cached ~= nil or missingBehaviours[archetype] then
		return cached
	end
	local folder = script:FindFirstChild("Archetypes")
	local module = if folder ~= nil then folder:FindFirstChild(archetype) else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" and type((result :: any).Resolve) == "function" then
			behaviours[archetype] = result :: any
			return result :: any
		end
		log:Error("archetype behaviour %s failed to load: %s", archetype, tostring(result))
	end
	missingBehaviours[archetype] = true
	return nil
end

-- A weapon is usable when both its server behaviour and its client archetype module exist.
local function isImplemented(weaponId: string): boolean
	local definition = WeaponData.Get(weaponId)
	return definition ~= nil
		and getBehaviour(definition.Archetype) ~= nil
		and ArchetypeRegistry.Exists(definition.Archetype) -- (audit 2026-11-13, round 4: shared#23) the module is there; the server never requires it
end

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function playerOf(combatantId: CombatantId): Player?
	local combatant = CharacterService:GetCombatant(combatantId)
	return if combatant ~= nil then combatant.Player else nil
end

local function report(player: Player?, category: string, severity: "Info" | "Low" | "Medium" | "High", detail: string)
	if player ~= nil then
		SecurityService:ReportViolation(player, category, severity, detail)
	else
		log:Debug("bot request rejected (%s): %s", category, detail)
	end
end

local function reject(combatantId: CombatantId, reason: string): (boolean, string?)
	stats.Rejected[reason] = (stats.Rejected[reason] or 0) + 1
	WeaponService.ShotRejected:Fire(combatantId, reason)
	return false, reason
end

local function matchPhase(): string?
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	return if type(phase) == "string" then phase else nil
end

local function recordFor(combatantId: CombatantId): Record?
	return records[combatantId]
end

local function ensureRecord(combatantId: CombatantId): Record
	local record = records[combatantId]
	if record == nil then
		record = {
			Runtime = {
				CombatantId = combatantId,
				Loadout = nil,
				Definition = nil,
				Behaviour = nil,
				ArchetypeState = {},
			},
			Entry = FireValidator.newEntry(),
			Slots = nil,
			Arsenal = nil,
			Rates = {},
			ZoomSince = nil,
			InspectEndsAt = nil, -- (2026-10-10, gun inspect)
			InspectAt = nil,
			InspectLength = nil, -- (2026-11-10, weapon inspect build)
			InspectHoldAt = nil,
			InspectHoldUntil = nil,
		}
		records[combatantId] = record
	end
	return record
end

local function copyLoadout(loadout: Loadout): Loadout
	return { WeaponId = loadout.WeaponId, SubWeaponId = loadout.SubWeaponId, SpecialId = loadout.SpecialId }
end

local function copySlots(slots: SlotLoadout): SlotLoadout
	return {
		Primary = slots.Primary,
		Secondary = slots.Secondary,
		Utility = slots.Utility,
		Special = slots.Special,
		Skins = if slots.Skins ~= nil then table.clone(slots.Skins) else nil,
	}
end

local function defaultLoadout(): Loadout
	return copyLoadout(ItemCatalog.DefaultLoadout :: any)
end

-- The weapon's catalog kit fills empty sub/special slots (MatchService may pass "").
local function kitFor(weaponId: string): (string?, string?)
	local item = (ItemCatalog.Items :: any)[weaponId]
	if type(item) ~= "table" then
		return nil, nil
	end
	return item.DefaultSubWeaponId, item.DefaultSpecialId
end

--[[
	(Chat 26, QA-05) Only the runtime that started a dodge roll ends its server-owned DodgeRoll state
	(Dualies' Step, at the roll's clear time). Whoever replaces or resets that runtime state mid-roll
	(Equip: Gun Game step-ups, loadout changes; ResetCombatant: specials, Duels rounds, match start)
	ends the roll here as the runtime would have; before, the character stayed in DodgeRoll, refusing
	every shot and locomotion request, until it died.
]]
local function endOrphanedRoll(combatantId: CombatantId)
	if CharacterService:GetState(combatantId) == CharacterState.Id.DodgeRoll then
		CharacterService:SetState(combatantId, CharacterState.Id.KidGround, "DodgeRollEnd")
	end
end

------------------------------------------------------------------------------------------------
-- Wave H (Chat 32): slots, magazines and their replicated state
------------------------------------------------------------------------------------------------

local function setAttribute(folder: Instance, name: string, value: any)
	if folder:GetAttribute(name) ~= value then
		folder:SetAttribute(name, value)
	end
end

-- ActiveSlot / Ammo / MagSize / Reloading / ReloadEndsAt of the active slot.
local function publishArsenal(combatantId: CombatantId, record: Record)
	local arsenal = record.Arsenal
	local combatant = CharacterService:GetCombatant(combatantId)
	if arsenal == nil or combatant == nil then
		return
	end
	local folder = combatant.Record
	local reload = arsenal.Reload
	setAttribute(folder, ATTRIBUTES.ActiveSlot, arsenal.Active)
	setAttribute(folder, ATTRIBUTES.Ammo, Arsenal.GetAmmo(arsenal))
	setAttribute(folder, ATTRIBUTES.MagSize, Arsenal.GetMagSize(arsenal))
	setAttribute(folder, ATTRIBUTES.Reloading, reload ~= nil)
	setAttribute(folder, ATTRIBUTES.ReloadEndsAt, if reload ~= nil then reload.End else nil)
	WeaponService.ArsenalChanged:Fire(combatantId)
end

-- (2026-10-10, gun inspect) The record attribute InspectEndsAt (ServerTime) other clients play the inspect from.
-- (2026-11-10, weapon inspect build) and InspectHoldAt (seconds in) while its player holds it still. InspectEndsAt is
-- written first: a client that reads one change before the other still sees a sensible inspect (a hold only sets
-- InspectHoldAt; letting go moves InspectEndsAt, then clears InspectHoldAt).
local function publishInspect(combatantId: CombatantId, record: Record)
	local combatant = CharacterService:GetCombatant(combatantId)
	if combatant ~= nil then
		setAttribute(combatant.Record, ATTRIBUTES.InspectEndsAt, record.InspectEndsAt)
		setAttribute(combatant.Record, ATTRIBUTES.InspectHoldAt, record.InspectHoldAt)
	end
end

-- (2026-10-10, gun inspect) Ends the combatant's inspect (the gun was used, or it can no longer fire); nothing to
-- do without one.
local function endInspect(combatantId: CombatantId, record: Record)
	if record.InspectEndsAt ~= nil then
		record.InspectEndsAt = nil
		record.InspectHoldAt = nil -- (2026-11-10, weapon inspect build)
		record.InspectHoldUntil = nil
		publishInspect(combatantId, record)
	end
end

-- (2026-11-10, weapon inspect build) A held inspect runs again from where it stood: it ends what was left later.
local function resumeInspect(combatantId: CombatantId, record: Record, time: number)
	local holdAt, length = record.InspectHoldAt, record.InspectLength
	if holdAt == nil or length == nil or record.InspectEndsAt == nil then
		return
	end
	record.InspectEndsAt = InspectRules.ResumeEndsAt(holdAt, time, length)
	record.InspectHoldAt = nil
	record.InspectHoldUntil = nil
	publishInspect(combatantId, record)
end

--[[
	(2026-11-10, weapon inspect build; reference/weapon_inspect/PLAN.md §6) HoldInspect: the player holds the Showcase
	inspect still. The published inspect stands where it is (InspectHoldAt, seconds in) for at most
	InspectConfig.Showcase.Hold.Max (stepInspects lets it run again by itself); ResumeInspect lets it run again.
	Cosmetic, like EndInspect: without a playing inspect, with one already held, or in the Classic style nothing
	changes, and the request is still accepted (it may trail the inspect's end).
]]
local function holdInspect(combatantId: CombatantId, record: Record, hold: boolean, time: number): (boolean, string?)
	local endsAt, length = record.InspectEndsAt, record.InspectLength
	if endsAt == nil or length == nil then
		return true, nil
	end
	if not hold then
		resumeInspect(combatantId, record, time)
	elseif record.InspectHoldAt == nil and InspectShow.style() == "Showcase" then
		local at = InspectRules.HoldAt(endsAt, time, length)
		if at ~= nil then
			record.InspectHoldAt = at
			record.InspectHoldUntil = time + InspectConfig.Showcase.Hold.Max
			publishInspect(combatantId, record)
		end
	end
	return true, nil
end

-- (2026-10-10, gun inspect) What InspectRules needs to know about the combatant now.
local function inspectFacts(combatantId: CombatantId, record: Record): InspectRules.Facts
	local state = CharacterService:GetState(combatantId)
	local info = if CharacterState.IsValidId(state) then CharacterState.GetInfo(state) else nil
	local arsenal = record.Arsenal
	return {
		ControlsLocked = controlsLockedNow(),
		Alive = info ~= nil and info.Alive,
		CanFire = info ~= nil and info.CanFire and CharacterService:GetRootPart(combatantId) ~= nil,
		Reloading = arsenal ~= nil and arsenal.Reload ~= nil,
		Zoomed = record.ZoomSince ~= nil,
		LastStart = record.InspectAt,
	}
end

-- The slot item and skin attributes plus the legacy WeaponId / SubWeaponId / SpecialId.
local function publishSlots(combatant: Combatant, record: Record)
	local slots = record.Slots
	local loadout = record.Runtime.Loadout
	if slots == nil or loadout == nil then
		return
	end
	local folder = combatant.Record
	local passives = record.Passives or {}
	for _, name in WeaponSlots.Names do
		setAttribute(folder, WeaponSlots.WeaponAttribute(name), (slots :: any)[name])
		setAttribute(folder, WeaponSlots.SkinAttribute(name), WeaponSlots.SkinOf(slots, name))
		setAttribute(folder, WeaponTuning.Attribute(name), WeaponTuning.encode(passives[name])) -- (2026-10-13)
	end
	setAttribute(folder, ATTRIBUTES.WeaponId, loadout.WeaponId)
	setAttribute(folder, ATTRIBUTES.SubWeaponId, loadout.SubWeaponId)
	setAttribute(folder, ATTRIBUTES.SpecialId, loadout.SpecialId)
end

-- Makes slot `index` the runtime's weapon (a throwable slot leaves no weapon: throws are BombService's).
local function activate(record: Record, index: number)
	local runtime = record.Runtime
	local arsenal = record.Arsenal
	local slot = if arsenal ~= nil then Arsenal.GetSlot(arsenal, index) else nil
	-- (2026-10-13) with the slot's passives applied (WeaponTuning; the plain definition without any)
	local definition = if slot ~= nil and slot.Kind == "Weapon"
		then (if #slot.Passives > 0 then WeaponTuning.resolve(slot.ItemId, slot.Passives) else WeaponData.Get(slot.ItemId))
		else nil
	local behaviour = if definition ~= nil then getBehaviour(definition.Archetype) else nil
	runtime.Definition = if behaviour ~= nil then definition else nil
	runtime.Behaviour = behaviour
	runtime.ArchetypeState = if behaviour ~= nil and definition ~= nil then behaviour.NewState(definition) else {}
	-- (audit 2026-11-13, Lows: server_match#42) an archetype that acts outside fire requests (the Roller's rolling,
	-- which Arsenal.CheckFire never sees) declares SlotReadyAt: it gets when the slot in hand may act (its Arsenal
	-- ReadyAt, a switch's end) and waits for it, as the client's weapon does
	if arsenal ~= nil and runtime.ArchetypeState.SlotReadyAt ~= nil then
		runtime.ArchetypeState.SlotReadyAt = arsenal.ReadyAt
	end
	record.ZoomSince = nil -- (2026-10-07) the zoom belongs to the gun in hand
	endInspect(runtime.CombatantId, record) -- (2026-10-10, gun inspect) so does the inspect
end

-- Moves the validator's rate state into the leaving slot and out of the arriving one.
local function swapRates(record: Record, from: number, to: number)
	local entry = record.Entry
	record.Rates[from] = { LastShotTime = entry.LastShotTime, Budget = entry.Budget, BudgetTime = entry.BudgetTime }
	local saved = record.Rates[to]
	record.Rates[to] = nil
	entry.LastShotTime = if saved ~= nil then saved.LastShotTime else nil
	entry.Budget = if saved ~= nil then saved.Budget else 0
	entry.BudgetTime = if saved ~= nil then saved.BudgetTime else nil
end

--[[
	(2026-10-13, Weapons screen) The passives each slot plays with: a player's equipped passives for the item in that
	slot (profile v9 Passives) that the item's kills (WeaponKills) still unlock. Bots and players without a loaded
	profile get none, and so does everyone while WeaponTuning is off.
]]
local function passivesFor(combatantId: CombatantId, slots: SlotLoadout): { [string]: { string } }
	local result: { [string]: { string } } = {}
	local combatant = CharacterService:GetCombatant(combatantId)
	local player = if combatant ~= nil then combatant.Player else nil
	if player == nil or not WeaponTuning.Enabled() then
		return result
	end
	local ok, profile = pcall(DataService.GetProfileData, DataService, player)
	if not ok or type(profile) ~= "table" then
		return result
	end
	for _, name in WeaponSlots.Names do
		local ids = WeaponTuning.unlocked((profile :: any).Passives, (profile :: any).WeaponKills, (slots :: any)[name])
		if #ids > 0 then
			result[name] = ids
		end
	end
	return result
end

--[[
	Equips `requested` slots (sanitized: unknown items and unimplemented weapons fall back to that slot's
	default). The primary must be an implemented weapon. A fresh arsenal: full magazines, slot 1 active.
]]
local function equipSlots(combatantId: CombatantId, requested: SlotLoadout): boolean
	local combatant = CharacterService:GetCombatant(combatantId)
	if combatant == nil then
		return false
	end
	local slots = WeaponSlots.Sanitize(requested)
	local defaults = WeaponSlots.Defaults()
	for _, name in WeaponSlots.Names do
		local item = (slots :: any)[name]
		if WeaponSlots.KindOf(item) == "Weapon" and not isImplemented(item) then
			if name == "Primary" then
				log:Warn("Equip: weapon %s has no archetype implementation yet", tostring(item))
				return false
			end
			(slots :: any)[name] = (defaults :: any)[name]
		end
	end
	local primary = WeaponData.Get(slots.Primary)
	if primary == nil then
		return false
	end
	local record = ensureRecord(combatantId)
	local runtime = record.Runtime
	endOrphanedRoll(combatantId)
	-- (Chat 26, QA-04) a new weapon fires at once: the previous weapon's shots never throttle it; a slot
	-- that keeps its item keeps its cadence (re-equipping the same weapon is not a free shot). Slot 1
	-- becomes active: its kept rate goes live.
	local entry = record.Entry
	local previous = record.Arsenal
	local previousSlots = record.Slots
	local kept: { [number]: SavedRate } = {}
	if previous ~= nil and previousSlots ~= nil then
		record.Rates[previous.Active] = { LastShotTime = entry.LastShotTime, Budget = entry.Budget, BudgetTime = entry.BudgetTime }
		for index, saved in record.Rates do
			local name = WeaponSlots.NameOf(index)
			if name ~= nil and (previousSlots :: any)[name] == (slots :: any)[name] then
				kept[index] = saved
			end
		end
	end
	local live = kept[1]
	kept[1] = nil
	if live ~= nil then
		entry.LastShotTime = live.LastShotTime
		entry.Budget = live.Budget
		entry.BudgetTime = live.BudgetTime
	else
		FireValidator.ResetRate(entry)
	end
	record.Rates = kept
	record.Slots = slots
	record.Passives = passivesFor(combatantId, slots) -- (2026-10-13) Arsenal and activate read them
	record.Arsenal = Arsenal.new(slots, record.Passives)
	local _, kitSpecial = kitFor(primary.Id)
	local legacy = WeaponSlots.ToLegacy(slots)
	legacy.SpecialId = if slots.Special ~= nil then slots.Special else kitSpecial or primary.SpecialId
	slots.Special = legacy.SpecialId
	runtime.Loadout = legacy
	activate(record, 1)
	publishSlots(combatant, record)
	publishArsenal(combatantId, record)
	return true
end

------------------------------------------------------------------------------------------------
-- Equip
------------------------------------------------------------------------------------------------

--[[
	The legacy one-weapon API (modes, Gun Game, bots, MatchService): the loadout's weapon becomes the
	PRIMARY (any weapon), its SubWeaponId the utility when it names a throwable ("" keeps the current /
	default utility; legacy callers pass "" for "the kit"), the secondary stays. Slot 1 becomes active.
]]
function WeaponService:Equip(combatantId: CombatantId, loadout: Loadout): boolean
	if type(combatantId) ~= "number" then
		error("WeaponService:Equip: combatantId must be a CombatantId", 2)
	end
	if type(loadout) ~= "table" or type(loadout.WeaponId) ~= "string" then
		error("WeaponService:Equip: loadout must be a Loadout table with a WeaponId", 2)
	end
	if CharacterService:GetCombatant(combatantId) == nil then
		return false
	end
	local definition = WeaponData.Get(loadout.WeaponId)
	if definition == nil then
		log:Warn("Equip: unknown weapon %s for combatant %d", tostring(loadout.WeaponId), combatantId)
		return false
	end
	if not isImplemented(definition.Id) then
		log:Warn("Equip: weapon %s (%s) has no archetype implementation yet", definition.Id, definition.Archetype)
		return false
	end
	local record = recordFor(combatantId)
	local current = if record ~= nil then record.Slots else nil
	local slots = WeaponSlots.FromLegacy(loadout, current)
	if type(loadout.SpecialId) ~= "string" or loadout.SpecialId == "" then
		slots.Special = nil -- the primary's kit special
	end
	return equipSlots(combatantId, slots)
end

--[[
	Wave H (Chat 32, additive): equips three slots { Primary, Secondary, Utility, Special?, Skins? } (item
	ids; Skins maps a slot name to a WeaponModels skin name). Unknown items fall back to that slot's
	default; false when the combatant is unknown or the primary cannot be equipped. Refills the magazines.
]]
function WeaponService:EquipSlots(combatantId: CombatantId, slots: SlotLoadout): boolean
	if type(combatantId) ~= "number" then
		error("WeaponService:EquipSlots: combatantId must be a CombatantId", 2)
	end
	if type(slots) ~= "table" then
		error("WeaponService:EquipSlots: slots must be a { Primary, Secondary, Utility } table", 2)
	end
	return equipSlots(combatantId, slots)
end

function WeaponService:GetLoadout(combatantId: CombatantId): Loadout?
	local record = recordFor(combatantId)
	local loadout = if record ~= nil then record.Runtime.Loadout else nil
	return if loadout ~= nil then copyLoadout(loadout) else nil
end

-- Wave H (Chat 32, additive): the combatant's slots (a copy) or nil before its first equip.
function WeaponService:GetSlots(combatantId: CombatantId): SlotLoadout?
	local record = recordFor(combatantId)
	local slots = if record ~= nil then record.Slots else nil
	return if slots ~= nil then copySlots(slots) else nil
end

-- Wave H (Chat 32, additive): slots, magazines and reload as the server sees them (specs, tools, bots).
function WeaponService:GetArsenal(combatantId: CombatantId): ArsenalInfo?
	local record = recordFor(combatantId)
	local arsenal = if record ~= nil then record.Arsenal else nil
	local slots = if record ~= nil then record.Slots else nil
	if arsenal == nil or slots == nil then
		return nil
	end
	local ammo: { number } = {}
	local sizes: { number } = {}
	for index = 1, WeaponSlots.Count do
		table.insert(ammo, Arsenal.GetAmmo(arsenal, index))
		table.insert(sizes, Arsenal.GetMagSize(arsenal, index))
	end
	local reload = arsenal.Reload
	return {
		Slots = copySlots(slots),
		ActiveSlot = arsenal.Active,
		Ammo = ammo,
		MagSize = sizes,
		Reloading = reload ~= nil,
		ReloadEndsAt = if reload ~= nil then reload.End else nil,
		ReadyAt = arsenal.ReadyAt,
	}
end

-- Wave H (Chat 32, additive): rounds in the active magazine (0 without one) and its size (0 = none).
function WeaponService:GetAmmo(combatantId: CombatantId): (number, number)
	local record = recordFor(combatantId)
	local arsenal = if record ~= nil then record.Arsenal else nil
	if arsenal == nil then
		return 0, 0
	end
	return Arsenal.GetAmmo(arsenal), Arsenal.GetMagSize(arsenal)
end

function WeaponService:IsReloading(combatantId: CombatantId): boolean
	local record = recordFor(combatantId)
	local arsenal = if record ~= nil then record.Arsenal else nil
	return arsenal ~= nil and arsenal.Reload ~= nil
end

function WeaponService:GetActiveSlot(combatantId: CombatantId): number
	local record = recordFor(combatantId)
	local arsenal = if record ~= nil then record.Arsenal else nil
	return if arsenal ~= nil then arsenal.Active else 1
end

-- Wave H (Chat 32): ammo of a slot (default: the active one; math.huge = a full magazine),
-- cancelling that slot's running reload, published at once. (audit 2026-11-12, server_match#54) RefillAmmo and
-- Infinite Ink (keepLoaded) call this; the method :_SetAmmo is the Studio-only spec hook.
local function setAmmo(combatantId: CombatantId, ammo: number, index: number?)
	local record = recordFor(combatantId)
	local arsenal = if record ~= nil then record.Arsenal else nil
	local slot = if arsenal ~= nil then Arsenal.GetSlot(arsenal, index) else nil
	if record ~= nil and arsenal ~= nil and slot ~= nil and slot.Magazine ~= nil then
		slot.Ammo = math.clamp(math.floor(ammo), 0, (slot.Magazine :: Magazine.Params).Size)
		local reload = arsenal.Reload
		if reload ~= nil and reload.Slot == slot.Index then
			Arsenal.CancelReload(arsenal)
		end
		publishArsenal(combatantId, record)
	end
end

-- Wave H (Chat 32, specs only): setAmmo for specs.
function WeaponService:_SetAmmo(combatantId: CombatantId, ammo: number, index: number?)
	assert(RunService:IsStudio(), "WeaponService:_SetAmmo is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	setAmmo(combatantId, ammo, index)
end

-- Admin panel 2026-10-08 (players helper, additive; CONTRACT.md §1 wave 2): fills every slot's magazine.
-- Each slot goes through setAmmo(id, math.huge, slot): math.huge clamps to that magazine's size, a running
-- reload of the slot is cancelled, and the state is published at once. Slots without a magazine are left
-- alone; ink is CharacterService's (AddInk). False when the combatant has no arsenal.
function WeaponService:RefillAmmo(combatantId: CombatantId): boolean
	if type(combatantId) ~= "number" then
		error("WeaponService:RefillAmmo: combatantId must be a CombatantId", 2)
	end
	local record = recordFor(combatantId)
	if record == nil or record.Arsenal == nil then
		return false
	end
	for index = 1, WeaponSlots.Count do
		setAmmo(combatantId, math.huge, index)
	end
	return true
end

-- Clears archetype state (bloom, charges, rolls: a roll in progress ends at once, QA-05). Sequences
-- and the rate budget are kept; so are the magazines and a running reload (wave H).
function WeaponService:ResetCombatant(combatantId: CombatantId)
	local record = recordFor(combatantId)
	if record == nil then
		return
	end
	endOrphanedRoll(combatantId)
	local runtime = record.Runtime
	local behaviour = runtime.Behaviour
	local definition = runtime.Definition
	runtime.ArchetypeState = if behaviour ~= nil and definition ~= nil then behaviour.NewState(definition) else {}
	record.ZoomSince = nil
	endInspect(combatantId, record) -- (2026-10-10, gun inspect)
end

function WeaponService:IsBusy(combatantId: CombatantId): boolean
	local record = recordFor(combatantId)
	if record == nil then
		return false
	end
	local behaviour = record.Runtime.Behaviour
	return behaviour ~= nil and behaviour.IsBusy ~= nil and behaviour.IsBusy(record.Runtime)
end

--[[
	Wave H (Chat 32): the slots of a loadout as InventoryService reports it (profile v4, Chat 35:
	{ Index, Primary, Secondary, Utility, Special, Skins, + the legacy WeaponId / SubWeaponId / SpecialId });
	a legacy-only table (no Primary) maps onto `current` by WeaponSlots.FromLegacy.
]]
local function slotsOf(loadout: any, current: SlotLoadout?): SlotLoadout
	if type(loadout) == "table" and type(loadout.Primary) == "string" then
		return WeaponSlots.Sanitize(loadout)
	end
	if type(loadout) == "table" and type(loadout.WeaponId) == "string" then
		return WeaponSlots.FromLegacy(loadout, current)
	end
	return WeaponSlots.Sanitize(current or WeaponSlots.Defaults())
end

-- A player's selected loadout (InventoryService:GetLoadout: the starter loadout until the profile loads).
local function savedSlots(player: Player, current: SlotLoadout?): SlotLoadout
	local ok, loadout = pcall(InventoryService.GetLoadout, InventoryService, player)
	return slotsOf(if ok then loadout else nil, current)
end

-- (2026-10-14, Equip frame v2; reference/equip_frame_v2/PLAN.md §10.2) what a spawn equips: the Equip frame's unsaved
-- slots for this match or the selected loadout, Random slots rolled (InventoryService:GetSpawnLoadout); the selected
-- loadout when that is missing. Outside a spawn (reequipOutsideMatch) the saved preference stays savedSlots.
local function spawnSlots(player: Player, current: SlotLoadout?): SlotLoadout
	local getter = (InventoryService :: any).GetSpawnLoadout
	if type(getter) ~= "function" then
		return savedSlots(player, current)
	end
	local ok, loadout = pcall(getter, InventoryService, player)
	return if ok then slotsOf(loadout, current) else savedSlots(player, current)
end

local function equipInitial(combatant: Combatant)
	local player = combatant.Player
	if player ~= nil then
		if not equipSlots(combatant.Id, spawnSlots(player, nil)) then
			WeaponService:Equip(combatant.Id, defaultLoadout())
		end
		return
	end
	if not WeaponService:Equip(combatant.Id, defaultLoadout()) then
		log:Warn("could not equip the default loadout on combatant %d", combatant.Id)
	end
end

-- The saved loadout is a preference: it re-equips only outside matches (wave H: all three slots, the
-- special and the skins; unchanged slots keep their magazines only if nothing changed at all).
local function reequipOutsideMatch(player: Player, loadout: any?)
	if MatchPhases.IsInMatch(matchPhase()) then
		return
	end
	local combatant = CharacterService:GetCombatantByPlayer(player)
	if combatant == nil then
		return
	end
	local record = recordFor(combatant.Id)
	local current = if record ~= nil then record.Slots else nil
	local wanted = if loadout ~= nil then slotsOf(loadout, current) else savedSlots(player, current)
	if WeaponSlots.Equal(wanted, current) then
		return
	end
	if not equipSlots(combatant.Id, wanted) then
		log:Warn("could not equip %s's loadout", player.Name)
	end
end

-- Wave H: whether a spawn may apply a player's own loadout (outside a match, or a "Loadout" mode).
local function ownLoadoutsAllowed(): boolean
	if not MatchPhases.IsInMatch(matchPhase()) then
		return true
	end
	local modeId = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId)
	if type(modeId) ~= "string" then
		return true
	end
	local ok, mode = pcall(ModeService.Get, ModeService, modeId)
	local rules = if ok and type(mode) == "table" then (mode :: any).WeaponRules else nil
	return rules == nil or (rules.Mode == "Loadout" and rules.AllowedWeapons == nil)
end

-- Wave H: every (re)spawn starts a new life with full magazines on slot 1; a player whose selected
-- loadout changed (lobby, loadout screen) gets it now ("loadout changes apply on the next spawn").
local function onCharacterSpawned(combatant: Combatant)
	local record = recordFor(combatant.Id)
	if record == nil then
		return
	end
	record.ZoomSince = nil -- (2026-10-07) a new life starts unzoomed
	endInspect(combatant.Id, record) -- (2026-10-10, gun inspect) and without an inspect
	local player = combatant.Player
	if player ~= nil and player.Parent ~= nil and ownLoadoutsAllowed() then
		local wanted = spawnSlots(player, record.Slots) -- (2026-10-14, Equip frame v2)
		-- (2026-10-13) a passive equipped / unlocked since the last equip counts as a change too
		local passivesChanged = false
		local nowPassives = passivesFor(combatant.Id, wanted)
		local hadPassives = record.Passives or {}
		for _, name in WeaponSlots.Names do
			if WeaponTuning.encode(nowPassives[name]) ~= WeaponTuning.encode(hadPassives[name]) then
				passivesChanged = true
			end
		end
		if (not WeaponSlots.Equal(wanted, record.Slots) or passivesChanged) and equipSlots(combatant.Id, wanted) then
			return -- a fresh arsenal is already full, slot 1
		end
	end
	local arsenal = record.Arsenal
	if arsenal == nil then
		return
	end
	local previous = arsenal.Active
	Arsenal.Refill(arsenal)
	FireValidator.ResetRate(record.Entry)
	record.Rates = {}
	if previous ~= arsenal.Active then
		endOrphanedRoll(combatant.Id)
		activate(record, arsenal.Active)
	end
	publishArsenal(combatant.Id, record)
end

------------------------------------------------------------------------------------------------
-- Firing
------------------------------------------------------------------------------------------------

-- The server-side muzzle for `direction` (bots; the same rule a client uses).
function WeaponService:GetMuzzlePosition(combatantId: CombatantId, direction: Vector3): Vector3?
	local root = CharacterService:GetRootPart(combatantId)
	if root == nil or typeof(direction) ~= "Vector3" or direction.Magnitude < 1e-6 then
		return nil
	end
	local chest = ShotMath.GetChest(ShotMath.GetFeet(root.Position))
	local muzzle = ShotMath.GetMuzzle(chest, direction)
	if ProjectileService:IsLineBlocked(chest, muzzle) then
		return ShotMath.GetFallbackOrigin(chest, direction)
	end
	return muzzle
end

--[[
	The claimed origin must be near the shooter's chest as the server saw it around the fire time (the
	window starts MuzzleHistoryWindow before `rewind`, the latency-bounded fire time), and (Chat 24B, W1)
	no higher above the highest chest in that window than a muzzle can be (MuzzleForward + MuzzleUp:
	aiming straight up) plus MuzzleSlack and the shooter's vertical motion over MuzzleLead: an origin
	raised over cover (a periscope) is refused whatever direction it claims. Line of sight is checked from
	the history chest nearest the origin.
	(2026-10-12, live fix: shots) An origin farther than that from every chest is also judged against the newest
	chest carried along the server-observed velocity for `lead` seconds (originLead: the server's copy of a jump-pad
	launch, a fall or a laggy client trails it), capped at OriginLeadMaxDistance studs; the carry may not pass
	through a wall, and the carried chest then counts for the height cap and the line of sight.
]]
local function validateOrigin(combatantId: CombatantId, origin: Vector3, direction: Vector3, rewind: number, time: number, lead: number): Vector3?
	local root = CharacterService:GetRootPart(combatantId)
	if root == nil then
		return nil
	end
	local fromTime = rewind - VALIDATION.MuzzleHistoryWindow
	local distance = ProjectileService:GetChestDistance(combatantId, origin, fromTime, time)
	local chest = ShotMath.GetChest(ShotMath.GetFeet(root.Position))
	local current = (chest - origin).Magnitude
	if distance == nil or current < distance then
		distance = current
	end
	-- (2026-10-12, live fix: shots) the newest chest carried forward (only when the history alone refuses)
	local ahead: Vector3? = nil
	if (distance :: number) > MAX_MUZZLE_DISTANCE then
		local moving = ProjectileService:GetObservedVelocity(combatantId, time, VALIDATION.OriginLeadVelocitySpan)
		local point, gap = FireValidator.LeadPoint(chest, moving or Vector3.zero, lead, VALIDATION.OriginLeadMaxDistance, origin)
		if point ~= nil and gap <= MAX_MUZZLE_DISTANCE and not ProjectileService:IsLineBlocked(chest, point) then
			ahead = point
			distance = gap
		end
	end
	if (distance :: number) > MAX_MUZZLE_DISTANCE then
		return nil
	end
	-- W1: the height cap over the highest chest the server saw in the window (and the carried chest).
	local lowestNegative = ProjectileService:FindChest(combatantId, fromTime, time, function(sample: Vector3): number
		return -sample.Y
	end)
	local top = if lowestNegative ~= nil then math.max(chest.Y, -lowestNegative) else chest.Y
	if ahead ~= nil then
		top = math.max(top, ahead.Y)
	end
	local velocity = ProjectileService:GetObservedVelocity(combatantId, time, WEAPON_SECURITY.MuzzleLead) or Vector3.zero
	if origin.Y > top + MUZZLE_RISE + VALIDATION.MuzzleSlack + math.abs(velocity.Y) * WEAPON_SECURITY.MuzzleLead then
		return nil
	end
	local _, nearest = ProjectileService:FindChest(combatantId, fromTime, time, function(sample: Vector3): number
		return (sample - origin).Magnitude
	end)
	local from = if nearest ~= nil and (nearest - origin).Magnitude < current then nearest else chest
	if ahead ~= nil then
		from = ahead -- nearer than every history chest (they all failed the distance)
	end
	if ProjectileService:IsLineBlocked(from, origin) then
		return ShotMath.GetFallbackOrigin(from, direction)
	end
	return origin
end

-- Wave H: the arsenal refusals of a shot and how they are reported (an honest client predicts them).
local ARSENAL_REPORTS: { [string]: string } = {
	Switching = "Weapon.Switch",
	Reloading = "Weapon.Reload",
	NoAmmo = "Weapon.Ammo",
}

-- Wave H: starts the automatic reload of the magazine a shot just emptied (when the tank can pay).
local function autoReload(combatantId: CombatantId, record: Record, at: number)
	local arsenal = record.Arsenal
	local slot = if arsenal ~= nil then Arsenal.GetSlot(arsenal) else nil
	local magazine = if slot ~= nil then slot.Magazine else nil
	if arsenal == nil or slot == nil or magazine == nil then
		return
	end
	if Magazine.CanReload(magazine, slot.Ammo, CharacterService:GetInk(combatantId)) then
		Arsenal.StartReload(arsenal, at, true)
		stats.AutoReloads += 1
	end
end

-- (2026-10-14, admin dashboard N1) Infinite Ink: fills the magazine in hand (ending its reload) when it needs it.
local function keepLoaded(combatantId: CombatantId, record: Record)
	local arsenal = record.Arsenal
	local slot = if arsenal ~= nil then Arsenal.GetSlot(arsenal) else nil
	local magazine = if slot ~= nil then slot.Magazine else nil
	if arsenal == nil or slot == nil or magazine == nil then
		return
	end
	local reload = arsenal.Reload
	if slot.Ammo < (magazine :: Magazine.Params).Size or (reload ~= nil and reload.Slot == slot.Index) then
		setAmmo(combatantId, math.huge)
	end
end

-- (2026-10-14, admin dashboard N11) The admin fire rate of a shot (Powers FireRate, 1 when off). A lowered rate takes
-- over FIRE_RATE_EASE s after the first shot that sees it: the client's AdminFireRate attribute trails the server by a
-- round trip, so shots already fired at the old cadence are neither refused nor reported.
local FIRE_RATE_EASE = 1
local function adminFireScale(combatantId: CombatantId, record: Record, time: number): number
	local scale = Powers.Scale(combatantId, "FireRate")
	local held = record.AdminFireRate
	if held == nil and scale == 1 then
		return 1
	end
	if held ~= nil and scale == held.Scale then
		held.Until = nil
		return scale
	end
	if held == nil or scale > held.Scale then
		record.AdminFireRate = if scale ~= 1 then { Scale = scale, Until = nil } else nil
		return scale
	end
	local untilTime = held.Until
	if untilTime == nil then
		untilTime = time + FIRE_RATE_EASE
		held.Until = untilTime
	end
	if time < untilTime then
		return held.Scale
	end
	record.AdminFireRate = if scale ~= 1 then { Scale = scale, Until = nil } else nil
	return scale
end

local function submitFire(combatantId: CombatantId, player: Player?, request: any): (boolean, string?)
	local shapeOk, shapeProblem = validateFire(request)
	if not shapeOk then
		report(player, "Weapon.Malformed", "Medium", tostring(shapeProblem))
		return reject(combatantId, "Malformed")
	end
	local fire = request :: WeaponFireRequest
	local record = recordFor(combatantId)
	local combatant = CharacterService:GetCombatant(combatantId)
	if record == nil or combatant == nil then
		return reject(combatantId, "NoCombatant")
	end
	local entry = record.Entry
	local sequenceOk, sequenceReason, contiguous = FireValidator.CheckSequence(entry, "Fire", fire.Seq)
	if not sequenceOk then
		report(player, "Weapon.Sequence", if sequenceReason == "Duplicate" then "Low" else "Medium", string.format("Seq %s (%s)", tostring(fire.Seq), tostring(sequenceReason)))
		return reject(combatantId, sequenceReason :: string)
	end
	local runtime = record.Runtime
	local definition = runtime.Definition
	local behaviour = runtime.Behaviour
	if definition == nil or behaviour == nil or fire.WeaponId ~= definition.Id then
		report(player, "Weapon.NotEquipped", "Low", string.format("fired %s, equipped %s", fire.WeaponId, if definition then definition.Id else "none"))
		return reject(combatantId, "NotEquipped")
	end
	local time = now()
	local clockOk = FireValidator.CheckClock(fire.ClientTime, time)
	if not clockOk then
		report(player, "Weapon.ClockSkew", "Low", string.format("ClientTime off by %.3f s", fire.ClientTime - time))
		return reject(combatantId, "ClockSkew")
	end
	-- (2026-10-10, gun inspect) a fresh fire request for the gun in hand ends the inspect, whatever the checks below
	-- decide: the trigger press already ended it on the shooter's own screen
	endInspect(combatantId, record)
	-- Chat 24B (W3): the controls lock and the character state first — a shot in flight when the shooter
	-- died or was reset is a race, not an archetype violation (it was reported Medium).
	if MatchPhases.ControlsLocked(matchPhase()) then
		return reject(combatantId, "ControlsLocked")
	end
	local stateId = CharacterService:GetState(combatantId)
	local stateInfo = CharacterState.GetInfo(stateId)
	if not stateInfo.CanFire or CharacterService:GetRootPart(combatantId) == nil then
		return reject(combatantId, "CannotFire")
	end
	-- Chat 24B (W2 / W7): the archetype judges the shot at its latency-bounded time. (audit 2026-11-12, D2 /
	-- server_match#4 #5) never a time ahead of the server's: CheckClock lets a ClientTime run MaxFutureSkew ahead, which
	-- would cut a switch, a reload, a cooldown or a wind-up short by that much (Arsenal.CheckFire / Fire, Validate, Resolve)
	local timed = anchored(player, fire, time)
	if timed.ClientTime > time then
		timed = table.clone(timed)
		timed.ClientTime = time
	end
	-- Wave H (Chat 32): the weapon must be in hand (switch over, no reload) with a round in the magazine.
	local arsenal = record.Arsenal
	-- (2026-10-14, admin dashboard N1) Infinite Ink: the magazine in hand is always full (a running reload of it ends)
	local infiniteInk = arsenal ~= nil and Arsenal.UsesMagazine(arsenal) and Powers.Has(combatantId, "InfInk")
	if infiniteInk then
		keepLoaded(combatantId, record)
	end
	if arsenal ~= nil then
		local ready, why = Arsenal.CheckFire(arsenal, timed.ClientTime, TIMING_SLACK)
		if not ready then
			local reason = why or "NotReady"
			local category = ARSENAL_REPORTS[reason]
			if category ~= nil then
				report(player, category, "Low", string.format("%s shot %d refused: %s", definition.Id, fire.Seq, reason))
			end
			return reject(combatantId, reason)
		end
	end
	if behaviour.Validate ~= nil then
		local called, valid, reason, category = pcall(behaviour.Validate :: any, context, runtime, timed, time)
		if not called then
			log:Error("%s Validate failed: %s", definition.Archetype, tostring(valid))
			return reject(combatantId, "ValidateFailed")
		end
		if valid ~= true then
			if type(category) == "string" then
				report(player, category, "Medium", string.format("%s shot %d: %s", definition.Id, fire.Seq, tostring(reason)))
			end
			return reject(combatantId, if type(reason) == "string" then reason else "Invalid")
		end
	end
	local interval = if behaviour.FireInterval ~= nil then behaviour.FireInterval(definition, fire, runtime) else definition.FireInterval
	interval /= adminFireScale(combatantId, record, time) -- (2026-10-14, admin dashboard N11) the admin fire rate
	local rateOk, rateReason = FireValidator.CheckRate(entry, fire.ClientTime, time, interval)
	if not rateOk then
		-- Chat 24B (W5): spacing is evidence (Medium); an arrival-budget overflow is network bunching.
		if rateReason == "FireBurst" then
			report(player, "Weapon.FireBurst", "Low", string.format("%s shot %d arrived in a burst", definition.Id, fire.Seq))
			return reject(combatantId, "FireBurst")
		end
		report(player, "Weapon.FireRate", "Medium", string.format("%s shot %d too fast", definition.Id, fire.Seq))
		return reject(combatantId, "FireRate")
	end
	local direction = fire.Direction.Unit
	local isBot = player == nil
	-- Bots have no latency: their shots leave now and see victims where they are. Players' shots are
	-- compensated for at most their measured latency (Chat 24B, W2).
	local clientTime = if player == nil then time else FireValidator.Anchor(fire.ClientTime, time, rewindAllowance(player))
	local origin = validateOrigin(combatantId, fire.Origin, direction, clientTime, time, originLead(player))
	if origin == nil then
		report(player, "Weapon.Muzzle", "Medium", string.format("origin %.1f studs from the chest", ((CharacterService:GetPosition(combatantId) or fire.Origin) - fire.Origin).Magnitude))
		return reject(combatantId, "Muzzle")
	end
	-- Wave H: a magazine weapon pays with a round (below); the kid refill still pauses on every shot.
	local usesMagazine = arsenal ~= nil and Arsenal.UsesMagazine(arsenal)
	local paidInk = 0 -- (audit 2026-11-13, Lows: server_match#42) the tank ink this shot took (back if Resolve fails)
	if usesMagazine then
		CharacterService:MarkInkUse(combatantId)
	else
		local inkCost = if behaviour.InkCost ~= nil then behaviour.InkCost(definition, fire, runtime) else definition.InkCost
		if not CharacterService:TryConsumeInk(combatantId, inkCost) then
			return reject(combatantId, "NoInk")
		end
		paidInk = inkCost
	end
	FireValidator.CommitShot(entry, fire.ClientTime, time, interval)
	if arsenal ~= nil then
		local autoAt = Arsenal.Fire(arsenal, timed.ClientTime)
		-- (2026-11-03, weapon balance; reference/weapon_balance) a cooldown weapon (the Ink RPG): the record's
		-- GrenadeLockedUntil is the HUD's G-slot countdown (Arsenal.CheckFire refuses "Cooldown" until then; no report)
		local cooldownUntil = Arsenal.GetCooldownUntil(arsenal)
		if cooldownUntil ~= nil then
			local holder = CharacterService:GetCombatant(combatantId)
			if holder ~= nil and holder.Record ~= nil then
				holder.Record:SetAttribute("GrenadeLockedUntil", cooldownUntil)
			end
		end
		if infiniteInk then
			-- (2026-10-14, admin dashboard N1) Infinite Ink: the round comes straight back, no reload starts
			local slot = Arsenal.GetSlot(arsenal)
			local magazine = if slot ~= nil then slot.Magazine else nil
			if slot ~= nil and magazine ~= nil then
				slot.Ammo = (magazine :: Magazine.Params).Size
			end
		elseif autoAt ~= nil then
			autoReload(combatantId, record, autoAt)
		end
		publishArsenal(combatantId, record)
	end

	local seed = if contiguous then ShotMath.ShotSeed(combatantId, fire.Seq) else serverRandom:NextInteger(0, SEED_LIMIT)
	local shot: WeaponTypes.ValidatedShot = {
		CombatantId = combatantId,
		Player = player,
		Request = timed,
		Definition = definition,
		Runtime = runtime,
		Origin = origin :: Vector3,
		Direction = direction,
		ClientTime = timed.ClientTime,
		SpawnTime = clientTime,
		ViewDelay = if isBot then 0 else FireValidator.ViewDelay(clientTime, time),
		Seed = seed,
		Grounded = stateInfo.Grounded,
		PaintOwnerId = combatant.PaintOwnerId,
		-- (2026-10-07) the zoom's ramp at the shot's (latency-bounded) time; bots never zoom
		Zoom = Zoom.Factor(Zoom.Params(definition), record.ZoomSince, timed.ClientTime),
	}
	local ok, resolved = pcall(behaviour.Resolve, context, shot)
	if not ok then
		log:Error("%s behaviour failed to resolve a shot: %s", definition.Archetype, tostring(resolved))
		-- (audit 2026-11-13, Lows: server_match#42) a refused shot: the tank ink it paid comes back (a magazine round,
		-- like the shot's fire-rate slot, stays spent)
		if paidInk > 0 then
			CharacterService:AddInk(combatantId, paidInk)
		end
		return reject(combatantId, "ResolveFailed")
	end
	if resolved == nil then
		if paidInk > 0 then -- (audit 2026-11-13, Lows: server_match#42) as above
			CharacterService:AddInk(combatantId, paidInk)
		end
		return reject(combatantId, "ResolveFailed")
	end
	stats.Accepted += 1
	local finalDirection = resolved.Direction
	if relay ~= nil then
		local yaw, pitch = Spread.ToYawPitch(direction)
		relay:SetAim(combatantId, yaw, pitch)
	end
	sendShotFired(combatant, {
		ShooterId = combatantId,
		WeaponId = definition.Id,
		Origin = origin :: Vector3,
		Direction = finalDirection,
		Seed = resolved.Seed,
		ServerTime = clientTime,
		-- (audit 2026-11-13, Lows: server_match#42) only the charge the archetype resolved: a shooter's raw client
		-- Charge was echoed to the other players (their shot cues read it)
		Charge = resolved.Charge,
		-- Chat 24 (security): only a Variant the archetype validated and resolved (Roller flicks,
		-- Dualies hands) is echoed. A raw client string made remote FX play "ChargeBegin" / "ChargeEnd"
		-- telegraphs instead of the shot: silent, beamless charger shots.
		Variant = resolved.Variant,
	})
	WeaponService.ShotResolved:Fire(combatantId, fire)
	return true, nil
end

function WeaponService:SubmitFire(combatantId: CombatantId, request: WeaponFireRequest): (boolean, string?)
	if type(combatantId) ~= "number" then
		error("WeaponService:SubmitFire: combatantId must be a CombatantId", 2)
	end
	return submitFire(combatantId, playerOf(combatantId), request)
end

--[[
	(2026-10-10, gun inspect) A BeginInspect that passed the shared checks: InspectRules.CanBegin on its
	latency-bounded start (that start only spaces the next one), then InspectEndsAt = arrival +
	InspectConfig.Duration. A refusal is reported as "Weapon.Inspect" at InspectRules.SeverityOf.
]]
local function beginInspect(combatantId: CombatantId, player: Player?, record: Record, action: WeaponActionRequest, time: number): (boolean, string?)
	local at = anchored(player, action, time).ClientTime
	local ok, refusal = InspectRules.CanBegin(inspectFacts(combatantId, record), at, InspectConfig.Server.MinSpacing, TIMING_SLACK)
	if not ok then
		local reason: string = refusal or "Invalid"
		report(player, InspectRules.Category, InspectRules.SeverityOf(reason), string.format("%s inspect refused: %s", action.WeaponId, reason))
		return false, reason
	end
	record.InspectAt = at
	-- (2026-11-10, weapon inspect build) the Showcase inspect lasts as long as the held gun's preset (Classic: 3 s)
	local length = InspectShow.duration(InspectShow.presetFor(action.WeaponId))
	record.InspectLength = length
	record.InspectEndsAt = time + length
	record.InspectHoldAt = nil
	record.InspectHoldUntil = nil
	publishInspect(combatantId, record)
	return true, nil
end

local function submitAction(combatantId: CombatantId, player: Player?, request: any): (boolean, string?)
	local shapeOk, shapeProblem = validateAction(request)
	if not shapeOk then
		report(player, "Weapon.Malformed", "Medium", tostring(shapeProblem))
		return false, "Malformed"
	end
	local action = request :: WeaponActionRequest
	local record = recordFor(combatantId)
	if record == nil then
		return false, "NoCombatant"
	end
	local sequenceOk, sequenceReason = FireValidator.CheckSequence(record.Entry, "Action", action.Seq)
	if not sequenceOk then
		report(player, "Weapon.Sequence", "Low", string.format("action Seq %s (%s)", tostring(action.Seq), tostring(sequenceReason)))
		return false, sequenceReason
	end
	-- (2026-10-10, gun inspect) EndInspect only clears the cosmetic InspectEndsAt: accepted for any gun (it may trail
	-- a slot switch, which already cleared it) and any clock; nothing changes without an inspect.
	if action.Action == "EndInspect" then
		endInspect(combatantId, record)
		return true, nil
	elseif action.Action == "HoldInspect" or action.Action == "ResumeInspect" then
		-- (2026-11-10, weapon inspect build) they only move the cosmetic inspect's clock: like EndInspect, accepted for
		-- any gun and any client clock (the server's own arrival time is what counts)
		return holdInspect(combatantId, record, action.Action == "HoldInspect", now())
	end
	local runtime = record.Runtime
	local definition = runtime.Definition
	local behaviour = runtime.Behaviour
	if definition == nil or behaviour == nil or action.WeaponId ~= definition.Id then
		report(player, "Weapon.NotEquipped", "Low", string.format("action for %s", action.WeaponId))
		return false, "NotEquipped"
	end
	local time = now()
	if not FireValidator.CheckClock(action.ClientTime, time) then
		report(player, "Weapon.ClockSkew", "Low", "action ClientTime outside the allowed skew")
		return false, "ClockSkew"
	end
	-- (2026-10-10, gun inspect) a gun action (trigger press or release, secondary, zoom) ends the inspect: the press
	-- already ended it on the player's own screen. BeginInspect starts (or restarts) one.
	if InspectRules.EndingActions[action.Action] then
		endInspect(combatantId, record)
	elseif action.Action == "BeginInspect" then
		return beginInspect(combatantId, player, record, action, time)
	end
	-- (2026-10-07) Zoom: the start is latency-bounded like a charge start (an unbounded backdated BeginZoom
	-- would skip the accuracy ramp); a second BeginZoom keeps the first, an EndZoom while unzoomed changes nothing.
	if action.Action == "BeginZoom" or action.Action == "EndZoom" then
		if Zoom.Params(definition) == nil then
			return false, "NoZoom"
		end
		if action.Action == "EndZoom" then
			record.ZoomSince = nil
		elseif record.ZoomSince == nil then
			record.ZoomSince = anchored(player, action, time).ClientTime
		end
		return true, nil
	end
	if behaviour.OnAction == nil then
		return true, nil -- the archetype streams nothing (e.g. Shooter): accepted, no effect
	end
	-- Chat 24B (W7): a charge start / roller press is at most the measured latency (+ slack) old: a
	-- BeginPrimary backdated by up to MaxClientTimeSkew gave an instant full charge or no wind-up.
	local ok, accepted, reason = pcall(behaviour.OnAction, context, runtime, anchored(player, action, time))
	if not ok then
		log:Error("%s OnAction failed: %s", definition.Archetype, tostring(accepted))
		return false, "ActionFailed"
	end
	return accepted == true, reason
end

function WeaponService:SubmitAction(combatantId: CombatantId, request: WeaponActionRequest): (boolean, string?)
	if type(combatantId) ~= "number" then
		error("WeaponService:SubmitAction: combatantId must be a CombatantId", 2)
	end
	return submitAction(combatantId, playerOf(combatantId), request)
end

-- (2026-10-07, additive) How far the combatant's zoom has come at `time` (default now): 0..1, the value a shot
-- leaving then gets (0 when not zoomed, unknown, or the weapon in hand cannot zoom).
function WeaponService:GetZoom(combatantId: CombatantId, time: number?): number
	local record = recordFor(combatantId)
	if record == nil then
		return 0
	end
	return Zoom.Factor(Zoom.Params(record.Runtime.Definition), record.ZoomSince, time or now())
end

local function submitDodgeRoll(combatantId: CombatantId, player: Player?, request: any): (boolean, string?)
	local shapeOk, shapeProblem = validateDodge(request)
	if not shapeOk then
		report(player, "Weapon.Malformed", "Medium", tostring(shapeProblem))
		return false, "Malformed"
	end
	local roll = request :: DodgeRollRequest
	local record = recordFor(combatantId)
	if record == nil then
		return false, "NoCombatant"
	end
	local sequenceOk, sequenceReason = FireValidator.CheckSequence(record.Entry, "Dodge", roll.Seq)
	if not sequenceOk then
		report(player, "Weapon.Sequence", "Low", string.format("dodge Seq %s (%s)", tostring(roll.Seq), tostring(sequenceReason)))
		return false, sequenceReason
	end
	local time = now()
	if not FireValidator.CheckClock(roll.ClientTime, time) then
		report(player, "Weapon.ClockSkew", "Low", "dodge ClientTime outside the allowed skew")
		return false, "ClockSkew"
	end
	local runtime = record.Runtime
	local behaviour = runtime.Behaviour
	if behaviour == nil or behaviour.OnDodgeRoll == nil then
		report(player, "Weapon.DodgeRoll", "Low", "dodge roll with a weapon that cannot roll")
		return false, "NotSupported"
	end
	-- Chat 24B (W8): the roll window starts at most the measured latency (+ slack) before its arrival.
	local ok, accepted, reason = pcall(behaviour.OnDodgeRoll, context, runtime, anchored(player, roll, time))
	if not ok then
		log:Error("OnDodgeRoll failed: %s", tostring(accepted))
		return false, "DodgeFailed"
	end
	return accepted == true, reason
end

function WeaponService:SubmitDodgeRoll(combatantId: CombatantId, request: DodgeRollRequest): (boolean, string?)
	if type(combatantId) ~= "number" then
		error("WeaponService:SubmitDodgeRoll: combatantId must be a CombatantId", 2)
	end
	return submitDodgeRoll(combatantId, playerOf(combatantId), request)
end

------------------------------------------------------------------------------------------------
-- Wave H (Chat 32): switching slots and reloading
------------------------------------------------------------------------------------------------

local function refuseSwitch(reason: string): (boolean, string?)
	stats.SwitchRejected[reason] = (stats.SwitchRejected[reason] or 0) + 1
	return false, reason
end

local function refuseReload(reason: string): (boolean, string?)
	stats.ReloadRejected[reason] = (stats.ReloadRejected[reason] or 0) + 1
	return false, reason
end

local function submitSwitch(combatantId: CombatantId, player: Player?, request: any): (boolean, string?)
	local shapeOk, shapeProblem = validateSwitch(request)
	if not shapeOk then
		report(player, "Weapon.Malformed", "Medium", "switch: " .. tostring(shapeProblem))
		return refuseSwitch("Malformed")
	end
	local switch = request :: SwitchSlotRequest
	local record = recordFor(combatantId)
	local arsenal = if record ~= nil then record.Arsenal else nil
	if record == nil or arsenal == nil then
		return refuseSwitch("NoCombatant")
	end
	local sequenceOk, sequenceReason = FireValidator.CheckSequence(record.Entry, STREAM_SWITCH, switch.Seq)
	if not sequenceOk then
		report(player, "Weapon.Sequence", if sequenceReason == "Duplicate" then "Low" else "Medium", string.format("switch Seq %s (%s)", tostring(switch.Seq), tostring(sequenceReason)))
		return refuseSwitch(sequenceReason or "Sequence")
	end
	local time = now()
	if not FireValidator.CheckClock(switch.ClientTime, time) then
		report(player, "Weapon.ClockSkew", "Low", "switch ClientTime outside the allowed skew")
		return refuseSwitch("ClockSkew")
	end
	if MatchPhases.ControlsLocked(matchPhase()) then
		return refuseSwitch("ControlsLocked")
	end
	if not CharacterState.GetInfo(CharacterService:GetState(combatantId)).Alive then
		return refuseSwitch("Dead")
	end
	local from = arsenal.Active
	local at = anchored(player, switch, time).ClientTime
	local switched, reason = Arsenal.Switch(arsenal, switch.Slot, at)
	if not switched then
		report(player, "Weapon.Switch", "Low", string.format("switch to slot %s: %s", tostring(switch.Slot), tostring(reason)))
		return refuseSwitch(reason or "Invalid")
	end
	if reason == "Same" then
		return true, nil
	end
	stats.Switches += 1
	swapRates(record, from, arsenal.Active)
	endOrphanedRoll(combatantId)
	activate(record, arsenal.Active)
	publishArsenal(combatantId, record)
	return true, nil
end

--[[
	Wave H (Chat 32, additive): RequestSwitchSlot for bots and specs ({ Seq, Slot, ClientTime }; players
	go through the remote). Returns (accepted, reason?).
]]
function WeaponService:SubmitSwitchSlot(combatantId: CombatantId, request: SwitchSlotRequest): (boolean, string?)
	if type(combatantId) ~= "number" then
		error("WeaponService:SubmitSwitchSlot: combatantId must be a CombatantId", 2)
	end
	return submitSwitch(combatantId, playerOf(combatantId), request)
end

local function submitReload(combatantId: CombatantId, player: Player?, request: any): (boolean, string?)
	local shapeOk, shapeProblem = validateReload(request)
	if not shapeOk then
		report(player, "Weapon.Malformed", "Medium", "reload: " .. tostring(shapeProblem))
		return refuseReload("Malformed")
	end
	local reload = request :: ReloadRequest
	local record = recordFor(combatantId)
	local arsenal = if record ~= nil then record.Arsenal else nil
	if record == nil or arsenal == nil then
		return refuseReload("NoCombatant")
	end
	local sequenceOk, sequenceReason = FireValidator.CheckSequence(record.Entry, STREAM_RELOAD, reload.Seq)
	if not sequenceOk then
		report(player, "Weapon.Sequence", if sequenceReason == "Duplicate" then "Low" else "Medium", string.format("reload Seq %s (%s)", tostring(reload.Seq), tostring(sequenceReason)))
		return refuseReload(sequenceReason or "Sequence")
	end
	local time = now()
	if not FireValidator.CheckClock(reload.ClientTime, time) then
		report(player, "Weapon.ClockSkew", "Low", "reload ClientTime outside the allowed skew")
		return refuseReload("ClockSkew")
	end
	if MatchPhases.ControlsLocked(matchPhase()) then
		return refuseReload("ControlsLocked")
	end
	if not CharacterState.GetInfo(CharacterService:GetState(combatantId)).Alive then
		return refuseReload("Dead")
	end
	-- An instant reload is impossible: a ClientTime older than the latency allowance moves up to it.
	local at = anchored(player, reload, time).ClientTime
	local ok, reason = Arsenal.CheckReload(arsenal, reload.Slot, CharacterService:GetInk(combatantId), at, TIMING_SLACK)
	if not ok then
		if reason == "NotActive" or reason == "NoMagazine" then
			report(player, "Weapon.Reload", "Low", string.format("reload of slot %d refused: %s", reload.Slot, tostring(reason)))
		end
		return refuseReload(reason or "Invalid")
	end
	Arsenal.StartReload(arsenal, at, false)
	stats.Reloads += 1
	publishArsenal(combatantId, record)
	endInspect(combatantId, record) -- (2026-10-10, gun inspect) a reload uses the gun
	return true, nil
end

--[[
	Wave H (Chat 32, additive): RequestReload for bots and specs ({ Seq, Slot, ClientTime }). Returns
	(accepted, reason?): Full / NoInk / Reloading / Switching / NotActive / NoMagazine / ...
]]
function WeaponService:SubmitReload(combatantId: CombatantId, request: ReloadRequest): (boolean, string?)
	if type(combatantId) ~= "number" then
		error("WeaponService:SubmitReload: combatantId must be a CombatantId", 2)
	end
	return submitReload(combatantId, playerOf(combatantId), request)
end

-- Completes due reloads (ink drawn now) and drops the reloads of combatants that left the fight.
local function stepReloads()
	local time = now()
	for id, record in records do
		local arsenal = record.Arsenal
		local reload = if arsenal ~= nil then arsenal.Reload else nil
		if arsenal ~= nil and reload ~= nil then
			if not CharacterState.GetInfo(CharacterService:GetState(id)).Alive then
				Arsenal.CancelReload(arsenal)
				publishArsenal(id, record)
			elseif time >= reload.End then
				local rounds = Arsenal.CompleteReload(arsenal, CharacterService:GetInk(id), function(cost: number): boolean
					return CharacterService:TryConsumeInk(id, cost)
				end)
				if rounds > 0 then
					stats.ReloadsCompleted += 1
				end
				publishArsenal(id, record)
			end
		elseif arsenal ~= nil and CharacterState.GetInfo(CharacterService:GetState(id)).Alive then
			-- (2026-10-12, user request: "if a user stops firing it'll recharge") the stopped gun in hand recharges,
			-- each round paid like a reload's, but without restarting the tank's refill delay: TryConsumeInk would, and
			-- per-round payments then kept the tank from refilling (it ran out faster than before; reverted once for
			-- that). AddInk with a negative amount only drains.
			local added = Arsenal.TopUp(arsenal, time, CharacterService:GetInk(id), function(cost: number): boolean
				if CharacterService:GetInk(id) + 1e-6 < cost then
					return false
				end
				CharacterService:AddInk(id, -cost)
				return true
			end)
			if added > 0 then
				stats.TopUpRounds += added
				publishArsenal(id, record)
			end
		end
	end
end

-- (2026-10-10, gun inspect) Clears the published inspects that are over at `time`: expired, or the combatant died,
-- cannot fire or the controls locked (InspectRules.IsOver). Every Heartbeat.
local function stepInspects(time: number)
	for id, record in records do
		local endsAt = record.InspectEndsAt
		if endsAt ~= nil then
			local holdUntil = record.InspectHoldUntil
			if record.InspectHoldAt ~= nil and holdUntil ~= nil then
				-- (2026-11-10, weapon inspect build) a held inspect does not run out; the rules still end it, and its
				-- hold ends by itself at Hold.Max
				if InspectRules.IsOver(math.huge, time, inspectFacts(id, record)) then
					endInspect(id, record)
				elseif time >= holdUntil then
					resumeInspect(id, record, time)
				end
			elseif InspectRules.IsOver(endsAt, time, inspectFacts(id, record)) then
				endInspect(id, record)
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Misc
------------------------------------------------------------------------------------------------

------------------------------------------------------------------------------------------------
-- (2026-10-14, GameplayNew quick melee; reference/gameplay_new_live/melee) RequestMelee -> WeaponService/Melee
------------------------------------------------------------------------------------------------

local melee = Melee.new({
	Now = now,
	Exists = function(combatantId: CombatantId): boolean
		return CharacterService:GetCombatant(combatantId) ~= nil
	end,
	GetState = function(combatantId: CombatantId): number
		return CharacterService:GetState(combatantId)
	end,
	GetInfo = function(stateId: number): { Form: string, CanFire: boolean }
		if not CharacterState.IsValidId(stateId) then
			return { Form = "None", CanFire = false }
		end
		return CharacterState.GetInfo(stateId) :: any
	end,
	GetRootPart = function(combatantId: CombatantId): BasePart?
		return CharacterService:GetRootPart(combatantId)
	end,
	GetCombatantIds = function(): { number }
		local ids: { number } = {}
		for _, combatant in CharacterService:GetCombatants() do
			table.insert(ids, combatant.Id)
		end
		return ids
	end,
	GetHistorySample = function(combatantId: CombatantId, time: number): Melee.Sample?
		return ProjectileService:GetHistorySample(combatantId, time) :: any
	end,
	GetObservedVelocity = function(combatantId: CombatantId, time: number, span: number): Vector3?
		return ProjectileService:GetObservedVelocity(combatantId, time, span)
	end,
	IsLineBlocked = function(from: Vector3, to: Vector3): boolean
		return ProjectileService:IsLineBlocked(from, to)
	end,
	CanDamage = function(attackerId: CombatantId, victimId: CombatantId): boolean
		return TeamService:CanDamage(attackerId, victimId) == true
	end,
	-- the archetypes' damage path: ProjectileService:ApplyDamage -> DamageService:ApplyDamage (+ the specs' sink)
	ApplyDamage = context.ApplyDamage,
	GetAim = function(combatantId: CombatantId): (number?, number?)
		local current = relay
		if current == nil then
			return nil, nil
		end
		return current:GetAim(combatantId)
	end,
	ControlsLocked = controlsLockedNow,
	CheckSequence = function(combatantId: CombatantId, seq: number): (boolean, string?)
		local record = recordFor(combatantId)
		if record == nil then
			return false, "NoCombatant"
		end
		local ok, reason = FireValidator.CheckSequence(record.Entry, "Melee" :: any, seq)
		return ok, reason
	end,
	TimingAllowance = timingAllowance,
	RewindAllowance = rewindAllowance,
	OriginLead = function(player: Player): number
		return originLead(player)
	end,
	Report = report,
	-- the record attribute MeleeAt (other clients play the swing); a swing ends a running inspect
	Publish = function(combatantId: CombatantId, startedAt: number)
		local combatant = CharacterService:GetCombatant(combatantId)
		if combatant ~= nil then
			setAttribute(combatant.Record, MeleeConfig.Attribute, startedAt)
		end
		local record = recordFor(combatantId)
		if record ~= nil then
			endInspect(combatantId, record)
		end
		WeaponService.MeleeSwung:Fire(combatantId) -- (2026-11-07)
	end,
	Log = function(message: string)
		log:Error("%s", message)
	end,
})

-- (2026-10-14, GameplayNew quick melee) A swing for a combatant (players come through RequestMelee; bots or specs may
-- call it with a server-clock ClientTime). (accepted, refusal reason)
function WeaponService:SubmitMelee(combatantId: CombatantId, request: any): (boolean, string?)
	if type(combatantId) ~= "number" then
		error("WeaponService:SubmitMelee: combatantId must be a CombatantId", 2)
	end
	return melee:Submit(combatantId, playerOf(combatantId), request)
end

-- (2026-10-14, quick melee) Specs only: lands the strikes due at `time` (default now; the Heartbeat does it live).
function WeaponService:_StepMelee(time: number?): number
	assert(RunService:IsStudio(), "WeaponService:_StepMelee is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	return melee:Step(time)
end

-- (2026-10-14, quick melee) Accepted swings, strikes, hits, kills and refusals by reason (diagnostics, specs).
function WeaponService:GetMeleeStats(): Melee.Stats
	return melee:GetStats()
end

-- Bots: publish an upper-body aim (players send AimUpdate).
function WeaponService:SetAim(combatantId: CombatantId, yaw: number, pitch: number)
	if relay ~= nil then
		relay:SetAim(combatantId, yaw, pitch)
	end
end

function WeaponService:GetFireSequence(combatantId: CombatantId): number
	local record = recordFor(combatantId)
	return if record ~= nil then record.Entry.LastSeq.Fire or 0 else 0
end

-- Specs only: put a combatant's fire sequence back after injecting requests on a live player's
-- behalf, so that player's own client (which keeps counting from its last Seq) is not rejected.
function WeaponService:_SetFireSequence(combatantId: CombatantId, seq: number)
	assert(RunService:IsStudio(), "WeaponService:_SetFireSequence is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	local record = recordFor(combatantId)
	if record ~= nil then
		record.Entry.LastSeq.Fire = seq
	end
end

--[[
	Chat 24B (specs only): the round trip (seconds) used for a player's latency bound instead of
	Player:GetNetworkPing() — a playtest that delays the client's weapon messages (WeaponController
	SetLatency) passes what it simulates; nil restores the measured ping.
]]
function WeaponService:SetLatencyOverride(override: ((player: Player) -> number?)?)
	assert(RunService:IsStudio(), "WeaponService:SetLatencyOverride is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	if override ~= nil and type(override) ~= "function" then
		error("WeaponService:SetLatencyOverride: override must be a function or nil", 2)
	end
	latencyOverride = override
end

-- Chat 24B: the seconds a player's timing anchors may predate their arrival (diagnostics, specs).
function WeaponService:GetTimingAllowance(player: Player): number
	return timingAllowance(player)
end

-- Chat 24B (specs only): the last accepted Seq of a request stream ("Fire", "Action", "Dodge"; wave H:
-- "Switch", "Reload"), and a setter so an exploit spec that forges a stream can hand the real client
-- its counter back.
function WeaponService:GetSequence(combatantId: CombatantId, stream: string): number
	local record = recordFor(combatantId)
	return if record ~= nil then record.Entry.LastSeq[stream] or 0 else 0
end

function WeaponService:_SetSequence(combatantId: CombatantId, stream: string, seq: number)
	assert(RunService:IsStudio(), "WeaponService:_SetSequence is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	local record = recordFor(combatantId)
	if record ~= nil then
		record.Entry.LastSeq[stream] = seq
	end
end

-- (2026-10-10, gun inspect; specs only) Runs the Heartbeat's inspect clears now, as if at `time` (default now).
function WeaponService:_StepInspects(time: number?)
	assert(RunService:IsStudio(), "WeaponService:_StepInspects is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
	stepInspects(time or now())
end

function WeaponService:GetStats(): Stats
	local copy = table.clone(stats)
	copy.Rejected = table.clone(stats.Rejected)
	copy.SwitchRejected = table.clone(stats.SwitchRejected)
	copy.ReloadRejected = table.clone(stats.ReloadRejected)
	return copy
end

function WeaponService:ResetStats()
	stats = freshStats()
	shotBatcher:ResetStats()
end

-- Chat 25 (additive): the shot transport counters (ShotBatcher.Stats) and its switch (perf A/B runs,
-- kill switch): false sends every shot as a legacy ShotFired table.
function WeaponService:GetShotBatchStats(): ShotBatcher.Stats
	return shotBatcher:GetStats()
end

function WeaponService:SetShotBatching(enabled: boolean)
	shotBatcher:SetEnabled(enabled)
end

function WeaponService:IsShotBatching(): boolean
	return shotBatcher:IsEnabled()
end

function WeaponService:IsImplemented(weaponId: string): boolean
	return isImplemented(weaponId)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

local function onCombatantAdded(combatant: Combatant)
	ensureRecord(combatant.Id)
	equipInitial(combatant)
end

--[[
	Wave H (Chat 32): the ink backpack the puppets wear (CharacterVisualController, CharacterVisualConfig
	.Backpack). Workspace.InkBackpack is authored in the place (never synced, never edited): it is
	unanchored and may not stream to clients, so a runtime clone (anchored, non-colliding, no scripts) goes
	to ReplicatedStorage at boot, before physics moves the source. Missing source: puppets keep the tank.
]]
local function prepareBackpackTemplate()
	local config = CharacterVisualConfig.Backpack
	if ReplicatedStorage:FindFirstChild(config.Template) ~= nil then
		return
	end
	local source = Workspace:FindFirstChild(config.Source)
	if source == nil or not source:IsA("Model") then
		log:Info("no Workspace.%s: puppets keep the code-built ink tank", config.Source)
		return
	end
	local ok, result = pcall(function(): any
		return (source :: Model):Clone()
	end)
	local clone: Model? = if ok and typeof(result) == "Instance" and result:IsA("Model") then result else nil
	if clone == nil then
		log:Warn("could not clone Workspace.%s: %s", config.Source, tostring(result))
		return
	end
	for _, item in clone:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
		end
	end
	clone.Name = config.Template
	clone.Parent = ReplicatedStorage
end

function WeaponService:Init()
	prepareBackpackTemplate()
	Net.Server.SetValidator(MESSAGE_FIRE, validateFire)
	Net.Server.SetValidator(MESSAGE_ACTION, validateAction)
	Net.Server.SetValidator(MESSAGE_DODGE, validateDodge)
	Net.Server.SetValidator(MESSAGE_SWITCH, validateSwitch)
	Net.Server.SetValidator(MESSAGE_RELOAD, validateReload)
	Net.Server.SetValidator(MESSAGE_MELEE, validateMelee) -- (2026-10-14, GameplayNew quick melee)
	maid:Add(Net.Server.On(MESSAGE_FIRE, function(player: Player, payload: any)
		local combatant = CharacterService:GetCombatantByPlayer(player)
		if combatant ~= nil then
			submitFire(combatant.Id, player, payload)
		end
	end))
	maid:Add(Net.Server.On(MESSAGE_ACTION, function(player: Player, payload: any)
		local combatant = CharacterService:GetCombatantByPlayer(player)
		if combatant ~= nil then
			submitAction(combatant.Id, player, payload)
		end
	end))
	maid:Add(Net.Server.On(MESSAGE_DODGE, function(player: Player, payload: any)
		local combatant = CharacterService:GetCombatantByPlayer(player)
		if combatant ~= nil then
			submitDodgeRoll(combatant.Id, player, payload)
		end
	end))
	-- Wave H (Chat 32): the slot and reload requests.
	maid:Add(Net.Server.On(MESSAGE_SWITCH, function(player: Player, payload: any)
		local combatant = CharacterService:GetCombatantByPlayer(player)
		if combatant ~= nil then
			submitSwitch(combatant.Id, player, payload)
		end
	end))
	maid:Add(Net.Server.On(MESSAGE_RELOAD, function(player: Player, payload: any)
		local combatant = CharacterService:GetCombatantByPlayer(player)
		if combatant ~= nil then
			submitReload(combatant.Id, player, payload)
		end
	end))
	-- (2026-10-14, GameplayNew quick melee) the swing request (WeaponService/Melee)
	maid:Add(Net.Server.On(MESSAGE_MELEE, function(player: Player, payload: any)
		local combatant = CharacterService:GetCombatantByPlayer(player)
		if combatant ~= nil then
			melee:Submit(combatant.Id, player, payload)
		end
	end))

	maid:Add(CharacterService.CombatantAdded:Connect(onCombatantAdded))
	maid:Add(CharacterService.CombatantRemoving:Connect(function(combatant: Combatant)
		records[combatant.Id] = nil
		melee:Remove(combatant.Id) -- (2026-10-14, quick melee)
		if relay ~= nil then
			relay:Remove(combatant.Id)
		end
	end))
	maid:Add(CharacterService.CharacterSpawned:Connect(function(combatant: Combatant)
		onCharacterSpawned(combatant)
	end))
	maid:Add(InventoryService.LoadoutChanged:Connect(function(player: Player, loadout: any)
		reequipOutsideMatch(player, loadout)
	end))
	maid:Add(DataService.ProfileLoaded:Connect(function(player: Player)
		reequipOutsideMatch(player, nil)
	end))

	local aimRelay = AimRelay.new({
		GetCombatantByPlayer = function(player: Player): Combatant?
			return CharacterService:GetCombatantByPlayer(player)
		end,
	})
	aimRelay:Init()
	relay = aimRelay
end

function WeaponService:Start()
	-- Combatants registered before this service booted (Studio players present at boot).
	for _, combatant in CharacterService:GetCombatants() do
		if records[combatant.Id] == nil then
			onCombatantAdded(combatant)
		end
	end
	if relay ~= nil then
		relay:Start()
	end
	maid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap("WeaponService", function(dt: number)
		worldQueryAge += dt
		if worldQueryAge >= 1 and worldQuery ~= nil then
			worldQueryAge = 0
			getWorldQuery():Refresh()
		end
		for id, record in records do
			local runtime = record.Runtime
			local behaviour = runtime.Behaviour
			if behaviour ~= nil then
				if behaviour.Step ~= nil then
					local ok, problem = pcall(behaviour.Step :: any, context, runtime, dt)
					if not ok then
						log:Error("%s Step failed: %s", behaviour.Archetype, tostring(problem))
					end
				end
				-- INKWAVE blocks the kid refill while the weapon is busy (charging, rolling...).
				if behaviour.IsBusy ~= nil and behaviour.IsBusy(runtime) then
					CharacterService:MarkInkUse(id)
				end
			end
		end
		stepReloads()
		stepInspects(now()) -- (2026-10-10, gun inspect)
		melee:Step(now()) -- (2026-10-14, GameplayNew quick melee) the strikes whose wind-up is over
	end)))
end

function WeaponService:Stop()
	if relay ~= nil then
		relay:Stop()
	end
	maid:Cleanup()
end

return WeaponService
