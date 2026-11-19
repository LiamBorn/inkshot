--!strict
--[[
	WeaponController — the local weapon: equip from the server-written record attribute WeaponId,
	input -> WeaponClient prediction -> RequestWeaponFire / RequestWeaponAction, immediate visuals
	(ProjectileRenderer), fire poses, facing, recoil, firing move speed, reticle state, the AimUpdate
	sender and the AimSnapshots decoder, and remote shots (ShotFired).

	Public API (CONTRACTS §7):
		LocalShot: Signal<(ShotSpec)>
		LocalRecoil: Signal<(Recoil.Kick)>   (2026-11-11, additive; first-person polish) a local round's kick, right
		                                     after LocalShot (Shared/Weapons/Recoil; not fired for a gun without a profile)
		WeaponChanged: Signal<(WeaponId?)>
		:GetWeapon(): WeaponClient?
		:GetReticleState(): ReticleState?
		:IsBusy(): boolean
	Additive: EmptyClicked: Signal<()>, :GetPredictedInk(), :GetStats(); Chat 12: LocalImpact:
	Signal<(ImpactInfo)> — a predicted impact of a local shot, the frame it happens (FX plays the splat).
	Studio only: WeaponController.DevBridge (BindableFunction) for playtest checks from execute_luau:
		:Invoke("State")                       -> weapon, sequences, ink, reticle, stats
		:Invoke("SetLatency", seconds, jitter) -> delays outgoing weapon/aim requests (order kept) to
		                                          test prediction under latency
		:Invoke("ResetStats")

	Prediction: the local tracer, impact burst and pose happen the frame the trigger fires; the server
	answers with paint (PaintSplatBatch) and damage feedback (CombatFeedback, DamageService) later.
	Gameplay muzzle: root + WeaponConfig offsets (ShotMath) — never visual rig parts.

	Chat 12 wiring (additive, for the six archetypes' WeaponClient hooks): jump presses go to
	weapon:HandleJumpPressed (Dualies dodge roll -> MovementController:StartDodgeRoll + RequestDodgeRoll
	from TakeDodgeRequests); weapon:IsMovementLocked holds a MovementController control lock ("WeaponRoll");
	weapon:GetCameraEffects drives CameraController:SetFovKick / SetBoomModifier ("Weapon");
	weapon:IsAimHeld plays "AimStart" / "AimEnd" on the local puppet; weapon:GetLoop drives one
	AudioController loop (charge / spin / roll) and Context.PlayCue plays weapon one-shots (shot sounds
	stay FXController's, from LocalShot / ShotFired); remote ShotFired gets the shooter's relayed aim/root
	and a positional PlayCue (RemoteHelpers) and the archetype's GetRemoteActions. DevBridge adds
	"Trigger" (down | nil), "Move" (Vector3 | nil) and "Jump" for scripted playtests.

	Wave H (Chat 32): weapon slots and magazines, predicted with the server's rules (ArsenalPredictor on
	Shared/Weapons/Arsenal). The equipped weapon is the PREDICTED active slot's weapon (a throwable slot
	equips none: SubSpecialController throws it). Input: InputController SlotPressed (1 / 2 / 3, d-pad,
	touch), SlotCyclePressed (LB / RB, wheel) -> RequestSwitchSlot; ReloadPressed (R / X / touch) ->
	RequestReload. A shot spends a predicted round; an emptied magazine reloads automatically
	(Magazine.AutoReloadDelay later, also requested so the server agrees), and so does an empty magazine
	whenever the weapon is in hand and the tank holds a round (the pure child AutoReload decides); firing with
	an empty magazine clicks (EmptyClicked) and reloads. (2026-10-11, user request: "Remove the thing if you
	shoot and u stop for a second it starts auto reloading. reloading is per each gun and keeps their ammo as it
	is okay.") A part-used magazine never reloads by itself: the 2026-10-08 idle top-up (IDLE_TOP_UP 0.6 s after
	the last shot, which also refilled a part-used gun right after a switch) is gone. Each slot keeps its own
	rounds until R / pad X / touch RELOAD or it runs empty; a respawn refills them all. The switch time and a
	running reload hold the trigger.
	Trigger presses are sent BEFORE the frame's shots (server-side semi-auto needs the press first).
	Sounds (2D): WeaponSwitch, ReloadStart, ReloadEnd. The local puppet holds the predicted slot's model
	(CharacterVisualController:SetHeldWeapon).
	Additive API: SlotChanged: Signal<(slot, itemId?)>, AmmoChanged: Signal<(ammo, magSize)>,
	ReloadChanged: Signal<(reloading, endsAt?)>; :GetActiveSlot(), :GetSlotItem(slot), :GetSlots(),
	:GetAmmo() -> (ammo, magSize), :GetReserve(), :IsReloading(), :GetReloadEndsAt(), :IsSwitching(),
	:IsThrowableReady(), :SelectSlot(slot) / :SwitchSlot(slot) (the HUD's name), :CycleSlot(delta), :Reload(),
	:ReturnFromThrow().
	DevBridge "Slot" (index), "Cycle" (delta), "Reload", "Arsenal".

	Zoom (2026-10-07, the user's request; Shared/Weapons/Zoom): every frame, before the frame's shots, the weapon
	gets SetZoom(InputController:IsDown("Zoom") in Gameplay): RMB held, or a left-stick click / the touch ZOOM button
	toggled on (InputController latches those; a toggled zoom that became impossible - squid form, a splat, a
	weapon without a zoom, a throwable slot - is unlatched, so it never comes back by itself). The zoom's
	BeginZoom / EndZoom go out with the weapon's other actions. While zoomed: the zoom's FOV kick and boom ride the
	weapon's camera effects, look input slows to match the narrower FOV (CameraController:SetLookScale "Zoom"),
	the body keeps facing the aim (Framework.Zoom.FacingTime), the walk slows (GetMoveSpeed) and the puppet holds its
	aim pose (IsAimHeld). DevBridge "Zoom" (true | false | nil = real input) for scripted checks; "State" reports
	Zoomed / Zoom / ZoomSpread.

	(2026-10-08, the user's bug: shooting while getting splatted kept the gun firing in the next life) A new life
	starts with the trigger up (TriggerGate): Fire held while not alive (dead, respawning, not deployed) never pulls
	the trigger again until it is released while alive or pressed afresh while alive. "State" reports TriggerOpen.

	Gun inspect (2026-10-10, gun inspect build, stream B; reference/gun_inspect/PLAN.md §6; the rules are the pure child
	InspectGate, the numbers Shared/Config/InspectConfig): InputController.InspectPressed (V / D-pad down / the touch
	INSPECT button) starts it when InspectGate allows it: a live match in the Gameplay context, the map not held, alive
	and able to fire (MovementController:CanFire), a gun with a model in hand (never the grenade slot), not firing,
	charging, zoomed, switching, reloading or aiming the grenade. A press while it plays restarts it (at most every
	InspectConfig.RestartSpacing). It plays the local puppet's CharacterVisualController "Inspect" { Elapsed = 0 }
	(stream A), pushes the camera in (CameraController:SetBoomModifier / SetFovKick under InspectConfig.Camera.Key until
	Beats.Return), keeps the body facing the aim, plays two soft local handling clicks (Beats.Flip, Beats.Settle) and
	queues BeginInspect (WeaponClient:QueueInspectAction; the server publishes InspectEndsAt for the other clients).
	Every frame, after TriggerGate.Step, the rules are checked again and Duration ends it. Fire and Zoom presses end it
	with Snap (the shot / zoom still happens that frame; nothing is consumed); a reload start, a slot change, the grenade,
	a ready special, a form change, the map or a menu end it with a blend; a splat, a locked phase or a respawn snap.
	A cut-short inspect plays "InspectEnd" { Snap } and queues EndInspect. (The idle magazine top-up that waited for it
	is gone since 2026-10-11.)
	Additive API: InspectChanged: Signal<(active)> (true on every start and restart, false once when it ends) and
	:IsInspecting(). DevBridge "Inspect": "Start" (a press) | "Cancel" (b = true snaps) | "State" | { HoldAt = t }
	(starts one if needed and freezes the local pose t s in, for captures; {} releases); "State" reports Inspecting.
	(2026-11-10, weapon inspect build; reference/weapon_inspect/PLAN.md; numbers InspectConfig.Showcase, the motion
	Shared/Characters/InspectShow) The SHOWCASE inspect (InspectConfig Style "Showcase"; "Classic" = everything above,
	unchanged): the gun's preset gives the length (4.2 - 5.4 s). This controller keeps its clock (inspectShow.Elapsed)
	and pins the local puppet to it every frame ("Inspect" { Elapsed, Preset, Weapon, Hold = true, Sway, SwayT }).
	While it plays, a short TAP of the key restarts it (decided as the key comes up; the first-person rig glides to the
	start) and HOLDING the key (Hold.After, from the first side on) eases the clock to a stop until the key comes up, at
	most Hold.Max: HoldInspect / ResumeInspect tell the server (it publishes InspectHoldAt for the other clients).
	Taking damage ends it with a blend ("Hit"). The camera only narrows (Showcase.FovKick, no boom) and the screen's
	edges darken (the child InspectVignette); both ease back with the gun. InspectRefused: Signal<(cause)> fires when a
	press starts nothing because a rule blocks it (never for the restart spacing): the HUD's Inspect pill shakes.
	DevBridge "Inspect" adds "KeyDown" / "KeyUp" (the key itself, for the tap and the hold) and "KeyReal" (back to the
	real key); "State" reports Show { Style, Preset, Elapsed, Rate, Holding, Sway, Vignette }.
	(2026-11-11, the user: "build the Weapon Inspect for players that are in 3rd person also"; the pure child
	InspectThird, numbers InspectConfig.Showcase.Third; reference/weapon_inspect/build/third/CHANGES.md) A player in the
	3RD PERSON match view sees their own Showcase inspect: while they stand still the puppet turns round to the camera
	("Inspect" { Face }, PuppetAnimator) and the camera comes in close on the gun (CameraController:SetBoomModifier /
	SetCloseUp under "InspectThird"); both go back from the Return beat, when the player moves, and with the inspect.
	Nothing is sent to the server for it. DevBridge "Inspect" "State" reports Third { Enabled, Engaged, Moving, Face,
	Camera, Tight, Room }; { Third = { ... } } tunes its numbers in Studio ({ Third = false } = the config's again).
	(2026-11-12, seen live) It needs room behind the player (CameraController:GetCloseUpRoom against Third.MinRoom /
	LetGoRoom): with a wall or a crate close behind it does not engage, and it lets go when the room is lost.
	Admin powers (2026-10-14, admin dashboard; reference/admin_dashboard/PLAN.md §5.2 N1 / N2 / N11; the pure child
	AdminTuning reads the LocalPlayer attributes AdminInfInk / AdminFireRate): with AdminInfInk the predicted ink is full
	and spends nothing, magazines stay loaded and no reload is predicted (ArsenalPredictor SetInfinite / KeepFull);
	AdminFireRate rebuilds the weapon with its cadence / rate (AdminTuning.applyFireRate); every combatant record's
	AdminBlast (WeaponService.AdminBlast, the Explosive power) plays the Ink RPG's fireball + "RocketBoom" there.
	(2026-10-14, GameplayNew quick melee; reference/gameplay_new_live/melee/CHANGES.md; rules Shared/Weapons/MeleeMath,
	numbers Shared/Config/MeleeConfig) InputController.MeleePressed (when it exists: F / R3 / touch MELEE) and
	:TryMelee() swing the gun butt: MeleeMath.gate (kid form, alive, Gameplay context, no Map / lock / grenade aim /
	charge, 0.9 s cooldown) -> RequestMelee { Seq, ClientTime, Direction }, the local puppet's "Melee" (first and third
	person), the body faces the aim, no shot for Motion.HoldsTrigger; WindUp (0.25 s) later the predicted strike plays
	the team-ink smack (ProjectileRenderer PlayInkSplat / PlayInkGlobs) on the nearest enemy in the cone, a wall or the
	air. The server (WeaponService/Melee) decides the hit; CombatFeedback is the hit marker. Additive API:
	MeleeChanged: Signal<(true)> (every swing start), :TryMelee(): boolean, :GetMeleeCooldown(): (remaining, total).
	DevBridge "Melee" ("Swing" presses it). Rollback: MeleeConfig's attribute Enabled = false.
	Owner: Chat 07 (wave H slots / magazines: Chat 32).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig) -- (2026-10-10, gun inspect)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow) -- (2026-11-10, weapon inspect build)
local MeleeConfig = require(ReplicatedStorage.Shared.Config.MeleeConfig) -- (2026-10-14, GameplayNew quick melee)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local AimCodec = require(ReplicatedStorage.Shared.Weapons.AimCodec)
local ArchetypeRegistry = require(ReplicatedStorage.Shared.Weapons.ArchetypeRegistry)
local Arsenal = require(ReplicatedStorage.Shared.Weapons.Arsenal)
local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)
local MeleeMath = require(ReplicatedStorage.Shared.Weapons.MeleeMath) -- (2026-10-14, GameplayNew quick melee)
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local Magazine = require(ReplicatedStorage.Shared.Weapons.Magazine)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)
local WeaponTuning = require(ReplicatedStorage.Shared.Weapons.WeaponTuning) -- (2026-10-13) passive effects
local ShotCodec = require(ReplicatedStorage.Shared.Weapons.ShotCodec)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponClient = require(ReplicatedStorage.Shared.Weapons.WeaponClient)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local AudioController = require(script.Parent.AudioController)
local CameraController = require(script.Parent.CameraController)
local CharacterController = require(script.Parent.CharacterController)
local CharacterVisualController = require(script.Parent.CharacterVisualController)
local InputController = require(script.Parent.InputController)
local MovementController = require(script.Parent.MovementController)
local ProjectileRenderer = require(script.Parent.Parent.Rendering.ProjectileRenderer)
local PaintRenderer = require(script.Parent.Parent.Rendering.PaintRenderer)
local ArsenalPredictor = require(script.ArsenalPredictor)
local AutoReload = require(script.AutoReload) -- (2026-10-11, no idle reload)
local InkPredictor = require(script.InkPredictor)
local InspectGate = require(script.InspectGate) -- (2026-10-10, gun inspect)
local InspectVignette = require(script.InspectVignette) -- (2026-11-10, weapon inspect build)
local InspectThird = require(script.InspectThird) -- (2026-11-11, weapon inspect in third person)
local TriggerGate = require(script.TriggerGate)
local AdminTuning = require(script.AdminTuning) -- (2026-10-14, admin dashboard) AdminInfInk / AdminFireRate / AdminBlast

type ShotSpec = Combat.ShotSpec
type ReticleState = Combat.ReticleState
type Weapon = WeaponClient.Weapon

export type Stats = {
	Shots: number,
	FireRequests: number,
	ActionRequests: number,
	DodgeRequests: number,
	RemoteShots: number,
	AimSent: number,
	AimSnapshots: number,
	EmptyClicks: number,
	-- Wave H (Chat 32)
	SwitchRequests: number,
	ReloadRequests: number,
	Reconciled: number,
}

local FRAMEWORK = WeaponData.Framework
local AIM = FRAMEWORK.Aim
local ATTRIBUTES = Keys.CombatantAttributes
local RENDER_STEP_NAME = "InkwaveWeapon"
local MESSAGE_FIRE = "RequestWeaponFire"
local MESSAGE_ACTION = "RequestWeaponAction"
local MESSAGE_DODGE = "RequestDodgeRoll"
local MESSAGE_AIM = "AimUpdate"
local MESSAGE_SWITCH = "RequestSwitchSlot"
local MESSAGE_RELOAD = "RequestReload"
local MESSAGE_MELEE = "RequestMelee" -- (2026-10-14, GameplayNew quick melee)
-- Wave H: the reload sound's pitch follows the gun (a quick pistol reload sounds higher than a sniper's).
local RELOAD_PITCH_TIME = 1.5 -- seconds of reload that play at pitch 1
local RELOAD_PITCH_MIN = 0.8
local RELOAD_PITCH_MAX = 1.25
-- (2026-10-11, user request) the automatic reload of an EMPTY magazine and its retry spacing (was AUTO_RELOAD_RETRY
-- 0.5) are the pure child AutoReload; the 2026-10-08 idle top-up of a part-used magazine (IDLE_TOP_UP) is gone
local MAX_DECODED_AIMS = 200
local DEFAULT_INK_COLOR = Color3.fromRGB(255, 255, 255)
local MOVEMENT_LOCK_REASON = "WeaponRoll"
local CAMERA_KEY = "Weapon"
local LOOK_KEY = "Zoom" -- (2026-10-07) CameraController:SetLookScale while zoomed
local ZOOM = FRAMEWORK.Zoom
local REMOTE_AIM_STALE = 1.5 -- seconds before a remote aim is ignored by remote visuals
-- (2026-10-10, gun inspect) the camera push-in (keyed CameraController modifiers), the body facing the aim while
-- inspecting (every inspecting frame faces it this long, like the zoom; false keeps the movement's own facing), the soft
-- handling clicks (existing weapon cues, played 2D: only the local player hears them, x InspectConfig.Sounds.Volume),
-- how far short of Duration a DevBridge HoldAt stops, and the folder of the held guns' models
local INSPECT_CAMERA = InspectConfig.Camera
local INSPECT_THIRD_KEY = "InspectThird" -- (2026-11-11) the third-person close-up's camera key (boom, framing)
local INSPECT_FACES_AIM = true
local INSPECT_FACING_TIME = ZOOM.FacingTime
local INSPECT_CLICKS: { [string]: string } = { Flip = "WeaponSwitch", Settle = "ReloadEnd" }
local INSPECT_HOLD_MARGIN = 0.01
local WEAPON_MODELS_FOLDER = "WeaponModels"

local log = Log.new("WeaponController")
local localPlayer = Players.LocalPlayer

local WeaponController = {
	Name = "WeaponController",
	Dependencies = {
		"InputController",
		"CameraController",
		"CharacterController",
		"MovementController",
		"CharacterVisualController",
		"ProjectileRenderer",
		"AudioController", -- Chat 12: weapon loops and one-shots (a leaf: no cycle with FXController)
		"PaintRenderer", -- Chat 37: the local player's predicted ink
	},

	LocalShot = Signal.new() :: Signal.Signal<ShotSpec>,
	LocalRecoil = Signal.new() :: Signal.Signal<any>, -- (2026-11-11, first-person polish) the round's Recoil.Kick
	WeaponChanged = Signal.new() :: Signal.Signal<string?>,
	EmptyClicked = Signal.new() :: Signal.Signal<()>,
	-- Chat 12 (Chat 19 request): a predicted world/body impact of a local shot, the frame it happens.
	LocalImpact = Signal.new() :: Signal.Signal<Combat.ImpactInfo>,
	-- Wave H (Chat 32): the predicted active slot (item id, nil = an empty slot), the active magazine
	-- (ammo, size; size 0 = no magazine) and the reload state (reloading, server-time end).
	SlotChanged = Signal.new() :: Signal.Signal<number, string?>,
	AmmoChanged = Signal.new() :: Signal.Signal<number, number>,
	ReloadChanged = Signal.new() :: Signal.Signal<boolean, number?>,
	-- (2026-10-10, gun inspect) the local gun inspect: true on every start and restart (the HUD bumps its key cap), false
	-- once when it ends (played out or cut short)
	InspectChanged = Signal.new() :: Signal.Signal<boolean>,
	-- (2026-11-10, weapon inspect build) an Inspect press that starts nothing because a rule blocks it (the blocker's
	-- name, an InspectGate.Cause); never for the restart spacing. The HUD's Inspect pill shakes
	InspectRefused = Signal.new() :: Signal.Signal<string>,
	-- (2026-10-14, GameplayNew quick melee) fires (true) on every swing start: the HUD's F cap (:GetMeleeCooldown)
	MeleeChanged = Signal.new() :: Signal.Signal<boolean>,
}

local maid = Maid.new()
local weapon: Weapon? = nil
local weaponId: string? = nil
local weaponPassives = "" -- (2026-10-13) the passives the weapon in hand was built with (WeaponTuning.encode)
local fireSeq = 0
local actionSeq = 0
local dodgeSeq = 0
local ink = InkPredictor.new()
local query: WorldQuery.Query? = nil
local stats: Stats = {
	Shots = 0,
	FireRequests = 0,
	ActionRequests = 0,
	DodgeRequests = 0,
	RemoteShots = 0,
	AimSent = 0,
	AimSnapshots = 0,
	EmptyClicks = 0,
	SwitchRequests = 0,
	ReloadRequests = 0,
	Reconciled = 0,
}

-- Wave H (Chat 32): slots and magazines (prediction + what the signals last announced).
local arsenal = ArsenalPredictor.new()
-- (2026-10-14, admin dashboard N1) the AdminInfInk power: magazines stay loaded, no reload is predicted
arsenal:SetInfinite(function(): boolean
	return AdminTuning.infiniteInk(localPlayer)
end)
local switchSeq = 0
local reloadSeq = 0
local pendingAutoReload: number? = nil -- server time an emptied magazine starts reloading
local lastAutoReloadTry = -math.huge
local returnSlot: number? = nil -- the slot a utility throw goes back to
local announcedSlot: number? = nil
local announcedItem: string? = nil
local announcedAmmo: number? = nil
local announcedMag: number? = nil
local announcedReload: boolean? = nil
local heldItem: string? = nil
local heldSkin: string? = nil

-- Chat 12 presentation state (applied only on change).
local movementLocked = false
local cameraFov: number? = nil
local cameraBoom: number? = nil
local aimHeld = false
local zoomLook: number? = nil -- (2026-10-07) the look scale applied while zoomed
local holdArchetype: string? = nil -- (Chat 28) the archetype whose hold pose ("Roll" / "Spin") is on
local loopCue: string? = nil
local loopHandle: AudioController.LoopHandle? = nil
-- Latest relayed aim of other combatants (AimSnapshots), for remote visuals.
local remoteAims: { [number]: { Yaw: number, Pitch: number, Time: number } } = {}
-- Studio DevBridge overrides for scripted playtests (nil = real input).
local triggerOverride: boolean? = nil
local moveOverride: Vector3? = nil
local zoomOverride: boolean? = nil -- (2026-10-07) DevBridge "Zoom"
-- (2026-10-08) Fire held while not alive stays out of the next life (TriggerGate)
local triggerGate = TriggerGate.new()
-- (2026-10-10, gun inspect) the inspect's rules and clock, whether its camera push-in is set, and the DevBridge
-- "Inspect" { HoldAt } freeze (seconds into the motion; nil = playing)
local inspectGate = InspectGate.new()
local inspectCamera = 0 -- (2026-10-10, smoother) the push-in's amount 0..1 (was on/off)
local inspectCameraClock: number? = nil -- the time of its last ease step
local inspectHoldAt: number? = nil
local inspectPoseWarned = false
-- (2026-11-10, weapon inspect build) the Showcase inspect (InspectShow presets): its own clock and the key's state
local inspectShow = {
	Preset = nil :: string?, -- the playing inspect's preset (nil: the Classic motion, or nothing plays)
	Camera = false, -- the push-in on screen (or easing out) is a Showcase inspect's
	CameraOut = nil :: number?, -- seconds a cut-short one's push-in takes to ease out (nil: Camera.EaseOut)
	Elapsed = 0, -- its clock, seconds in (holding the key slows it to a stop)
	Rate = 1, -- 0..1 how fast that clock runs
	Holding = false, -- the key holds it still
	HoldBegan = 0, -- when this hold began (Hold.Max)
	PressAt = nil :: number?, -- when the key went down while it plays: a tap or a hold, decided later
	Starter = false, -- that press is the one that started this inspect (letting it go restarts nothing)
	Sway = 0, -- 0..1 the hold's sway
	SwayT = 0, -- its clock
	HP = nil :: number?, -- the last HP seen (a drop ends the inspect)
	KeyOverride = nil :: boolean?, -- the DevBridge's key (nil: the real one)
	Pose = {} :: { [string]: any }, -- the puppet action's data, re-used every frame
}
-- (2026-11-11, weapon inspect in third person; the child InspectThird) the inspecting player's own 3RD PERSON view: its
-- rules' state and input, the close-up amount the camera has now, and Studio's tuning numbers (DevBridge { Third })
local inspectThird = InspectThird.new()
local inspectThirdInput: InspectThird.Input = { Dt = 0, Active = false, Held = false, Third = 0, Speed = 0, AimYaw = 0, Out = nil }
local inspectThirdCamera = 0
local inspectThirdNumbers: { [string]: any }? = nil
-- (2026-10-14, GameplayNew quick melee) the swing: its sequence, the last start (server time), when its strike is due
-- (nil = none pending), until when the trigger stays up, counters for the DevBridge and the last refusal
local melee = {
	Seq = 0,
	LastStart = -math.huge,
	StrikeAt = nil :: number?,
	HoldUntil = -math.huge,
	Swings = 0,
	Strikes = 0,
	Hits = 0,
	LastRefusal = nil :: string?,
	LastHitId = nil :: number?,
}

-- Hostile hurtboxes for predicted hits, rebuilt at most once per frame.
local targetsFrame = -1
local frameIndex = 0
local targetsCache: { WeaponClient.HitTarget } = {}

-- Aim sender state.
local aimElapsed = 0
local aimLastSent = -math.huge
local aimLastYaw = 0
local aimLastPitch = 0

-- Studio-only simulated latency for outgoing weapon/aim messages.
local simulatedLatency = 0
local simulatedJitter = 0
local latencyRandom = Random.new(7)
local lastScheduledSend = 0

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function getQuery(): WorldQuery.Query
	local current = query
	if current == nil then
		local created = WorldQuery.new()
		query = created
		return created
	end
	return current
end

local function send(name: string, payload: any)
	if simulatedLatency <= 0 and simulatedJitter <= 0 then
		Net.Client.Fire(name, payload)
		return
	end
	-- A reliable channel never reorders: keep the send order under jitter.
	local clock = os.clock()
	local due = math.max(lastScheduledSend, clock + simulatedLatency + latencyRandom:NextNumber() * simulatedJitter)
	lastScheduledSend = due
	task.delay(due - clock, function()
		Net.Client.Fire(name, payload)
	end)
end

local function ownerColor(ownerId: any): Color3
	if type(ownerId) ~= "number" or ownerId <= 0 then
		return DEFAULT_INK_COLOR
	end
	local owners = ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	local value = if owners ~= nil then owners:FindFirstChild(tostring(ownerId)) else nil
	if value ~= nil and value:IsA("Color3Value") then
		return value.Value
	end
	return DEFAULT_INK_COLOR
end

local function recordOf(combatantId: number): Instance?
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	return if folder ~= nil then folder:FindFirstChild(tostring(combatantId)) else nil
end

local function localOwnerId(): number?
	local value = CharacterController:GetRecordAttribute(ATTRIBUTES.PaintOwnerId)
	return if type(value) == "number" then value else nil
end

-- Wave H (Chat 32): starts a predicted reload of the active magazine at `start` and requests it (defined
-- with the slot code below).
local startReload: (start: number, auto: boolean) -> boolean

local function collectTargets(): { WeaponClient.HitTarget }
	if targetsFrame == frameIndex then
		return targetsCache
	end
	targetsFrame = frameIndex
	local targets: { WeaponClient.HitTarget } = {}
	targetsCache = targets
	local myOwner = localOwnerId()
	local myId = CharacterController:GetCombatantId()
	local function consider(model: Instance)
		if not model:IsA("Model") then
			return
		end
		local id = model:GetAttribute(Keys.CharacterAttributes.CombatantId)
		if type(id) ~= "number" or id == myId then
			return
		end
		local record = recordOf(id)
		if record == nil or record:GetAttribute(ATTRIBUTES.Alive) == false then
			return
		end
		local owner = record:GetAttribute(ATTRIBUTES.PaintOwnerId)
		if myOwner ~= nil and owner == myOwner then
			return -- friendly
		end
		local root = model:FindFirstChild("HumanoidRootPart")
		if root == nil or not root:IsA("BasePart") then
			return
		end
		local stateId = record:GetAttribute(ATTRIBUTES.State)
		local squid = CharacterState.IsValidId(stateId) and CharacterState.GetInfo(stateId :: number).Form == "Squid"
		table.insert(targets, {
			CombatantId = id,
			Feet = ShotMath.GetFeet(root.Position),
			Height = Hurtbox.GetHeight(squid),
		})
	end
	for _, player in Players:GetPlayers() do
		if player ~= localPlayer and player.Character ~= nil then
			consider(player.Character :: Model)
		end
	end
	local bots = Workspace:FindFirstChild(Keys.Instances.BotCharacters)
	if bots ~= nil then
		for _, model in bots:GetChildren() do
			consider(model)
		end
	end
	return targets
end

local function getAimSolution(): WeaponClient.AimSolution?
	local root = CharacterController:GetRootPart()
	if root == nil then
		return nil
	end
	local chest = ShotMath.GetChest(ShotMath.GetFeet(root.Position))
	local forward = CameraController:GetAimRay().Direction.Unit
	local aimPoint = CameraController:GetAimPoint(FRAMEWORK.AimPointDistance)
	local muzzle = ShotMath.GetMuzzle(chest, forward)
	local origin = muzzle
	if getQuery():IsBlocked(chest, muzzle) then
		origin = ShotMath.GetFallbackOrigin(chest, forward)
	end
	return {
		Origin = origin,
		Direction = ShotMath.Converge(origin, aimPoint, forward),
		AimPoint = aimPoint,
	}
end

-- World-space horizontal move input (magnitude 0..1), camera relative like MovementController.
local function moveInput(): Vector3
	local override = moveOverride
	if override ~= nil then
		return override
	end
	local ok, value = pcall(InputController.GetMoveVector, InputController)
	local input = if ok and typeof(value) == "Vector2" then value :: Vector2 else Vector2.zero
	if input.Magnitude < 1e-3 then
		return Vector3.zero
	end
	local look = CameraController:GetCamera().CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 1e-3 then
		return Vector3.zero
	end
	forward = forward.Unit
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local move = right * input.X + forward * input.Y
	return if move.Magnitude > 1 then move.Unit else move
end

------------------------------------------------------------------------------------------------
-- (Chat 37) The local player's predicted ink. A local shot's predicted round already flies the server's
-- integrator; where it hits the world (and where its trail drips fall) the ink is drawn the same frame
-- (PaintRenderer:PredictSplat, visual only, reconciled with the confirmed records) instead of after a round
-- trip, a paint batch and the renderer's queue. The paint numbers are the weapon's (the server's ImpactPaint /
-- TrailPaint), radii at the middle of the server's jitter range. Shooters: the impact splat; Blasters (the Ink
-- RPG): the impact splat and the burst's ground splat; Chargers (the Ink Sniper): the beam's line and end splats.
------------------------------------------------------------------------------------------------

local predictInk = true -- Studio DevBridge "PredictInk" switches it for A/B measurements
-- Trail drips are not predicted: a long AK round drops ~20 of them, and drawing every one twice (prediction +
-- confirmation) doubled the local player's paint work and starved the renderer's queue (measured: 1278
-- predictions for 35 shots, queue 3000 jobs). Their confirmed records near the camera are urgent anyway.
local PREDICT_TRAIL_DRIPS = false

local function meanJitter(low: any, high: any): number
	local a = if type(low) == "number" then low else 1
	local b = if type(high) == "number" then high else a
	return (a + b) / 2
end

local function predictImpactPaint(paint: { [string]: any }, impact: Combat.ImpactInfo, direction: Vector3?)
	if impact.HitCombatantId ~= nil or type(paint.ImpactRadius) ~= "number" then
		return -- a round that meets a body paints nothing
	end
	PaintRenderer:PredictSplat({
		Position = impact.Position + impact.Normal * FRAMEWORK.ImpactNormalOffset,
		Radius = paint.ImpactRadius * meanJitter(paint.ImpactJitterMin, paint.ImpactJitterMax),
		Normal = impact.Normal,
		Direction = direction,
		Stretch = if type(paint.ImpactStretch) == "number" then paint.ImpactStretch else 0,
	})
end

local function predictTrailPaint(paint: { [string]: any }, position: Vector3)
	if type(paint.TrailRadius) ~= "number" then
		return
	end
	-- the server's drip: straight down TrailProbeDistance, pushed out of the surface it meets
	local hit = getQuery():Cast(position, Vector3.new(0, -FRAMEWORK.TrailProbeDistance, 0))
	if hit == nil then
		return
	end
	PaintRenderer:PredictSplat({
		Position = hit.Position + hit.Normal * FRAMEWORK.ImpactNormalOffset,
		Radius = paint.TrailRadius * meanJitter(paint.TrailJitterMin, paint.TrailJitterMax),
		Normal = hit.Normal,
	})
end

-- The server's ServerKit.PaintBelow: a splat on the ground found within `probe` studs below `position`.
local function predictPaintBelow(position: Vector3, radius: number, probe: number, direction: Vector3?, stretch: number?)
	local hit = getQuery():Cast(position, Vector3.new(0, -probe, 0))
	if hit == nil then
		return
	end
	PaintRenderer:PredictSplat({
		Position = hit.Position + hit.Normal * FRAMEWORK.ImpactNormalOffset,
		Radius = radius,
		Normal = hit.Normal,
		Direction = direction,
		Stretch = stretch or 0,
	})
end

-- A blaster shell's burst (impact, body hit or mid-air end of life): the ground paint below it.
local function predictBurstPaint(blaster: { [string]: any }?, center: Vector3)
	if blaster == nil or type(blaster.BurstPaintRadius) ~= "number" then
		return
	end
	local lift = if type(blaster.BurstPaintLift) == "number" then blaster.BurstPaintLift else 0
	local probe = (if type(blaster.BurstPaintProbe) == "number" then blaster.BurstPaintProbe else 0) + lift
	predictPaintBelow(center + Vector3.yAxis * lift, blaster.BurstPaintRadius, probe)
end

-- A charger beam (the server's Charger.Resolve): line splats below the beam every LinePaintEvery studs up to the
-- first body or wall, and an end splat on the wall / floor it met. The beam end uses the hurtboxes the client
-- knows (a body the server hits elsewhere leaves a prediction that is repainted after the timeout).
local function predictChargerPaint(current: Weapon, shot: ShotSpec)
	local definition = current.Definition
	if (definition :: any).Charger == nil or shot.Direction.Magnitude < 1e-6 then
		return
	end
	local params = ChargerRules.Params(definition)
	local charge = math.clamp(shot.Charge or 0, params.MinCharge, 1)
	local direction = shot.Direction.Unit
	local range = ChargerRules.Range(definition, charge)
	local worldHit = getQuery():Cast(shot.Origin, direction * range)
	local length = if worldHit ~= nil then range * worldHit.Fraction else range
	local bodyFirst = false
	local targets = current.Context.GetHitTargets
	if targets ~= nil then
		local radius = ChargerRules.HitRadius(definition)
		local finish = shot.Origin + direction * length
		for _, target in targets() do
			local fraction = Hurtbox.TestSegment(shot.Origin, finish, target.Feet, target.Height, radius)
			if fraction ~= nil and fraction <= 1 then
				length = fraction * length
				finish = shot.Origin + direction * length
				bodyFirst = true
			end
		end
	end
	local lineRadius = params.LinePaintRadius * (0.8 + 0.4 * charge)
	for _, distance in ChargerRules.LinePoints(definition, length) do
		predictPaintBelow(shot.Origin + direction * distance, lineRadius, params.LinePaintProbe, direction, params.LinePaintStretch)
	end
	if worldHit ~= nil and not bodyFirst then
		PaintRenderer:PredictSplat({
			Position = worldHit.Position + worldHit.Normal * FRAMEWORK.ImpactNormalOffset,
			Radius = params.EndSplatRadius * (0.6 + 0.4 * charge),
			Normal = worldHit.Normal,
			Direction = direction,
			Stretch = params.EndSplatStretch,
		})
	end
end

-- The context's renderer: ProjectileRenderer, with the predicted ink hooked into local Shooter rounds and
-- Blaster shells (impact splat + burst).
local predictingRenderer: any = setmetatable({}, {
	__index = function(proxy: any, key: any): any
		local value = (ProjectileRenderer :: any)[key]
		if type(value) == "function" then
			local bound = function(_self: any, ...: any): ...any
				return value(ProjectileRenderer, ...)
			end
			rawset(proxy, key, bound)
			return bound
		end
		return value
	end,
})
predictingRenderer.Spawn = function(_self: any, kind: string, origin: Vector3, velocity: Vector3, data: { [string]: any }?): number
	local current = weapon
	local definition = if current ~= nil then current.Definition else nil
	local paint = if definition ~= nil then (definition :: any).Paint else nil
	if
		predictInk
		and kind == "Shot"
		and data ~= nil
		and data.Predicted == true
		and paint ~= nil
		and definition ~= nil
		and definition.Archetype == "Shooter"
	then
		local options = table.clone(data)
		local onImpact = options.OnImpact
		options.OnImpact = function(info: Combat.ImpactInfo, direction: Vector3?)
			if type(onImpact) == "function" then
				onImpact(info, direction)
			end
			predictImpactPaint(paint, info, direction)
		end
		if PREDICT_TRAIL_DRIPS and type(paint.TrailEvery) == "number" then
			options.TrailEvery = paint.TrailEvery
			options.TrailFirst = paint.TrailFirst
			options.OnTrail = function(position: Vector3, _direction: Vector3)
				predictTrailPaint(paint, position)
			end
		end
		return ProjectileRenderer:Spawn(kind, origin, velocity, options)
	end
	if predictInk and data ~= nil and data.Predicted == true and definition ~= nil and definition.Archetype == "Blaster" then
		local blaster = (definition :: any).Blaster
		local options = table.clone(data)
		local onImpact = options.OnImpact
		local onExpire = options.OnExpire
		options.OnImpact = function(info: Combat.ImpactInfo, direction: Vector3?)
			if type(onImpact) == "function" then
				onImpact(info, direction)
			end
			if paint ~= nil then
				predictImpactPaint(paint, info, direction) -- a wall / floor hit's impact splat (none on a body)
			end
			predictBurstPaint(blaster, info.Position)
		end
		options.OnExpire = function(position: Vector3)
			if type(onExpire) == "function" then
				onExpire(position)
			end
			predictBurstPaint(blaster, position)
		end
		return ProjectileRenderer:Spawn(kind, origin, velocity, options)
	end
	return ProjectileRenderer:Spawn(kind, origin, velocity, data)
end

local context: WeaponClient.Context = {
	Now = now,
	GetCombatantId = function(): number?
		return CharacterController:GetCombatantId()
	end,
	NextSeq = function(): number
		fireSeq += 1
		return fireSeq
	end,
	NextActionSeq = function(): number
		actionSeq += 1
		return actionSeq
	end,
	GetState = function(): number
		return MovementController:GetState()
	end,
	IsMovementReady = function(): boolean
		return MovementController:CanFire()
	end,
	GetInk = function(): number
		-- (2026-10-14, admin dashboard N1) AdminInfInk: the tank reads full
		return AdminTuning.ink(ink:Get(localPlayer:GetNetworkPing()), localPlayer)
	end,
	SpendInk = function(amount: number)
		if AdminTuning.infiniteInk(localPlayer) then
			return -- (2026-10-14, admin dashboard N1) AdminInfInk: the server takes nothing either
		end
		ink:Spend(amount)
	end,
	IsControlsLocked = function(): boolean
		return InputController:IsControlsLocked() or InputController:GetContext() ~= "Gameplay"
	end,
	GetAimSolution = getAimSolution,
	GetCrosshairTarget = function(): number?
		return CameraController:GetCrosshairTarget()
	end,
	GetInkColor = function(): Color3
		return ownerColor(localOwnerId())
	end,
	GetHitTargets = collectTargets,
	Renderer = predictingRenderer,
	OnEmptyClick = function()
		stats.EmptyClicks += 1
		WeaponController.EmptyClicked:Fire()
		-- Wave H: firing with an empty magazine reloads it (when the tank holds a round).
		local state = arsenal:Get()
		if state ~= nil and Arsenal.UsesMagazine(state) and Arsenal.GetAmmo(state) < 1 then
			startReload(now(), true)
		end
	end,
	GetFeet = function(): Vector3?
		local root = CharacterController:GetRootPart()
		return if root ~= nil then ShotMath.GetFeet(root.Position) else nil
	end,
	GetMoveInput = moveInput,
	NextDodgeSeq = function(): number
		dodgeSeq += 1
		return dodgeSeq
	end,
	StartDodgeRoll = function(direction: Vector3, distance: number, duration: number): boolean
		return MovementController:StartDodgeRoll(direction, distance, duration)
	end,
	PlayCue = function(cue: string, position: Vector3?)
		pcall(AudioController.Play, AudioController, cue, position)
	end,
	OnLocalImpact = function(impact: Combat.ImpactInfo)
		WeaponController.LocalImpact:Fire(impact)
		-- a predicted hit on a combatant: an enemy's team outline fills solid red at once
		if impact.HitCombatantId ~= nil then
			CharacterVisualController:FlashHit(impact.HitCombatantId)
		end
	end,
	-- Wave H (Chat 32): the predicted active magazine.
	GetAmmo = function(): number?
		local state = arsenal:Get()
		local slot = if state ~= nil then Arsenal.GetSlot(state) else nil
		return if slot ~= nil and slot.Magazine ~= nil then slot.Ammo else nil
	end,
	SpendRound = function(): boolean
		return arsenal:SpendRound()
	end,
	IsWeaponReady = function(): boolean
		local state = arsenal:Get()
		return state == nil or (Arsenal.IsReady(state, now()))
	end,
}

------------------------------------------------------------------------------------------------
-- Equip
------------------------------------------------------------------------------------------------

-- Chat 12: movement lock, camera effects and the held aim pose, applied only when they change.
local function applyPresentation(current: Weapon?)
	local locked = current ~= nil and current:IsMovementLocked()
	if locked ~= movementLocked then
		movementLocked = locked
		MovementController:SetControlLocked(locked, MOVEMENT_LOCK_REASON)
	end
	local fov: number?, boom: number? = nil, nil
	-- (2026-10-15, InkShot Settings; reference/settings_inkshot/build/zoom) Aiming FOV Scale x the zoom's FOV kick and
	-- Aiming Sensitivity x the zoomed look speed, read every frame so the panel applies live (the child AimSettings; its
	-- attribute AimSettingsEnabled = false restores today's zoom). Required here: this chunk is at Luau's register limit.
	local AimSettings = require(script.AimSettings)
	local aimSensitivity, aimFovScale = AimSettings.Current()
	if current ~= nil then
		fov, boom = current:GetCameraEffects(aimFovScale)
	end
	if fov ~= cameraFov then
		cameraFov = fov
		CameraController:SetFovKick(CAMERA_KEY, fov)
	end
	if boom ~= cameraBoom then
		cameraBoom = boom
		CameraController:SetBoomModifier(CAMERA_KEY, boom)
	end
	-- (2026-10-07) zoomed: look input slows to match the zoom's narrower FOV
	local look: number? = nil
	local zoomParams = if current ~= nil and current:IsZoomed() then current:GetZoomParams() else nil
	if zoomParams ~= nil then
		-- (2026-10-15) matched to the kick the camera really uses, then x the player's Aiming Sensitivity
		local matched = CameraController:GetZoomLookScale(AimSettings.ScaleKick(zoomParams.FovKick, aimFovScale))
		look = AimSettings.LookScale(matched, aimSensitivity)
	end
	if look ~= zoomLook then
		zoomLook = look
		CameraController:SetLookScale(LOOK_KEY, look)
	end
	local held = current ~= nil and current:IsAimHeld()
	if held ~= aimHeld then
		aimHeld = held
		local id = CharacterController:GetCombatantId()
		if id ~= nil then
			CharacterVisualController:PlayAction(id, if held then "AimStart" else "AimEnd")
			-- (Chat 28) archetype holds: the roller push lean, the splatling brace
			local archetype = if current ~= nil then current.Definition.Archetype else holdArchetype
			if archetype == "Roller" then
				CharacterVisualController:PlayAction(id, "Roll", { Active = held })
			elseif archetype == "Splatling" then
				CharacterVisualController:PlayAction(id, "Spin", { Active = held })
			end
			holdArchetype = if held then archetype else nil
		end
	end
	-- The weapon's sound loop (charge / spin / roll), driven every frame.
	local cue: string?, pitch: number?, volume: number? = nil, nil, nil
	if current ~= nil then
		cue, pitch, volume = current:GetLoop()
	end
	if cue ~= loopCue then
		local previous = loopHandle
		loopHandle = nil
		loopCue = cue
		if previous ~= nil then
			pcall(previous.Stop, previous, 0.1)
		end
		if cue ~= nil then
			local ok, handle = pcall(AudioController.StartLoop, AudioController, cue, nil, { Pitch = pitch, Volume = volume })
			loopHandle = if ok then handle else nil
		end
	elseif loopHandle ~= nil and cue ~= nil then
		local handle = loopHandle :: AudioController.LoopHandle
		pcall(handle.Set, handle, { Pitch = pitch, Volume = volume })
	end
end

local function unequip()
	local current = weapon
	weapon = nil
	weaponId = nil
	if current ~= nil then
		current:Destroy()
	end
	MovementController:SetWeaponMoveSpeed(nil)
	MovementController:SetWeaponBusy(false)
	applyPresentation(nil)
end

local function equip(id: string?)
	local predicted = arsenal:Get()
	local slotState = if predicted ~= nil then Arsenal.GetSlot(predicted) else nil
	local passives = if slotState ~= nil and slotState.ItemId == id then (slotState.Passives or {}) else {}
	-- (2026-10-14, admin dashboard N11) the admin fire rate rebuilds the weapon too (its key part is "" at 1x)
	local fireRate = AdminTuning.fireRate(localPlayer)
	local tuningKey = WeaponTuning.encode(passives) .. AdminTuning.key(fireRate)
	if id == weaponId and tuningKey == weaponPassives then
		return
	end
	weaponPassives = tuningKey
	unequip()
	if id == nil or id == "" then
		WeaponController.WeaponChanged:Fire(nil)
		return
	end
	local module, definition = ArchetypeRegistry.ForWeapon(id)
	if definition ~= nil and #passives > 0 then
		-- (2026-10-13, Weapons screen) the same derived numbers the server validates against (WeaponTuning)
		definition = WeaponTuning.resolve(id, passives)
	end
	if definition ~= nil and fireRate ~= 1 then
		definition = AdminTuning.applyFireRate(definition, fireRate) -- (2026-10-14, admin dashboard N11)
	end
	if module == nil or definition == nil then
		log:Warn("no client archetype for weapon %s", id)
		weaponId = id -- do not retry every frame
		WeaponController.WeaponChanged:Fire(nil)
		return
	end
	local ok, created = pcall(module.new, definition, context)
	if not ok then
		log:Error("creating weapon %s failed: %s", id, tostring(created))
		weaponId = id
		return
	end
	local current = created :: Weapon
	current:Equip()
	weapon = current
	weaponId = id
	CameraController:SetAimAssistRange(definition.Range)
	WeaponController.WeaponChanged:Fire(id)
end

------------------------------------------------------------------------------------------------
-- (2026-10-10, gun inspect build, stream B) The gun inspect: InspectGate's rules on the live state, the local pose
-- (stream A's "Inspect" / "InspectEnd" puppet actions), the camera push-in, the clicks and the server requests.
------------------------------------------------------------------------------------------------

-- The equipped gun has a model to show (ReplicatedStorage.WeaponModels, as the puppet holds it).
local function hasGunModel(id: string?): boolean
	if id == nil or id == "" then
		return false
	end
	local folder = ReplicatedStorage:FindFirstChild(WEAPON_MODELS_FOLDER)
	local template = if folder ~= nil then folder:FindFirstChild(id) else nil
	return template ~= nil and template:IsA("Model") and template.PrimaryPart ~= nil
end

-- What the rules read (InspectGate.Snapshot): one per press, one per inspecting frame.
local function inspectSnapshot(current: Weapon?): InspectGate.Snapshot
	local state = arsenal:Get()
	local zoomed = current ~= nil and current:IsZoomed()
	return {
		Context = InputController:GetContext(),
		ControlsLocked = InputController:IsControlsLocked(),
		MapHeld = InputController:IsDown("Map"),
		Alive = CharacterController:IsAlive(),
		CanFire = MovementController:CanFire(),
		HasGun = current ~= nil and hasGunModel(weaponId),
		Firing = current ~= nil and (current:IsPrimaryDown() or current:HasPendingPress()),
		Charging = current ~= nil and (current:IsBusy() or (current:IsAimHeld() and not zoomed)),
		Zoomed = zoomed,
		Switching = state ~= nil and now() < state.ReadyAt,
		-- (2026-10-10, gun inspect, lead) a pending automatic reload counts: the server's Arsenal.Reload exists from the
		-- shot that emptied the magazine (WeaponService refuses BeginInspect as Reloading meanwhile)
		Reloading = (state ~= nil and state.Reload ~= nil) or pendingAutoReload ~= nil,
		Throwing = InputController:IsDown("SubWeapon"),
	}
end

-- The camera push-in (decision I1 = A), set and cleared only when it changes (like applyPresentation's modifiers).
-- (2026-10-10, smoother) `amount` 0..1 scales the push-in through smoothstep; 0 clears it.
local function setInspectCamera(amount: number)
	local value = math.clamp(amount, 0, 1)
	if value == inspectCamera then
		return
	end
	inspectCamera = value
	local eased = value * value * (3 - 2 * value)
	-- (2026-11-10, weapon inspect build) the Showcase inspect only narrows the view (no boom) and darkens the edges
	local showcase = inspectShow.Camera
	local kick = if showcase then InspectConfig.Showcase.FovKick else INSPECT_CAMERA.FovKick
	-- (2026-11-12, weapon inspect in third person; seen live by the third-person polish session) In the 3RD PERSON view
	-- the Showcase inspect does not narrow the field of view: a negative kick reads as "zoomed" to the camera's
	-- ThirdFrame (zoom > 0.5), whose fire view then stacked its -7 boom on the close-up's -13 and left the lens 1.8
	-- studs from the head. The close-up (InspectThird) brings the gun near by itself; first person keeps its kick.
	if showcase then
		kick *= CameraController:GetFirstPersonBlend()
	end
	CameraController:SetBoomModifier(
		INSPECT_CAMERA.Key,
		if value > 0 and not showcase then INSPECT_CAMERA.BoomModifier * eased else nil
	)
	CameraController:SetFovKick(INSPECT_CAMERA.Key, if value > 0 and kick ~= 0 then kick * eased else nil)
	InspectVignette.set(if showcase then InspectConfig.Showcase.Vignette * eased else 0)
end

-- (2026-10-10, smoother) Eases the push-in toward `held`: in over Camera.EaseIn s, out over Camera.EaseOut s. A
-- restart keeps the amount it has (no jump back out); a cut-short inspect sets 0 at once instead (the camera's own
-- springs soften that).
local function easeInspectCamera(held: boolean, time: number)
	local last = inspectCameraClock
	inspectCameraClock = time
	local dt = if last ~= nil then math.clamp(time - last, 0, 0.1) else 0
	local rate = 1 / (if held then INSPECT_CAMERA.EaseIn else (inspectShow.CameraOut or INSPECT_CAMERA.EaseOut))
	local amount = inspectCamera
	amount += math.clamp((if held then 1 else 0) - amount, -rate * dt, rate * dt)
	setInspectCamera(amount)
end

-- The local puppet's inspect: stream A's PuppetAnimator actions "Inspect" { Elapsed } and "InspectEnd" { Snap }
-- (CharacterVisualController:PlayAction). Protected: a missing or failing pose never stops the weapon's frame.
local function poseInspect(action: string, data: { [string]: any })
	local id = CharacterController:GetCombatantId()
	if id == nil then
		return
	end
	local ok, problem = pcall(CharacterVisualController.PlayAction, CharacterVisualController, id, action :: any, data)
	if not ok and not inspectPoseWarned then
		inspectPoseWarned = true
		log:Warn("inspect pose %s failed: %s", action, tostring(problem))
	end
end

-- (2026-11-10, weapon inspect build) The local puppet's inspect `elapsed` s in: the Showcase preset, pinned to this
-- controller's clock (Hold: the animator's own clock stands still), or the Classic motion from there.
local function poseInspectAt(elapsed: number)
	local show = inspectShow
	local preset = show.Preset
	if preset == nil then
		poseInspect("Inspect", { Elapsed = elapsed })
		return
	end
	local data = show.Pose
	data.Elapsed = elapsed
	data.Preset = preset
	data.Weapon = weaponId
	data.Hold = true
	data.Sway = show.Sway
	data.SwayT = show.SwayT
	data.Face = inspectThird.Face -- (2026-11-11) third person: the yaw the body turns to (nil: its own facing)
	poseInspect("Inspect", data)
end

-- BeginInspect / EndInspect for the server (it publishes InspectEndsAt for the other clients), sent with the frame's
-- other weapon actions.
local function queueInspectRequest(current: Weapon, action: Combat.WeaponActionKind, time: number)
	local queue = (current :: any).QueueInspectAction
	if type(queue) == "function" then
		queue(current, action, time)
	end
end

-- A soft handling click (decision I6 = A): an existing weapon cue, 2D, quieter.
local function playInspectClick(beat: string)
	local cue = INSPECT_CLICKS[beat]
	if cue ~= nil then
		pcall(AudioController.Play, AudioController, cue, nil, { Volume = InspectConfig.Sounds.Volume })
	end
end

-- The inspect ended: played out ("Done": the motion's end is the hold), or cut short (the gun goes back into the
-- hold, at once with Snap, and the server stops showing it).
local function finishInspect(ending: InspectGate.Ending)
	inspectHoldAt = nil
	-- (2026-11-10, weapon inspect build) the Showcase inspect's key state ends with it
	local show = inspectShow
	local showcase = show.Preset ~= nil
	show.Preset = nil
	show.Holding = false
	show.PressAt = nil
	show.Rate = 1
	show.Sway = 0
	if ending.Cause ~= "Done" then
		if showcase then
			-- the view and the edge darkening ease back with the gun (stepInspect keeps easing out)
			local numbers = InspectConfig.Showcase
			show.CameraOut = if ending.Snap then numbers.FastReturn else numbers.CancelBlend
		else
			setInspectCamera(0) -- (2026-10-10, smoother) a played-out inspect keeps easing out in stepInspect
		end
	end
	if ending.Cause ~= "Done" then
		poseInspect("InspectEnd", { Snap = ending.Snap })
		local current = weapon
		if current ~= nil then
			queueInspectRequest(current, "EndInspect", now())
		end
	elseif showcase then
		poseInspect("InspectEnd", { Snap = false }) -- its puppet was pinned to this clock: let go (it is in the hold)
	end
	WeaponController.InspectChanged:Fire(false)
end

-- An edge that ends a running inspect (`snap` overrides the cause's own). True when one was running.
local function cancelInspect(cause: InspectGate.Cause, snap: boolean?): boolean
	local ending = InspectGate.Cancel(inspectGate, cause, now(), snap)
	if ending == nil then
		return false
	end
	finishInspect(ending)
	return true
end

local function beginInspect(current: Weapon, time: number, preset: string?)
	inspectHoldAt = nil
	-- (2026-11-10, weapon inspect build) `preset` ~= nil: the Showcase inspect, on this controller's clock
	local show = inspectShow
	if (preset ~= nil) ~= show.Camera and inspectCamera > 0 then
		setInspectCamera(0) -- the other style's push-in is still easing out: cleared under its own numbers
	end
	show.Preset = preset
	show.Camera = preset ~= nil
	show.CameraOut = nil
	show.Elapsed = 0
	show.Rate = 1
	show.Holding = false
	show.PressAt = nil
	show.Sway = 0
	show.SwayT = 0
	poseInspectAt(0)
	inspectCameraClock = time -- (2026-10-10, smoother) stepInspect eases the push-in in from here
	queueInspectRequest(current, "BeginInspect", time)
	if INSPECT_FACES_AIM then
		MovementController:SetFireFacing(INSPECT_FACING_TIME)
	end
	WeaponController.InspectChanged:Fire(true)
end

-- An Inspect press (InputController.InspectPressed, the DevBridge): starts, or restarts, when the rules allow it.
-- (2026-11-10, weapon inspect build) `fromKey`: the press is the Inspect key itself. While a Showcase inspect plays, the
-- key is a tap (restart) or a hold (freeze): stepShowKey decides as it comes up or stays down; nothing happens yet
-- ("Spacing"). A press that a rule blocks fires InspectRefused.
local function requestInspect(fromKey: boolean?): (InspectGate.PressResult, InspectGate.Cause?)
	local current = weapon
	local time = now()
	local show = inspectShow
	if fromKey == true and show.Preset ~= nil and InspectGate.IsActive(inspectGate) then
		if show.PressAt == nil and not show.Holding then
			show.PressAt = time
			show.Starter = false
		end
		return "Spacing", nil
	end
	local preset = InspectShow.presetFor(weaponId)
	local result, cause = InspectGate.Press(inspectGate, inspectSnapshot(current), time, preset)
	if (result == "Start" or result == "Restart") and current ~= nil then
		beginInspect(current, time, preset)
		if fromKey == true and preset ~= nil then
			show.PressAt = time -- still down past the first side: it holds there
			show.Starter = true
		end
	elseif result == "Blocked" and cause ~= nil then
		WeaponController.InspectRefused:Fire(cause)
	end
	return result, cause
end

--[[
	(2026-11-10, weapon inspect build; PLAN §6) The Inspect key while a Showcase inspect plays, then its clock:
	  * let go before it held: a tap. One that did not start this inspect restarts it from the top (the rules and the
	    restart spacing still apply);
	  * still down Hold.After later, the first side reached (InspectShow.holdFrom): the clock eases to a stop over
	    Hold.Ease (HoldInspect) and the gun sways a little, until the key comes up or Hold.Max passed (ResumeInspect).
]]
local function stepShowKey(current: Weapon?, time: number, dt: number)
	local show = inspectShow
	local hold = InspectConfig.Showcase.Hold
	local pressAt = show.PressAt
	if pressAt ~= nil or show.Holding then
		local down = show.KeyOverride
		if down == nil then
			down = InputController:IsDown("Inspect")
		end
		if show.Holding then
			if not down or time - show.HoldBegan >= hold.Max then
				show.Holding = false
				show.PressAt = nil
				if current ~= nil then
					queueInspectRequest(current, "ResumeInspect", time)
				end
			end
		elseif not down then
			show.PressAt = nil
			if not show.Starter then
				local preset = InspectShow.presetFor(weaponId)
				local result = InspectGate.Press(inspectGate, inspectSnapshot(current), time, preset)
				if (result == "Start" or result == "Restart") and current ~= nil then
					beginInspect(current, time, preset)
				end
			end
		elseif pressAt ~= nil and time - pressAt >= hold.After and show.Elapsed >= InspectShow.holdFrom(show.Preset) then
			show.Holding = true
			show.HoldBegan = time
			if current ~= nil then
				queueInspectRequest(current, "HoldInspect", time)
			end
		end
	end
	local step = dt / math.max(hold.Ease, 1e-3)
	local rate = math.clamp(show.Rate + math.clamp((if show.Holding then 0 else 1) - show.Rate, -step, step), 0, 1)
	show.Rate = rate
	local eased = rate * rate * (3 - 2 * rate)
	show.Elapsed += dt * eased
	show.Sway = 1 - eased
	show.SwayT = if eased < 1 then show.SwayT + dt else 0
end

-- (2026-11-11, weapon inspect in third person) The close-up's camera numbers, set and cleared only when the amount
-- changes: the boom comes in, the lens comes back from over the shoulder and the pivot drops to the gun.
local function setInspectThirdCamera(amount: number)
	if amount == inspectThirdCamera then
		return
	end
	inspectThirdCamera = amount
	local numbers: any = inspectThirdNumbers or InspectThird.numbers()
	local on = amount > 0 and numbers ~= nil
	CameraController:SetBoomModifier(INSPECT_THIRD_KEY, if on then numbers.Boom * amount else nil)
	local setCloseUp = (CameraController :: any).SetCloseUp -- (an older CameraController has none: the boom alone)
	if type(setCloseUp) == "function" then
		if on then
			setCloseUp(CameraController, INSPECT_THIRD_KEY, numbers.Center * amount, numbers.Lower * amount)
		else
			setCloseUp(CameraController, INSPECT_THIRD_KEY, nil)
		end
	end
end

-- (2026-11-11, weapon inspect in third person) Every frame: the rules (InspectThird) from the inspect's state, the
-- view, the player's speed and the camera's yaw; then the camera. `active` = a Showcase inspect plays, `held` = its
-- Return beat has not come.
local function stepInspectThird(active: boolean, held: boolean, dt: number)
	local input = inspectThirdInput
	local velocity = MovementController:GetVelocity()
	local yaw = CameraController:GetYawPitch()
	input.Dt = math.clamp(dt, 0, 0.25)
	input.Active = active
	input.Held = held
	input.Third = 1 - CameraController:GetFirstPersonBlend()
	input.Speed = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	input.AimYaw = yaw
	input.Out = inspectShow.CameraOut
	-- (2026-11-12, seen live: a wall behind the player left the lens 1.8 studs from the head) the boom the close-up
	-- would get right now; only asked while an inspect could engage (15 rays)
	input.Room = nil
	if active and held then
		local numbers: any = inspectThirdNumbers or InspectThird.numbers()
		local getRoom = (CameraController :: any).GetCloseUpRoom -- (an older CameraController has none: roomy)
		if numbers ~= nil and type(getRoom) == "function" then
			input.Room = getRoom(CameraController, INSPECT_THIRD_KEY, numbers.Boom, numbers.Lower)
		end
	end
	InspectThird.step(inspectThird, input, inspectThirdNumbers)
	setInspectThirdCamera(inspectThird.Camera)
end

--[[
	Every frame (after TriggerGate.Step, before the frame's zoom, actions and shots): the rules again (what blocks a
	start ends it) and Duration, the DevBridge hold, the camera push-in until Beats.Return, the clicks and the facing.
]]
local function stepInspect(current: Weapon?, dt: number)
	if not InspectGate.IsActive(inspectGate) then
		inspectHoldAt = nil
		easeInspectCamera(false, now()) -- (2026-10-10, smoother) a played-out push-in finishes easing out
		stepInspectThird(false, false, dt) -- (2026-11-11) third person: the close-up finishes easing out too
		return
	end
	local time = now()
	local show = inspectShow
	if show.Preset ~= nil then
		-- (2026-11-10, weapon inspect build) the Showcase inspect: the key (tap / hold), then this controller's clock
		stepShowKey(current, time, math.clamp(dt, 0, 0.25))
		InspectGate.Pace(inspectGate, show.Elapsed, time)
	end
	local hold = inspectHoldAt
	if hold ~= nil then
		InspectGate.Seek(inspectGate, hold, time)
		show.Elapsed = hold
	end
	local ending = InspectGate.Step(inspectGate, inspectSnapshot(current), time)
	if ending ~= nil then
		finishInspect(ending)
		stepInspectThird(false, false, dt) -- (2026-11-11) third person lets go (finishInspect said how fast)
		return
	end
	-- (2026-11-11, weapon inspect in third person) the player's own 3RD PERSON view: the body to the camera, the close-up
	stepInspectThird(show.Preset ~= nil, InspectGate.CameraHeld(inspectGate, time), dt)
	if show.Preset ~= nil then
		poseInspectAt(show.Elapsed) -- pinned to this clock every frame
	elseif hold ~= nil then
		poseInspect("Inspect", { Elapsed = hold }) -- pinned again every frame: the pose stays `hold` s in
	end
	if hold ~= nil then
		setInspectCamera(if InspectGate.CameraHeld(inspectGate, time) then 1 else 0) -- a held pose: no easing
	else
		easeInspectCamera(InspectGate.CameraHeld(inspectGate, time), time) -- (2026-10-10, smoother)
	end
	local clicks = InspectGate.TakeBeats(inspectGate, time)
	if InspectConfig.Sounds.Enabled then
		for _, beat in clicks do
			playInspectClick(beat)
		end
	end
	if INSPECT_FACES_AIM then
		MovementController:SetFireFacing(INSPECT_FACING_TIME)
	end
end

------------------------------------------------------------------------------------------------
-- (2026-10-14, GameplayNew quick melee; reference/gameplay_new_live/melee) F / R3 / MELEE: the gun-butt swing
------------------------------------------------------------------------------------------------

-- What the press rules read (MeleeMath.gate), like the inspect's snapshot.
local function meleeSnapshot(current: Weapon?): MeleeMath.Snapshot
	local zoomed = current ~= nil and current:IsZoomed()
	return {
		Enabled = MeleeConfig.Enabled(),
		Context = InputController:GetContext(),
		ControlsLocked = InputController:IsControlsLocked(),
		MapHeld = InputController:IsDown("Map"),
		Alive = CharacterController:IsAlive(),
		CanFire = MovementController:CanFire(),
		Throwing = InputController:IsDown("SubWeapon"),
		Charging = current ~= nil and (current:IsBusy() or (current:IsAimHeld() and not zoomed)),
		Now = now(),
		LastStart = melee.LastStart,
		Cooldown = MeleeConfig.Cooldown,
	}
end

-- The local chest and the shots' aim ray (the crosshair) the swing uses.
local function meleeAim(): (Vector3?, Vector3?)
	local root = CharacterController:GetRootPart()
	if root == nil then
		return nil, nil
	end
	return ShotMath.GetChest(ShotMath.GetFeet(root.Position)), CameraController:GetAimRay().Direction.Unit
end

local function meleeCue(cue: string, position: Vector3?)
	pcall(AudioController.Play, AudioController, cue, position, { Volume = MeleeConfig.Sounds.Volume })
end

--[[
	The strike, the frame the wind-up ends. A prediction: the server decides the hit and its CombatFeedback is the hit
	marker. The ink smack in team ink (ProjectileRenderer's pack ink): on the nearest enemy in the cone (body splat +
	globs, its outline flashes), else on a wall within reach, else a small spray in the air.
]]
local function strikeMelee()
	local chest, aim = meleeAim()
	if chest == nil or aim == nil then
		return
	end
	melee.Strikes += 1
	local color = ownerColor(localOwnerId())
	local vfx = MeleeConfig.Vfx
	local hits = MeleeMath.pick({ chest :: Vector3 }, { aim :: Vector3 }, collectTargets(), {
		Range = MeleeConfig.Range,
		HalfAngle = MeleeConfig.HalfAngle,
		MaxTargets = MeleeConfig.MaxTargets,
	}, function(from: Vector3, to: Vector3): boolean
		return getQuery():IsBlocked(from, to)
	end)
	local hit = hits[1]
	if hit ~= nil then
		melee.Hits += 1
		melee.LastHitId = hit.CombatantId
		local back = chest - hit.Point
		local normal = if back.Magnitude > 1e-3 then back.Unit else -aim
		pcall(ProjectileRenderer.PlayInkSplat, ProjectileRenderer, hit.Point, normal, color, vfx.SplatSize, true)
		pcall(ProjectileRenderer.PlayInkGlobs, ProjectileRenderer, hit.Point, aim, color, vfx.Globs, vfx.GlobScale)
		meleeCue(MeleeConfig.Sounds.HitBody, hit.Point)
		pcall(CharacterVisualController.FlashHit, CharacterVisualController, hit.CombatantId)
		return
	end
	melee.LastHitId = nil
	local wall = getQuery():Cast(chest, aim * (MeleeConfig.Range + vfx.WallReach))
	if wall ~= nil then
		pcall(ProjectileRenderer.PlayInkSplat, ProjectileRenderer, wall.Position, wall.Normal, color, vfx.SplatSize * 0.8, false)
		meleeCue(MeleeConfig.Sounds.HitWall, wall.Position)
		return
	end
	pcall(ProjectileRenderer.PlayInkGlobs, ProjectileRenderer, chest + aim * MeleeConfig.Range, aim, color, vfx.MissGlobs, vfx.GlobScale)
end

--[[
	A Melee press (InputController.MeleePressed, WeaponController:TryMelee, the DevBridge): when MeleeMath.gate allows it,
	RequestMelee { Seq, ClientTime, Direction } goes out, an inspect snaps back into the hold, the local puppet plays
	"Melee" (both views: MeleeMotion through PuppetAnimator), the body faces the aim, the trigger stays up for
	Motion.HoldsTrigger and the strike lands WindUp later (stepMelee). Returns (started, refusal reason).
]]
local function tryMelee(): (boolean, string?)
	local ok, reason = MeleeMath.gate(meleeSnapshot(weapon))
	if not ok then
		melee.LastRefusal = reason
		return false, reason
	end
	local _, aim = meleeAim()
	if aim == nil then
		melee.LastRefusal = "NoCharacter"
		return false, "NoCharacter"
	end
	local time = now()
	melee.Seq += 1
	melee.Swings += 1
	melee.LastStart = time
	melee.StrikeAt = time + MeleeConfig.WindUp
	melee.HoldUntil = time + MeleeConfig.Motion.HoldsTrigger
	melee.LastRefusal = nil
	send(MESSAGE_MELEE, { Seq = melee.Seq, ClientTime = time, Direction = aim })
	cancelInspect("Fire", true) -- the swing takes the gun out of an inspect at once, like a shot
	local id = CharacterController:GetCombatantId()
	if id ~= nil then
		pcall(CharacterVisualController.PlayAction, CharacterVisualController, id, "Melee" :: any, { Elapsed = 0 })
	end
	MovementController:SetFireFacing(MeleeConfig.Motion.HoldsTrigger)
	meleeCue(MeleeConfig.Sounds.Swing, nil)
	WeaponController.MeleeChanged:Fire(true)
	return true, nil
end

-- Every frame (after the inspect): the strike once the wind-up is over; a splat, squid form or a controls lock on the
-- way cancels it (the server checks the same at its strike).
local function stepMelee()
	local strikeAt = melee.StrikeAt
	if strikeAt == nil then
		return
	end
	if not CharacterController:IsAlive() or not MovementController:CanFire() or InputController:IsControlsLocked() then
		melee.StrikeAt = nil
		return
	end
	if now() >= strikeAt then
		melee.StrikeAt = nil
		local ok, problem = pcall(strikeMelee)
		if not ok then
			log:Warn("melee strike failed: %s", tostring(problem))
		end
	end
end

-- DevBridge "Melee": the swing state for playtest checks ("Swing" presses it first).
local function meleeState(): { [string]: any }
	local remaining, total = MeleeMath.cooldownLeft(melee.LastStart, now(), MeleeConfig.Cooldown), MeleeConfig.Cooldown
	return {
		Enabled = MeleeConfig.Enabled(),
		Seq = melee.Seq,
		Swings = melee.Swings,
		Strikes = melee.Strikes,
		Hits = melee.Hits,
		LastHitId = melee.LastHitId,
		Pending = melee.StrikeAt ~= nil,
		Cooldown = remaining,
		CooldownTotal = total,
		LastRefusal = melee.LastRefusal,
		HasMeleePressed = (InputController :: any).MeleePressed ~= nil,
	}
end

------------------------------------------------------------------------------------------------
-- Wave H (Chat 32): weapon slots and magazines
------------------------------------------------------------------------------------------------

local function roundTrip(): number
	local ok, value = pcall(function(): any
		return localPlayer:GetNetworkPing()
	end)
	return if ok and type(value) == "number" and value == value and value >= 0 then value else 0
end

local function recordString(name: string): string?
	local value = CharacterController:GetRecordAttribute(name)
	return if type(value) == "string" and value ~= "" then value else nil
end

-- The slots the server gave us (record attributes); nil before the first equip.
local function readSlots(): WeaponSlots.SlotLoadout?
	local primary = recordString(ATTRIBUTES.WeaponPrimary)
	if primary == nil then
		return nil
	end
	local skins: { [string]: string } = {}
	for _, name in WeaponSlots.Names do
		local skin = recordString(WeaponSlots.SkinAttribute(name))
		if skin ~= nil then
			skins[name] = skin
		end
	end
	return {
		Primary = primary,
		Secondary = recordString(ATTRIBUTES.WeaponSecondary) or "",
		Utility = recordString(ATTRIBUTES.WeaponUtility) or "",
		Skins = skins,
	}
end

local function serverView(): ArsenalPredictor.ServerView
	local active = CharacterController:GetRecordAttribute(ATTRIBUTES.ActiveSlot)
	local ammo = CharacterController:GetRecordAttribute(ATTRIBUTES.Ammo)
	local endsAt = CharacterController:GetRecordAttribute(ATTRIBUTES.ReloadEndsAt)
	return {
		ActiveSlot = if type(active) == "number" then active else nil,
		Ammo = if type(ammo) == "number" then ammo else nil,
		Reloading = CharacterController:GetRecordAttribute(ATTRIBUTES.Reloading) == true,
		ReloadEndsAt = if type(endsAt) == "number" then endsAt else nil,
	}
end

local function activeSlotState(): Arsenal.SlotState?
	local state = arsenal:Get()
	return if state ~= nil then Arsenal.GetSlot(state) else nil
end

-- The weapon the active slot equips (nil for a throwable or empty slot). Before the first slot
-- attributes arrive: the record's WeaponId (legacy).
local function activeWeaponId(): string?
	local slot = activeSlotState()
	if slot == nil then
		return recordString(ATTRIBUTES.WeaponId)
	end
	return if slot.Kind == "Weapon" and slot.ItemId ~= "" then slot.ItemId else nil
end

local function playCue(cue: string, pitch: number?)
	pcall(AudioController.Play, AudioController, cue, nil, if pitch ~= nil then { Pitch = pitch } else nil)
end

local function reloadPitch(slot: Arsenal.SlotState?): number?
	local magazine = if slot ~= nil then slot.Magazine else nil
	if magazine == nil then
		return nil
	end
	return math.clamp(RELOAD_PITCH_TIME / magazine.ReloadTime, RELOAD_PITCH_MIN, RELOAD_PITCH_MAX)
end

-- Announces slot / ammo / reload changes and keeps the local puppet's held model in step.
local function announce()
	local state = arsenal:Get()
	if state == nil then
		return
	end
	local slot = Arsenal.GetSlot(state)
	local item = if slot ~= nil and slot.ItemId ~= "" then slot.ItemId else nil
	if state.Active ~= announcedSlot or item ~= announcedItem then
		announcedSlot = state.Active
		announcedItem = item
		cancelInspect("Switch") -- (2026-10-10, gun inspect) another gun in hand: the inspect blends out
		WeaponController.SlotChanged:Fire(state.Active, item)
	end
	local ammo, size = Arsenal.GetAmmo(state), Arsenal.GetMagSize(state)
	if ammo ~= announcedAmmo or size ~= announcedMag then
		announcedAmmo = ammo
		announcedMag = size
		WeaponController.AmmoChanged:Fire(ammo, size)
	end
	local reload = state.Reload
	if (reload ~= nil) ~= announcedReload then
		announcedReload = reload ~= nil
		WeaponController.ReloadChanged:Fire(reload ~= nil, if reload ~= nil then reload.End else nil)
	end
	local id = CharacterController:GetCombatantId()
	local skin = if slot ~= nil then slot.Skin else nil
	if id ~= nil and (item ~= heldItem or skin ~= heldSkin) then
		heldItem = item
		heldSkin = skin
		CharacterVisualController:SetHeldWeapon(id, item or "", skin)
	end
end

startReload = function(start: number, auto: boolean): boolean
	local state = arsenal:Get()
	if state == nil or not CharacterController:IsAlive() then
		return false
	end
	local ok = Arsenal.CheckReload(state, state.Active, context.GetInk(), start, 0)
	if not ok then
		return false
	end
	local reload = Arsenal.StartReload(state, start, auto)
	arsenal:Act()
	pendingAutoReload = nil
	reloadSeq += 1
	stats.ReloadRequests += 1
	send(MESSAGE_RELOAD, { Seq = reloadSeq, Slot = state.Active, ClientTime = reload.Start })
	playCue("ReloadStart", reloadPitch(Arsenal.GetSlot(state)))
	cancelInspect("Reload") -- (2026-10-10, gun inspect) the reload runs as normal; the inspect blends out
	announce()
	return true
end

local function selectSlot(index: number): boolean
	local state = arsenal:Get()
	if state == nil or index == state.Active or not CharacterController:IsAlive() then
		return false
	end
	local time = now()
	local from = state.Active
	if not Arsenal.Switch(state, index, time) then
		return false
	end
	arsenal:Act()
	pendingAutoReload = nil -- an automatic reload belonged to the previous slot
	local slot = Arsenal.GetSlot(state)
	returnSlot = if slot ~= nil and slot.Kind == "Throwable" then from else nil
	switchSeq += 1
	stats.SwitchRequests += 1
	send(MESSAGE_SWITCH, { Seq = switchSeq, Slot = index, ClientTime = time })
	playCue("WeaponSwitch")
	announce()
	return true
end

local function cycleSlot(delta: number): boolean
	local state = arsenal:Get()
	if state == nil then
		return false
	end
	local target = WeaponSlots.Cycle(state.Active, delta, function(index: number): boolean
		local slot = state.Slots[index]
		return slot ~= nil and slot.ItemId ~= ""
	end)
	return selectSlot(target)
end

-- The server's slots and, once our own actions settled, its ammo / active slot / reload.
local function syncArsenal()
	local slots = readSlots()
	if slots ~= nil then
		local active = CharacterController:GetRecordAttribute(ATTRIBUTES.ActiveSlot)
		-- (2026-10-13) the passives WeaponService published per slot (Passives_<Slot>)
		local passives: { [string]: { string } } = {}
		for _, name in WeaponSlots.Names do
			passives[name] = WeaponTuning.decode(CharacterController:GetRecordAttribute(WeaponTuning.Attribute(name)))
		end
		if arsenal:SyncSlots(slots, if type(active) == "number" then active else nil, passives) then
			pendingAutoReload = nil
			returnSlot = nil
		end
	end
	if arsenal:Reconcile(serverView(), roundTrip()) then
		stats.Reconciled += 1
	end
end

-- Predicted reload completion and the automatic reloads of an empty magazine.
local function stepArsenal()
	local state = arsenal:Get()
	if state == nil then
		return
	end
	-- (2026-10-14, admin dashboard N1) AdminInfInk: the gun in hand stays loaded, no reload runs or waits
	if arsenal:KeepFull() then
		pendingAutoReload = nil
	end
	local time = now()
	local reload = state.Reload
	if reload ~= nil and time >= reload.End then
		-- The server's reload may have ended first: its Ink attribute then already paid the rounds, and a
		-- predicted spend on top would show the tank lower until the next ink update.
		local serverDone = not serverView().Reloading
		local rounds, cost = Arsenal.CompleteReload(state, context.GetInk())
		arsenal:Act()
		if rounds > 0 then
			if not serverDone then
				ink:Spend(cost)
			end
			playCue("ReloadEnd", reloadPitch(Arsenal.GetSlot(state)))
		end
	end
	local due = pendingAutoReload
	if due ~= nil and time >= due then
		pendingAutoReload = nil
		startReload(due, true)
	end
	-- (2026-10-11, user request) only an EMPTY magazine reloads by itself (AutoReload); a part-used one keeps its
	-- rounds, however long the gun idles and across switches, until the player reloads (the 2026-10-08 idle
	-- top-up is gone)
	if
		AutoReload.ShouldStart({
			UsesMagazine = Arsenal.UsesMagazine(state),
			Ammo = Arsenal.GetAmmo(state),
			Reloading = state.Reload ~= nil,
			Due = pendingAutoReload ~= nil,
			SinceTry = os.clock() - lastAutoReloadTry,
		})
	then
		lastAutoReloadTry = os.clock()
		startReload(time, true)
	end
	announce()
end

------------------------------------------------------------------------------------------------
-- Per frame
------------------------------------------------------------------------------------------------

local function handleShot(current: Weapon, shot: ShotSpec)
	stats.Shots += 1
	stats.FireRequests += 1
	send(MESSAGE_FIRE, current:BuildServerRequest(shot))
	-- Wave H: the slot's last shot (switch-back cooldown, reload start) and the automatic reload.
	local autoAt = arsenal:NoteShot(shot.ClientTime)
	if autoAt ~= nil then
		pendingAutoReload = autoAt
	end
	current:RenderShot(shot)
	if predictInk and current.Definition.Archetype == "Charger" then
		-- (Chat 37) the beam's ink, the frame it fires (visual only; the server paints the real one)
		local ok, problem = pcall(predictChargerPaint :: any, current, shot)
		if not ok then
			log:Warn("charger ink prediction failed: %s", tostring(problem))
		end
	end
	WeaponController.LocalShot:Fire(shot)
	-- (2026-11-11, first-person polish: "Adding recoil to all the weapons"; reference/fps_polish/CHANGES.md) the round's
	-- kick, worked out once (Shared/Weapons/Recoil per gun) for the first-person gun and the puppet ("Fire" { Recoil }),
	-- the camera and LocalRecoil. nil = recoil profiles off, or a gun without one: WeaponConfig's Recoil as before.
	-- Required here: this chunk is at Luau's register limit.
	local ShotRecoil = require(script.ShotRecoil)
	local kick = ShotRecoil.kick(shot.WeaponId, shot.Charge, current:IsZoomed(), shot.Seed)
	local id = CharacterController:GetCombatantId()
	if id ~= nil then
		CharacterVisualController:PlayAction(id, "Fire", if kick ~= nil then { Recoil = kick } else nil)
		if shot.Variant == "Flick" or shot.Variant == "FlickVertical" then
			CharacterVisualController:PlayAction(id, "Flick") -- (Chat 28) the roller swing
		end
	end
	MovementController:SetFireFacing(FRAMEWORK.FireFacingTime)
	local recoil = current.Definition.Recoil
	if kick ~= nil then
		ShotRecoil.camera(CameraController, kick)
		WeaponController.LocalRecoil:Fire(kick)
	elseif recoil > 0 then
		CameraController:AddRecoil(recoil)
	end
end

local function syncTrigger(current: Weapon)
	local down = InputController:IsDown("Fire") and InputController:GetContext() == "Gameplay" and TriggerGate.IsOpen(triggerGate)
		and now() >= melee.HoldUntil -- (2026-10-14, quick melee) no shot while the gun swings
	if triggerOverride ~= nil then
		down = triggerOverride == true
	end
	if down and not current:IsPrimaryDown() then
		current:BeginPrimary()
	elseif not down and current:IsPrimaryDown() then
		current:EndPrimary()
	end
end

--[[
	(2026-10-07) The zoom button -> the weapon's zoom (before this frame's actions and shots go out). A toggled
	zoom (left-stick click, touch ZOOM) that cannot happen now is unlatched: leaving squid form, a respawn or a
	weapon switch never zooms back in by itself. RMB held keeps zooming whenever it can.
]]
local function syncZoom(current: Weapon?)
	local wanted = InputController:IsDown("Zoom") and InputController:GetContext() == "Gameplay"
	if zoomOverride ~= nil then
		wanted = zoomOverride == true
	end
	if wanted and (current == nil or not current:CanZoom()) then
		InputController:Unlatch("Zoom")
	end
	if current ~= nil then
		current:SetZoom(wanted)
	end
end

local function sendAim(dt: number)
	aimElapsed += dt
	if aimElapsed < AIM.SendInterval then
		return
	end
	aimElapsed = 0
	if CharacterController:GetCombatantId() == nil or not CharacterController:IsAlive() then
		return
	end
	local yaw, pitch = Spread.ToYawPitch(CameraController:GetAimRay().Direction)
	local clock = os.clock()
	local changed = math.abs(MathUtil.angleDiff(yaw, aimLastYaw)) > AIM.MinDelta or math.abs(pitch - aimLastPitch) > AIM.MinDelta
	if not changed and clock - aimLastSent < AIM.KeepAlive then
		return
	end
	aimLastYaw, aimLastPitch, aimLastSent = yaw, pitch, clock
	stats.AimSent += 1
	send(MESSAGE_AIM, { Yaw = yaw, Pitch = pitch })
end

local function sendActions(current: Weapon)
	for _, action in current:TakeActionRequests() do
		stats.ActionRequests += 1
		send(MESSAGE_ACTION, action)
	end
end

local function update(dt: number)
	frameIndex += 1
	-- Wave H: the predicted slot decides the weapon in hand.
	syncArsenal()
	stepArsenal()
	equip(activeWeaponId())
	local current = weapon
	TriggerGate.Step(triggerGate, CharacterController:IsAlive(), InputController:IsDown("Fire"))
	stepInspect(current, dt) -- (2026-10-10, gun inspect) the rules again, the camera push-in, the clicks
	stepMelee() -- (2026-10-14, GameplayNew quick melee) the strike after the wind-up
	syncZoom(current)
	if current ~= nil then
		syncTrigger(current)
		-- Wave H: a press reaches the server before the shot it fires (server-side semi-auto); (2026-10-07) so
		-- does a zoom change (the server resolves the shot's cone with it).
		sendActions(current)
		-- (audit 2026-11-12, client_gameplay#16) a hitch never releases more than 0.1 s of shots in one frame
		local shots = current:Predict(math.min(dt, 0.1))
		for _, shot in shots do
			handleShot(current, shot)
		end
		sendActions(current)
		for _, dodge in current:TakeDodgeRequests() do
			stats.DodgeRequests += 1
			send(MESSAGE_DODGE, dodge)
			local id = CharacterController:GetCombatantId()
			if id ~= nil then
				-- (Chat 28) the tumble starts now; the replicated DodgeRoll state continues it
				CharacterVisualController:PlayAction(id, "Dodge", { Direction = (dodge :: any).Direction })
			end
		end
		MovementController:SetWeaponMoveSpeed(current:GetMoveSpeed())
		MovementController:SetWeaponBusy(current:IsBusy())
		if current:IsZoomed() then
			MovementController:SetFireFacing(ZOOM.FacingTime) -- (2026-10-07) zoomed: the body faces the aim
		end
		-- (2026-11-11, third-person polish; reference/tps_polish/CHANGES.md) The body also faces the aim while the trigger
		-- is down or the aim is held (a charge), for as long as after a shot. It used to turn only on an actual shot, so a
		-- held charge (the sniper) or a trigger held through a reload or an empty tank left it facing its last move
		-- direction, and in the 3RD PERSON view the gun pointed sideways (measured 70 degrees off the aim; on screen
		-- 2026-11-12: from 90 degrees off to on the aim within 0.4 s). Switch: this script's attribute HeldFacing = false.
		if (current:IsPrimaryDown() or current:IsAimHeld()) and script:GetAttribute("HeldFacing") ~= false then
			MovementController:SetFireFacing(FRAMEWORK.FireFacingTime)
		end
	end
	applyPresentation(current)
	sendAim(dt)
end

-- A jump press may become a weapon move (Dualies dodge roll): lock steering before the movement step.
local function onJumpPressed()
	local current = weapon
	if current ~= nil and InputController:GetContext() == "Gameplay" and current:HandleJumpPressed() then
		applyPresentation(current)
	end
end

------------------------------------------------------------------------------------------------
-- Remote messages
------------------------------------------------------------------------------------------------

local function rootOf(combatantId: number): BasePart?
	local function fromModel(model: Instance?): BasePart?
		if model == nil or model:GetAttribute(Keys.CharacterAttributes.CombatantId) ~= combatantId then
			return nil
		end
		local root = model:FindFirstChild("HumanoidRootPart")
		return if root ~= nil and root:IsA("BasePart") then root else nil
	end
	for _, player in Players:GetPlayers() do
		local root = fromModel(player.Character)
		if root ~= nil then
			return root
		end
	end
	local bots = Workspace:FindFirstChild(Keys.Instances.BotCharacters)
	if bots ~= nil then
		for _, model in bots:GetChildren() do
			local root = fromModel(model)
			if root ~= nil then
				return root
			end
		end
	end
	return nil
end

-- What remote visuals (e.g. the charger's laser sight) may read about another combatant.
local remoteHelpers: ArchetypeRegistry.RemoteHelpers = {
	Now = now,
	GetAim = function(combatantId: number): (number?, number?)
		local entry = remoteAims[combatantId]
		if entry == nil or os.clock() - entry.Time > REMOTE_AIM_STALE then
			return nil, nil
		end
		return entry.Yaw, entry.Pitch
	end,
	GetRootPart = rootOf,
	PlayCue = function(cue: string, position: Vector3?)
		pcall(AudioController.Play, AudioController, cue, position)
	end,
}

local function onShotFired(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local shot = payload :: NetTypes.ShotFired
	if
		type(shot.ShooterId) ~= "number"
		or type(shot.WeaponId) ~= "string"
		or not MathUtil.isFiniteVector3(shot.Origin)
		or not MathUtil.isFiniteVector3(shot.Direction)
		or type(shot.ServerTime) ~= "number"
		or shot.Direction.Magnitude < 1e-6
	then
		return
	end
	if shot.ShooterId == CharacterController:GetCombatantId() then
		return
	end
	local module, definition = ArchetypeRegistry.ForWeapon(shot.WeaponId)
	if module == nil or definition == nil then
		return
	end
	stats.RemoteShots += 1
	local record = recordOf(shot.ShooterId)
	local color = ownerColor(if record ~= nil then record:GetAttribute(ATTRIBUTES.PaintOwnerId) else nil)
	local age = math.clamp(now() - shot.ServerTime, 0, FRAMEWORK.RemoteShotMaxCatchUp)
	local ok, problem = pcall(module.RenderRemoteShot :: any, ProjectileRenderer, definition, shot, color, age, remoteHelpers)
	if not ok then
		log:Warn("remote shot render failed: %s", tostring(problem))
	end
	local getActions = module.GetRemoteActions
	local actions: { string }? = nil
	if getActions ~= nil then
		local okActions, result = pcall(getActions, shot)
		actions = if okActions and type(result) == "table" then result else nil
	end
	local list: { string } = if actions ~= nil then actions else { "Fire" }
	for _, action in list do
		CharacterVisualController:PlayAction(shot.ShooterId, action :: any)
	end
end

local function onAimSnapshots(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local entries = AimCodec.Decode(payload.Data, MAX_DECODED_AIMS)
	if entries == nil then
		return
	end
	stats.AimSnapshots += 1
	local myId = CharacterController:GetCombatantId()
	local clock = os.clock()
	for _, entry in entries do
		if entry.CombatantId ~= myId then
			CharacterVisualController:SetAim(entry.CombatantId, entry.Yaw, entry.Pitch)
			local stored = remoteAims[entry.CombatantId]
			if stored ~= nil then
				stored.Yaw, stored.Pitch, stored.Time = entry.Yaw, entry.Pitch, clock
			else
				remoteAims[entry.CombatantId] = { Yaw = entry.Yaw, Pitch = entry.Pitch, Time = clock }
			end
		end
	end
	-- Combatants leave: drop aims nobody refreshed for a while.
	if stats.AimSnapshots % 200 == 0 then
		for id, stored in remoteAims do
			if clock - stored.Time > 10 then
				remoteAims[id] = nil
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Studio bridge
------------------------------------------------------------------------------------------------

--[[
	(Chat 37) Studio shot timelines: every local shot (os.clock, the last trigger press) and every predicted
	world impact (os.clock, position) while a probe runs; the PaintRenderer DevBridge "Latency" gives the
	matching own records (server paint time, arrival, first texels on the canvas).
]]
type ShotProbe = {
	Connections: { any },
	Shots: { { At: number, ServerTime: number, PressAt: number } },
	Impacts: { { At: number, ServerTime: number, Position: Vector3, Normal: Vector3 } },
	TriggerAt: number?,
}
local shotProbe: ShotProbe? = nil

local function shotProbeCommand(action: any): any
	if action == "Begin" then
		local existing = shotProbe
		if existing ~= nil then
			for _, connection in existing.Connections do
				connection:Disconnect()
			end
		end
		local probe: ShotProbe = { Connections = {}, Shots = {}, Impacts = {}, TriggerAt = nil }
		table.insert(
			probe.Connections,
			WeaponController.LocalShot:Connect(function(_shot: ShotSpec)
				local press = InputController:GetLastPressTime("Fire")
				table.insert(probe.Shots, {
					At = os.clock(),
					ServerTime = Workspace:GetServerTimeNow(),
					PressAt = math.max(press, probe.TriggerAt or -math.huge),
				})
			end)
		)
		table.insert(
			probe.Connections,
			WeaponController.LocalImpact:Connect(function(impact: Combat.ImpactInfo)
				if impact.HitCombatantId == nil then
					table.insert(probe.Impacts, {
						At = os.clock(),
						ServerTime = Workspace:GetServerTimeNow(),
						Position = impact.Position,
						Normal = impact.Normal,
					})
				end
			end)
		)
		shotProbe = probe
		return true
	elseif action == "Finish" then
		local probe = shotProbe
		if probe == nil then
			return nil
		end
		shotProbe = nil
		for _, connection in probe.Connections do
			connection:Disconnect()
		end
		return { Shots = probe.Shots, Impacts = probe.Impacts }
	end
	error("WeaponController.DevBridge ShotProbe: Begin | Finish", 2)
end

-- (2026-10-10, gun inspect) DevBridge "Inspect": the inspect's state for playtest checks and captures.
local function inspectState(): { [string]: any }
	local time = now()
	local snapshot = inspectSnapshot(weapon)
	local id = CharacterController:GetCombatantId()
	local puppet: any = nil
	local getInspect = (CharacterVisualController :: any).GetInspect -- stream A: { Active, Elapsed }?
	if id ~= nil and type(getInspect) == "function" then
		local ok, value = pcall(getInspect, CharacterVisualController, id)
		puppet = if ok then value else "error: " .. tostring(value)
	end
	return {
		Active = InspectGate.IsActive(inspectGate),
		Elapsed = InspectGate.Elapsed(inspectGate, time),
		HoldAt = inspectHoldAt,
		CameraHeld = inspectCamera,
		Blocker = InspectGate.Blocker(snapshot),
		Snapshot = snapshot,
		LastEnding = inspectGate.LastEnding,
		Counts = table.clone(inspectGate.Counts),
		Puppet = puppet,
		-- (2026-11-10, weapon inspect build) the Showcase inspect
		Duration = inspectGate.Duration,
		Show = {
			Style = InspectShow.style(),
			Preset = inspectShow.Preset,
			Elapsed = inspectShow.Elapsed,
			Rate = inspectShow.Rate,
			Holding = inspectShow.Holding,
			PressAt = inspectShow.PressAt,
			Sway = inspectShow.Sway,
			Vignette = InspectVignette.get(),
			Key = inspectShow.KeyOverride,
		},
		-- (2026-11-11, weapon inspect in third person)
		Third = {
			Enabled = InspectThird.enabled(),
			Engaged = inspectThird.Engaged,
			Moving = inspectThird.Moving,
			Face = inspectThird.Face,
			Camera = inspectThird.Camera,
			Share = inspectThirdInput.Third,
			Speed = inspectThirdInput.Speed,
			Tight = inspectThird.Tight, -- (2026-11-12) no room behind the player
			Room = inspectThirdInput.Room,
			Numbers = inspectThirdNumbers,
		},
	}
end

local function inspectCommand(a: any, b: any): any
	if a == nil or a == "State" then
		return inspectState()
	elseif a == "Start" then
		local result, cause = requestInspect()
		return { Result = result, Cause = cause, State = inspectState() }
	elseif a == "Cancel" then
		local ended = cancelInspect("Request", if b == true then true else nil)
		return { Ended = ended, State = inspectState() }
	elseif a == "KeyDown" then
		-- (2026-11-10, weapon inspect build) the Inspect key itself: goes down (and stays down until "KeyUp")
		inspectShow.KeyOverride = true
		local result, cause = requestInspect(true)
		return { Result = result, Cause = cause, State = inspectState() }
	elseif a == "KeyUp" then
		inspectShow.KeyOverride = false
		return inspectState()
	elseif a == "KeyReal" then
		inspectShow.KeyOverride = nil
		return inspectState()
	elseif type(a) == "table" then
		-- (2026-11-11, weapon inspect in third person; Studio tuning) { Third = { Boom = .., Lower = .., .. } } replaces
		-- numbers of InspectConfig.Showcase.Third until { Third = false }
		local tune = a.Third
		if tune ~= nil then
			if type(tune) == "table" then
				local numbers = table.clone(inspectThirdNumbers or InspectThird.numbers() or {})
				for name, value in tune do
					numbers[name] = value
				end
				inspectThirdNumbers = numbers
			else
				inspectThirdNumbers = nil
			end
			inspectThirdCamera = -1 -- the camera's numbers are set again on the next frame
			return inspectState()
		end
		local hold = a.HoldAt
		if hold == nil then
			inspectHoldAt = nil -- released: it plays on from where it was held
			return inspectState()
		end
		if type(hold) ~= "number" or hold ~= hold then
			error("WeaponController.DevBridge Inspect: HoldAt must be a number of seconds (nil releases)", 2)
		end
		if not InspectGate.IsActive(inspectGate) then
			local result, cause = requestInspect()
			if result ~= "Start" and result ~= "Restart" then
				return { Result = result, Cause = cause, State = inspectState() }
			end
		end
		local t = math.clamp(hold, 0, inspectGate.Duration - INSPECT_HOLD_MARGIN)
		local time = now()
		inspectHoldAt = t
		InspectGate.Seek(inspectGate, t, time)
		inspectShow.Elapsed = t
		poseInspectAt(t)
		setInspectCamera(if InspectGate.CameraHeld(inspectGate, time) then 1 else 0)
		return inspectState()
	end
	error('WeaponController.DevBridge Inspect: "Start" | "Cancel" | "State" | "KeyDown" | "KeyUp" | "KeyReal" | { HoldAt = seconds? }', 2)
end

local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: any, a: any, b: any): any
		if command == "Ping" then
			return "pong"
		elseif command == "Melee" then
			-- (2026-10-14, GameplayNew quick melee) "Swing" presses Melee (returns Started / Reason too); else the state
			if a == "Swing" then
				local started, reason = tryMelee()
				local state = meleeState()
				state.Started = started
				state.Reason = reason
				return state
			end
			return meleeState()
		elseif command == "ShotProbe" then
			return shotProbeCommand(a)
		elseif command == "PredictInk" then
			-- (Chat 37) the local player's predicted ink on / off (A/B measurements); returns the state
			if type(a) == "boolean" then
				predictInk = a
			end
			return predictInk
		elseif command == "State" then
			local current = weapon
			return {
				WeaponId = weaponId,
				Equipped = current ~= nil,
				FireSeq = fireSeq,
				ActionSeq = actionSeq,
				PredictedInk = context.GetInk(),
				ServerInk = ink:GetServerInk(),
				Reticle = if current ~= nil then current:GetReticleState() else nil,
				MoveSpeed = if current ~= nil then current:GetMoveSpeed() else nil,
				Latency = simulatedLatency,
				Jitter = simulatedJitter,
				Stats = table.clone(stats),
				Renderer = ProjectileRenderer:GetStats(),
				DodgeSeq = dodgeSeq,
				Busy = if current ~= nil then current:IsBusy() else false,
				MovementLocked = movementLocked,
				AimHeld = aimHeld,
				CameraFov = cameraFov,
				TriggerOverride = triggerOverride,
				TriggerOpen = TriggerGate.IsOpen(triggerGate), -- (2026-10-08)
				-- (2026-10-07) the zoom
				Zoomed = if current ~= nil then current:IsZoomed() else false,
				Zoom = if current ~= nil then current:GetZoom() else 0,
				ZoomSpread = if current ~= nil then current:GetZoomSpreadScale() else 1,
				ZoomLook = zoomLook,
				ZoomOverride = zoomOverride,
				ZoomInput = InputController:IsDown("Zoom"),
				Inspecting = InspectGate.IsActive(inspectGate), -- (2026-10-10, gun inspect)
			}
		elseif command == "SetLatency" then
			simulatedLatency = math.clamp(if type(a) == "number" then a else 0, 0, 1)
			simulatedJitter = math.clamp(if type(b) == "number" then b else 0, 0, 0.5)
			return simulatedLatency
		elseif command == "ResetStats" then
			for key in stats do
				(stats :: any)[key] = 0
			end
			return true
		elseif command == "Trigger" then
			-- Chat 12: true/false holds or releases the trigger for scripted checks; nil = real input.
			triggerOverride = if type(a) == "boolean" then a else nil
			local probe = shotProbe
			if probe ~= nil and triggerOverride == true then
				probe.TriggerAt = os.clock() -- (Chat 37) the scripted "click"
			end
			return triggerOverride
		elseif command == "Zoom" then
			-- (2026-10-07) true / false zooms in / out like the zoom button for scripted checks; nil = real input.
			zoomOverride = if type(a) == "boolean" then a else nil
			return zoomOverride
		elseif command == "Inspect" then
			-- (2026-10-10, gun inspect) "Start" (a press: the rules apply) | "Cancel" (b = true snaps) | "State" |
			-- { HoldAt = t } (starts one if needed, then freezes the local pose t s in for captures; {} releases)
			return inspectCommand(a, b)
		elseif command == "Move" then
			-- Chat 12: world-space move input the weapon reads (dodge direction); nil = real input.
			moveOverride = if typeof(a) == "Vector3" then a else nil
			return moveOverride ~= nil
		elseif command == "Jump" then
			-- Chat 12: a jump press delivered to the weapon only (true = the weapon used it).
			local current = weapon
			if current == nil then
				return false
			end
			local used = current:HandleJumpPressed()
			if used then
				applyPresentation(current)
			end
			return used
		elseif command == "Slot" then
			-- Wave H (Chat 32): switch to slot `a` like a 1 / 2 / 3 press (true = requested).
			return selectSlot(if type(a) == "number" then a else 1)
		elseif command == "Cycle" then
			return cycleSlot(if type(a) == "number" then a else 1)
		elseif command == "Reload" then
			return startReload(now(), false)
		elseif command == "Arsenal" then
			local state = arsenal:Get()
			if state == nil then
				return nil
			end
			local ammo: { number } = {}
			for index = 1, WeaponSlots.Count do
				table.insert(ammo, Arsenal.GetAmmo(state, index))
			end
			local reload = state.Reload
			return {
				Active = state.Active,
				Items = { state.Slots[1].ItemId, state.Slots[2].ItemId, state.Slots[3].ItemId },
				Ammo = ammo,
				MagSize = Arsenal.GetMagSize(state),
				ReadyAt = state.ReadyAt,
				Reloading = reload ~= nil,
				ReloadEndsAt = if reload ~= nil then reload.End else nil,
				Server = serverView(),
				Settled = arsenal:IsSettled(roundTrip()),
				Equipped = weaponId,
				SwitchSeq = switchSeq,
				ReloadSeq = reloadSeq,
				PredictedInk = context.GetInk(),
			}
		end
		error("WeaponController.DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = script
	maid:Add(bridge)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function WeaponController:Init()
	maid:Add(InputController.FirePressed:Connect(function()
		-- (2026-10-08) a fresh press while alive pulls the trigger; Fire held over from a splat does not
		local open = TriggerGate.Press(triggerGate, CharacterController:IsAlive(), InputController:IsPhysicalPress("Fire"))
		local current = weapon
		if current ~= nil and triggerOverride == nil and open and InputController:GetContext() == "Gameplay" then
			current:BeginPrimary()
		end
		cancelInspect("Fire") -- (2026-10-10, gun inspect) the shot still happens this frame: the gun snaps into the hold
	end))
	maid:Add(InputController.FireReleased:Connect(function()
		local current = weapon
		if current ~= nil and triggerOverride == nil then
			current:EndPrimary()
		end
	end))
	maid:Add(InputController.JumpPressed:Connect(onJumpPressed))
	-- Wave H (Chat 32): weapon slots and reload.
	maid:Add(InputController.SlotPressed:Connect(function(index: number)
		selectSlot(index)
	end))
	maid:Add(InputController.SlotCyclePressed:Connect(function(delta: number)
		cycleSlot(delta)
	end))
	maid:Add(InputController.ReloadPressed:Connect(function()
		startReload(now(), false)
	end))
	-- (2026-10-10, gun inspect) the Inspect press, and the edges that end an inspect at once (startReload and announce end
	-- it on a reload start and a slot change; the per-frame rules catch everything else)
	local inspectPressed = (InputController :: any).InspectPressed
	if inspectPressed ~= nil then
		maid:Add(inspectPressed:Connect(function()
			requestInspect(true) -- (2026-11-10) the key itself: a tap or a hold while a Showcase inspect plays
		end))
	end
	maid:Add(InputController.ZoomPressed:Connect(function()
		cancelInspect("Zoom") -- syncZoom zooms this frame as normal
	end))
	-- (2026-10-14, GameplayNew quick melee) F / R3 / MELEE once the input session adds InputController.MeleePressed (the
	-- DevBridge "Melee" "Swing" presses it until then; F stays the Special's until InputConfig moves it)
	local meleePressed = (InputController :: any).MeleePressed
	if meleePressed ~= nil then
		maid:Add(meleePressed:Connect(function()
			tryMelee()
		end))
	end
	maid:Add(InputController.SubWeaponPressed:Connect(function()
		cancelInspect("Grenade")
	end))
	maid:Add(InputController.SpecialPressed:Connect(function()
		if CharacterController:GetRecordAttribute(ATTRIBUTES.SpecialReady) == true then
			cancelInspect("Special") -- only a press that uses the special (a press before it is ready does nothing)
		end
	end))
	maid:Add(InputController.MapPressed:Connect(function()
		cancelInspect("Map")
	end))
	local formChanged = (MovementController :: any).FormChanged
	if formChanged ~= nil then
		maid:Add(formChanged:Connect(function()
			cancelInspect("Form")
		end))
	end
	maid:Add(CharacterController.CharacterRemoving:Connect(function()
		cancelInspect("Respawn")
	end))
	maid:Add(CharacterController.RecordAttributeChanged:Connect(function(name: string, value: any)
		if name == ATTRIBUTES.Ink and type(value) == "number" then
			ink:SetServerInk(value)
		elseif name == ATTRIBUTES.HP and type(value) == "number" then
			-- (2026-11-10, weapon inspect build) taking damage ends the Showcase inspect (a blend back into the hold)
			local last = inspectShow.HP
			inspectShow.HP = value
			if last ~= nil and value < last and inspectShow.Preset ~= nil then
				cancelInspect("Hit")
			end
		end
	end))
	maid:Add(CharacterController.CharacterAdded:Connect(function()
		inspectShow.HP = nil -- (2026-11-10) a new life: no drop to read from the last one
		ink:Reset()
		local value = CharacterController:GetRecordAttribute(ATTRIBUTES.Ink)
		if type(value) == "number" then
			ink:SetServerInk(value)
		end
		-- Wave H: a new life starts with full magazines on slot 1 (the server does the same).
		arsenal:Respawn()
		pendingAutoReload = nil
		returnSlot = nil
		cancelInspect("Respawn") -- (2026-10-10, gun inspect)
	end))
	maid:Add(Net.Client.On("ShotFired", onShotFired))
	-- Chat 25: the server batches shots (ShotsFired); each decoded shot is a regular ShotFired.
	maid:Add(Net.Client.On("ShotsFired", function(payload: any)
		if type(payload) == "table" then
			for _, shot in ShotCodec.Decode(payload.Data) do
				onShotFired(shot)
			end
		end
	end))
	maid:Add(Net.Client.On("AimSnapshots", onAimSnapshots))
	-- (2026-10-14, admin dashboard N2) the Explosive power's blasts (WeaponService.AdminBlast): the Ink RPG's fireball
	maid:Add(AdminTuning.watchBlasts(function(record: Instance, position: Vector3)
		local color = ownerColor(record:GetAttribute(ATTRIBUTES.PaintOwnerId))
		pcall(ProjectileRenderer.PlayExplosion, ProjectileRenderer, position, color, AdminTuning.BlastFxRadius)
		pcall(AudioController.Play, AudioController, "RocketBoom", position)
	end))
end

function WeaponController:Start()
	local value = CharacterController:GetRecordAttribute(ATTRIBUTES.Ink)
	if type(value) == "number" then
		ink:SetServerInk(value)
	end
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap("WeaponController", update))
	maid:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
		unequip()
		setInspectCamera(0) -- (2026-10-10, gun inspect)
		setInspectThirdCamera(0) -- (2026-11-11, weapon inspect in third person)
	end)
	-- (audit 2026-11-14, Round 6, client_gameplay#63) the muzzle line-of-sight exclusions follow the characters list
	-- from its signals (WorldQuery.Watch) instead of a refresh every second: the same list, never up to 1 s stale
	maid:Add(getQuery():Watch())
	installDevBridge()
end

function WeaponController:Stop()
	maid:Cleanup()
end

function WeaponController:GetWeapon(): Combat.WeaponClient?
	return weapon :: any
end

function WeaponController:GetReticleState(): ReticleState?
	local current = weapon
	return if current ~= nil then current:GetReticleState() else nil
end

function WeaponController:IsBusy(): boolean
	local current = weapon
	return current ~= nil and current:IsBusy()
end

function WeaponController:GetPredictedInk(): number
	return context.GetInk()
end

function WeaponController:GetStats(): Stats
	return table.clone(stats)
end

-- (2026-10-10, gun inspect) True while the local gun inspect plays (InspectChanged reports every start and end).
function WeaponController:IsInspecting(): boolean
	return InspectGate.IsActive(inspectGate)
end

------------------------------------------------------------------------------------------------
-- Wave H (Chat 32): slots and magazines (HUD: Chat 34; loadout screens: Chat 33)
------------------------------------------------------------------------------------------------

-- The predicted active slot (1 Primary, 2 Secondary, 3 Utility).
function WeaponController:GetActiveSlot(): number
	local state = arsenal:Get()
	return if state ~= nil then state.Active else 1
end

-- The item id in a slot (WeaponConfig weapon or the Ink Grenade), nil when empty or unknown.
function WeaponController:GetSlotItem(slot: number): string?
	local state = arsenal:Get()
	local entry = if state ~= nil then state.Slots[slot] else nil
	return if entry ~= nil and entry.ItemId ~= "" then entry.ItemId else nil
end

-- The three slots: { Primary, Secondary, Utility, Skins } as the server equipped them.
function WeaponController:GetSlots(): WeaponSlots.SlotLoadout?
	return arsenal:GetSlots()
end

-- Rounds in the active magazine and its size (0, 0 for a slot without a magazine).
function WeaponController:GetAmmo(): (number, number)
	local state = arsenal:Get()
	if state == nil then
		return 0, 0
	end
	return Arsenal.GetAmmo(state), Arsenal.GetMagSize(state)
end

-- Whole rounds the predicted ink tank holds for the active magazine (the "30 | 75" reserve; 0 without one).
function WeaponController:GetReserve(): number
	local slot = activeSlotState()
	local magazine = if slot ~= nil then slot.Magazine else nil
	return if magazine ~= nil then Magazine.Reserve(magazine, context.GetInk()) else 0
end

function WeaponController:IsReloading(): boolean
	local state = arsenal:Get()
	return state ~= nil and state.Reload ~= nil
end

-- Server time the running reload ends (nil when none).
function WeaponController:GetReloadEndsAt(): number?
	local state = arsenal:Get()
	local reload = if state ~= nil then state.Reload else nil
	return if reload ~= nil then reload.End else nil
end

-- Inside the switch time of the last slot switch.
function WeaponController:IsSwitching(): boolean
	local state = arsenal:Get()
	return state ~= nil and now() < state.ReadyAt
end

-- The utility throwable (Ink Grenade) is the active slot and in hand (SubSpecialController throws it).
function WeaponController:IsThrowableReady(): boolean
	local state = arsenal:Get()
	local slot = if state ~= nil then Arsenal.GetSlot(state) else nil
	return state ~= nil and slot ~= nil and slot.Kind == "Throwable" and (Arsenal.IsReady(state, now()))
end

-- Switches to slot 1-3 like a 1 / 2 / 3 press (UI slot buttons); true when the switch was requested.
function WeaponController:SelectSlot(slot: number): boolean
	if type(slot) ~= "number" then
		error("WeaponController:SelectSlot: slot must be a number", 2)
	end
	return selectSlot(slot)
end

-- The name Chat 34's HUD slot buttons call (same as SelectSlot).
function WeaponController:SwitchSlot(slot: number): boolean
	if type(slot) ~= "number" then
		error("WeaponController:SwitchSlot: slot must be a number", 2)
	end
	return selectSlot(slot)
end

function WeaponController:CycleSlot(delta: number): boolean
	return cycleSlot(if delta < 0 then -1 else 1)
end

-- Reloads the active magazine like an R press; true when a reload started.
function WeaponController:Reload(): boolean
	return startReload(now(), false)
end

-- (2026-10-14, GameplayNew quick melee) Swings the gun butt now when the rules allow it (MeleeMath.gate: kid form, alive,
-- Gameplay context, no Map / lock / grenade aim / charge, the cooldown over). True = a swing started.
function WeaponController:TryMelee(): boolean
	local started = tryMelee()
	return started
end

-- (2026-10-14, GameplayNew quick melee) Seconds until the next swing may start (0 = ready) and the full cooldown.
function WeaponController:GetMeleeCooldown(): (number, number)
	return MeleeMath.cooldownLeft(melee.LastStart, now(), MeleeConfig.Cooldown), MeleeConfig.Cooldown
end

-- After a grenade thrown from the utility slot: back to the slot it was picked from
-- (Framework.Slots.ReturnAfterThrow). True when a switch was requested.
function WeaponController:ReturnFromThrow(): boolean
	local target = returnSlot
	if target == nil or not FRAMEWORK.Slots.ReturnAfterThrow then
		return false
	end
	returnSlot = nil
	return selectSlot(target)
end

return WeaponController
