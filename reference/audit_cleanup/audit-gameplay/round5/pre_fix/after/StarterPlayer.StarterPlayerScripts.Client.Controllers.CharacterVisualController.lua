--!strict
--[[
	CharacterVisualController — the client-side visual puppet of EVERY combatant (players and bots,
	local and remote). Documentation/ARCHITECTURE.md §9: the gameplay character is an invisible
	collider; what players see is a puppet that follows the replicated root and the replicated
	CharacterState. Animation never decides gameplay.
	Each puppet holds the model of its combatant's equipped weapon (record attribute WeaponId ->
	Puppet:SetWeaponModel, ReplicatedStorage.WeaponModels: the Ivory arsenal guns).
	Wave H (Chat 32): the held model is the ACTIVE slot's item (Weapon<ActiveSlot>, the grenade too),
	the whole model (its Ivory and Dark MeshParts are the two halves of one gun; the slot's skin id is
	passed along for future skins); the local player's puppet follows WeaponController's predicted slot
	(SetHeldWeapon). Kid puppets wear the ink backpack (the server's runtime clone
	ReplicatedStorage.InkBackpack of Workspace.InkBackpack, CharacterVisualConfig.Backpack) instead of the
	code-built tank: every part as authored, the liquid in the ink colour at the tank level.

	Owner: Chat 18 (puppets), Chat 18B (avatars). Data flow per combatant:
	  ReplicatedStorage.Combatants.<Id> (State, PaintOwnerId, Ink/MaxInk, HP, SpecialReady,
	  SpawnProtected) + character Model (attribute CombatantId) with its HumanoidRootPart
	  -> Binder (pairs them, hides the gameplay character locally)
	  -> Puppet (pooled squid rig + gear) whose kid form is the combatant's own Roblox avatar: a clone
	     of ReplicatedStorage.Avatars.<Id> (server AvatarService), the Default template while it
	     loads, a local Mannequin if neither exists — animated by Shared/Characters/PuppetAnimator +
	     KidPoser, retargeted onto the avatar's R15 joints by AvatarRig
	  -> one workspace:BulkMoveTo per frame for every puppet part.
	The local player's puppet uses MovementController's predicted state (when available) for
	locomotion states, so its form swap is instant without a server round trip.
	Team outlines (TeamOutline, client only; wave H rules by Chat 36): in the gameplay match phases
	every puppet is the local player's Enemy (red, only where in view; a brief red fill on each hit
	from CombatFeedback or FlashHit) or Ally (a green outline drawn through the map ONLY while the
	teammate is hidden: TeamOutline/Tracker tests teammates from the camera at 10 Hz with hysteresis);
	the local player has none. The tracker also keeps the puppets within the Highlight budget (nearest
	first). Colours follow the ColorblindInks setting (TeamOutline.palette). (Chat 38) No outlines at all
	on display puppets, nor on any puppet while the local player is not deployed in a live round (Player
	attribute Deployed / MatchPhase: TeamOutline.shown -> relation "Muted").
	(Chat 48, user request 2026-10-05: no stutter at round start) A new avatar costs the client a clone
	(~3-5 ms) and, far more, its entry into the Workspace (10-18 ms; leaving costs 8-15 ms), so idle avatar
	clones and released puppets wait hidden IN the Workspace (CharacterVisuals.<Avatar.Prewarm.Folder>) and a
	bind / release only moves them. The next round's prebuilt bot looks (AvatarService "Staged<n>" templates,
	ready during the results and the vote) are cloned ahead (AvatarPrewarm: at most one per Interval) and
	enter the Workspace a few instances per frame (AvatarKid cache Step, Heartbeat); their bots take the SAME
	template instance renamed, so the puppet finds the clone at the Intro. Clones of templates that leave the
	folder are dropped the same way (spread). Puppets are built ahead after Start (Pool.Prewarm, one per frame).

	Public API (additive; see Documentation/handoffs/18-characters.md and 18b-avatars.md):
	  PuppetAdded / PuppetRemoving: Signal<(combatantId, Model)>
	  Burst: Signal<(combatantId, position: Vector3, inkColor: Color3)>     -- death burst hook (FX)
	  FormChanged: Signal<(combatantId, form: "Kid" | "Squid")>              -- squid_in / squid_out
	  AnimationEvent: Signal<(combatantId, event: string, data: {[string]: any}?)>  -- "Jumped", "Landed", "Spawned"
	  :GetPuppet(id): Model?            :GetAttachment(id, name): Attachment?
	  :PlayAction(id, action, data?)    :SetAim(id, yaw, pitch)    :SetEmote(id, emote)
	  :SetPlaceholderWeaponVisible(id, visible)   :SetQuality(level)   :GetStats()
	  :FlashHit(id)                     (the local player's predicted hit on an enemy)
	  :CreateDisplayPuppet(options): DisplayPuppet   (results podium, menus; options.CombatantId /
	   options.UserId show that combatant's / user's avatar)
	(weapon showroom, 2026-10-08: LobbyController.Showroom's display character) a DisplayPuppet also has
	PlayAction(action, data?) and SetAim(yaw?, pitch?) (the match's cosmetic actions and upper-body aim, straight to its
	Puppet / PuppetAnimator), SetWeapon(weaponId?, skin?) (swaps the held model: Puppet:SetWeaponModel),
	SetWeaponOffset(offset?) (a procedural pose of the held gun about its box centre, applied to the gun's entries in
	the frame's bulk move: the showroom's draw / inspect / reload) and GetAttachment(name) ("Muzzle" = the held gun's
	Grip.Muzzle). (2026-10-12, lobby plate) SetState(KidGround | KidAir): the walking lobby avatars (LobbyWalk). They act only while that handle's puppet is still on display. Existing callers (lobby avatar, results
	podium) never call them, so nothing changes for them.
	(2026-10-10, CameraView setting) In first person (CameraController:GetFirstPersonBlend() >= FirstPerson HideAt) the
	local puppet's kid is hidden from its own camera but still posed (Puppet.FirstPersonHidden), so the head / chest
	attachments keep following the body; its held gun stays visible in front of the camera (ViewGun, placed on
	CameraController.Rendered), so the Muzzle - where muzzle FX and shot trails start - is the barrel on screen.
	(match end build, helper C, 2026-10-09; reference/match_end/CONTRACT.md §8) :SetLiveHidden(hidden) / :IsLiveHidden():
	while hidden, every LIVE puppet (players and bots, the local one too) draws nothing on this client: each is stepped
	with a frame context whose camera is LiveHiddenEye, far past the cull distance, so its animator keeps running
	(deaths, swells, respawns resolve as usual) while the puppet is culled (no parts, no outline, ghost or mound). Shown
	again, a puppet shows what its animator says: a splatted one stays hidden. GetAttachment gives nil for them meanwhile,
	so name tags, enemy bars and FX anchors leave them. Display puppets are untouched (the round-end show's stage).
	(2026-10-10, gun inspect; reference/gun_inspect, stream A) LIVE puppets play the mid-match gun inspect:
	PlayAction(id, "Inspect", { Elapsed? }) / PlayAction(id, "InspectEnd", { Snap? }) (WeaponController, for the local
	player) and, for every other combatant, the record attribute InspectEndsAt (ServerTime): played from
	Duration - (InspectEndsAt - now), nil or past ends it. The animator's Kid.InspectGun turns the held gun in the hand
	with the showroom's gun-pose code (applyGunPose, pivot InspectMotion.PivotAt) on the entries each live puppet's Step
	wrote (not while SetLiveHidden). :GetInspect(id) reads it.
	(2026-10-12, live fix "streaming pop"; reference/live_fix_streaming) A puppet bound again shortly after its character was
	lost pops (PlaySpawn) only when the combatant's record shows its life ended in between (SpawnPop: a death, a despawn,
	the record gone), no longer when a living combatant's root streamed out and back in (the server now keeps character
	models Persistent too). :GetSpawnPopStats() counts the rebinds that popped / were skipped.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AvatarRig = require(ReplicatedStorage.Shared.Characters.AvatarRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local InspectMotion = require(ReplicatedStorage.Shared.Characters.InspectMotion)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow) -- (2026-11-10, weapon inspect build)
local MeleeConfig = require(ReplicatedStorage.Shared.Config.MeleeConfig) -- (2026-10-14, GameplayNew quick melee)
local MeleeMotion = require(ReplicatedStorage.Shared.Characters.MeleeMotion) -- (2026-10-14, GameplayNew quick melee)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local KidPoser = require(ReplicatedStorage.Shared.Characters.KidPoser)
local Mannequin = require(ReplicatedStorage.Shared.Characters.Mannequin)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PuppetAnimator = require(ReplicatedStorage.Shared.Characters.PuppetAnimator)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local Types = require(ReplicatedStorage.Shared.Types.Core)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)

local AvatarKid = require(script.AvatarKid)
local AvatarPrewarm = require(script.AvatarPrewarm)
local AvatarSource = require(script.AvatarSource)
local Binder = require(script.Binder)
local InkColors = require(script.InkColors)
local Puppet = require(script.Puppet)
local PuppetPool = require(script.PuppetPool)
local SpawnPop = require(script.SpawnPop) -- (2026-10-12, live fix "streaming pop")
local TeamOutline = require(script.TeamOutline)
local OutlineTracker = require(script.TeamOutline.Tracker)

local CameraController = require(script.Parent.CameraController) -- (2026-10-10) first person: GetFirstPersonBlend
local FirstPerson = require(script.Parent.CameraController.FirstPerson)
local ViewGun = require(script.ViewGun) -- (2026-10-10) the held gun in first person
local FpsViewModel = require(script.FpsViewModel) -- (2026-11-03, FPS template port) the template's first-person arms
local MovementController = require(script.Parent.MovementController)
local SettingsController = require(script.Parent.SettingsController)
local FxQuality = require(script.Parent.FXController.Quality) -- (audit 2026-11-13, cg#8) the shared "Auto" (pure)

type Puppet = Puppet.Puppet
type Binding = Binder.Binding

export type EmoteKind = KidPoser.EmoteKind
export type Action = PuppetAnimator.Action
export type Quality = "Low" | "Medium" | "High"

export type DisplayOptions = {
	CFrame: CFrame, -- where the feet stand, facing its LookVector
	Color: Color3?, -- ink colour (default: PaintOwnerId colour, else neutral)
	PaintOwnerId: number?,
	CombatantId: number?, -- show this combatant's avatar (default: the Default avatar)
	UserId: number?, -- ... or the avatar of the combatant with this UserId
	Seed: number?, -- unused since avatars (kept for compatibility)
	Emote: EmoteKind?,
	Form: ("Kid" | "Squid")?,
	Parent: Instance?, -- default: the CharacterVisuals folder (a WorldModel works too)
	WeaponId: string?, -- the weapon model it holds (default: the CombatantId's equipped weapon)
	Skin: string?, -- wave H: the held model's skin id (future skins; default: the combatant's)
	BackpackSkin: string?, -- wave H: the backpack's skin id (future skins; default: the primary's)
	-- (2026-10-18, lobby camera) true: holds nothing (no gun model, no placeholder) and the arms hang and swing
	-- (KidPoser Unarmed); WeaponId / Skin are ignored. The lobby plate's walkers (LobbyController.LobbyWalk).
	Unarmed: boolean?,
}

export type DisplayPuppet = {
	Model: Model,
	SetCFrame: (self: DisplayPuppet, cframe: CFrame) -> (),
	SetEmote: (self: DisplayPuppet, emote: EmoteKind) -> (),
	SetColor: (self: DisplayPuppet, color: Color3) -> (),
	SetForm: (self: DisplayPuppet, form: "Kid" | "Squid") -> (),
	-- (Chat 38) which avatar it shows: "Own" (the combatant's / user's template), "Default" (that one is
	-- still loading) or "Mannequin"; refreshed whenever a template arrives or changes
	GetSelection: (self: DisplayPuppet) -> string,
	-- (weapon showroom, 2026-10-08) the showroom's display character (see the header)
	PlayAction: (self: DisplayPuppet, action: Action, data: { [string]: any }?) -> (),
	SetAim: (self: DisplayPuppet, yaw: number?, pitch: number?) -> (), -- world yaw / pitch (radians); nil = body facing
	SetWeapon: (self: DisplayPuppet, weaponId: string?, skin: string?) -> (),
	SetWeaponOffset: (self: DisplayPuppet, offset: CFrame?) -> (), -- nil / identity = the gun as the hand holds it
	GetAttachment: (self: DisplayPuppet, name: string) -> Attachment?,
	-- (2026-10-12, lobby plate) a walking display puppet's state: CharacterState KidGround / KidAir only (LobbyWalk: its
	-- walker's jumps and falls); anything else is ignored (SetForm picks Kid / Squid)
	SetState: (self: DisplayPuppet, stateId: number) -> (),
	Destroy: (self: DisplayPuppet) -> (),
}

export type Stats = {
	Active: number,
	Display: number,
	Pooled: number,
	Built: number,
	Parts: number,
	UpdateMs: number,
}

-- Which avatar a puppet's kid form shows: the combatant's own template, the Default template
-- (own one still loading), or the local Mannequin (no template replicated at all).
type Selection = "Own" | "Default" | "Mannequin"

type Entry = {
	Id: number,
	Puppet: Puppet,
	Binding: Binding,
	RecordState: number,
	LastHP: number?,
	Selection: Selection,
	Maid: any,
	Shielded: boolean?, -- (2026-11-07) SpawnProtected in a ForceField-look mode (applySpawnProtection)
	Shield: BasePart?, -- (2026-11-07) the ForceField-material ball around another combatant (moved every frame)
}

type DisplayInfo = { CombatantId: number?, UserId: number?, Selection: Selection }

type AimSample = { Yaw: number, Pitch: number, Time: number }

local ATTR = Keys.CombatantAttributes
local ID = CharacterState.Id
local STATS = RigContract.StatsAttributes
-- Wave H (Chat 32): record attributes that change the held model.
local HELD_ATTRIBUTES: { [string]: boolean } = {
	[ATTR.WeaponId] = true,
	[ATTR.ActiveSlot] = true,
	[ATTR.WeaponPrimary] = true,
	[ATTR.WeaponSecondary] = true,
	[ATTR.WeaponUtility] = true,
	[ATTR.SkinPrimary] = true,
	[ATTR.SkinSecondary] = true,
	[ATTR.SkinUtility] = true,
}
local POOL = CharacterVisualConfig.Pool
local LOD = CharacterVisualConfig.Lod
local AVATAR = CharacterVisualConfig.Avatar
local PREWARM = AVATAR.Prewarm
local TEMPLATE_ATTR = RigContract.TemplateAttributes
local MATCH_PHASE = Keys.MatchAttributes.MatchPhase

local AIM_FRESH_SECONDS = 1

-- (Chat 28) super-jump flights from SuperJumpEvent Launch (the kid form shows from 82 % of the flight)
type Flight = { Start: number, Land: number }
local flights: { [number]: Flight } = {}

local function onSuperJumpEvent(payload: any)
	if type(payload) ~= "table" or type(payload.CombatantId) ~= "number" then
		return
	end
	local id = payload.CombatantId
	if payload.Phase == "Launch" and type(payload.StartTime) == "number" and type(payload.LandTime) == "number" then
		if payload.LandTime > payload.StartTime then
			flights[id] = { Start = payload.StartTime, Land = payload.LandTime }
		end
	elseif payload.Phase == "Land" or payload.Phase == "Cancel" or payload.Phase == "Charge" then
		flights[id] = nil
	end
end

-- Flight progress 0..1 of a combatant in SuperJumpTravel, nil otherwise.
local function flightProgress(id: number, stateId: number, serverNow: number): number?
	local flight = flights[id]
	if flight == nil or stateId ~= CharacterState.Id.SuperJumpTravel then
		return nil
	end
	return math.clamp((serverNow - flight.Start) / (flight.Land - flight.Start), 0, 1)
end
-- A combatant that gets a new character within this many seconds of losing one has respawned.
local RESPAWN_WINDOW = PlayerConfig.Respawn.Time + 6
local STATS_PERIOD = 1
local HIDE_ENFORCE_PERIOD = 0.5
local RENDER_STEP_NAME = "InkwaveCharacterVisuals"

local CharacterVisualController = {
	Name = "CharacterVisualController",
	Dependencies = { "MovementController", "SettingsController" },

	PuppetAdded = Signal.new() :: Types.Signal<number, Model>,
	PuppetRemoving = Signal.new() :: Types.Signal<number, Model>,
	Burst = Signal.new() :: Types.Signal<number, Vector3, Color3>,
	FormChanged = Signal.new() :: Types.Signal<number, string>,
	AnimationEvent = Signal.new() :: Types.Signal<number, string, { [string]: any }?>,
}

-- Private state (created in Init) --------------------------------------------------------------
local maid: any = nil
local pool: PuppetPool.Pool<Puppet>? = nil
local binder: Binder.Binder? = nil
local inkColors: InkColors.InkColors? = nil
local visualsFolder: Folder? = nil
local avatarSource: AvatarSource.AvatarSource? = nil
local avatarCache: AvatarKid.Cache? = nil
local parkFolder: Folder? = nil -- (Chat 48) hidden idle avatars and released puppets, in the Workspace
local parkingOn = true -- (Chat 48) false only for a Studio A/B (DevCommand "AvatarPark"): the Chat 18B behaviour
local prewarm: AvatarPrewarm.Prewarm? = nil -- (Chat 48) prebuilt looks to clone ahead
-- (Chat 48) what binding / unbinding a puppet costs this client (DevCommand "AvatarCache"; two clock reads each)
type BindTiming = { Count: number, TotalMs: number, MaxMs: number, Recent: { { At: number, Ms: number, Id: number } } }
local bindTiming: BindTiming = { Count = 0, TotalMs = 0, MaxMs = 0, Recent = {} }
local unbindTiming: BindTiming = { Count = 0, TotalMs = 0, MaxMs = 0, Recent = {} }
local TIMING_RECENT = 32

local function noteTiming(timing: BindTiming, id: number, started: number)
	local finished = os.clock()
	local ms = (finished - started) * 1000
	timing.Count += 1
	timing.TotalMs += ms
	timing.MaxMs = math.max(timing.MaxMs, ms)
	local recent = timing.Recent
	if #recent >= TIMING_RECENT then
		table.remove(recent, 1)
	end
	table.insert(recent, { At = finished, Ms = ms, Id = id })
end
local mannequin: Model? = nil -- last-resort local template (built on first use)
local active: { [number]: Entry } = {}
local displays: { [Puppet]: DisplayInfo } = {}
local aims: { [number]: AimSample } = {}
-- (2026-10-12, live fix "streaming pop") replaces lostAt (combatant id -> os.clock() when its puppet was unbound): a
-- rebind within RESPAWN_WINDOW pops only when the combatant's life ended in between, not when its root streamed back
local spawnPops = SpawnPop.new(RESPAWN_WINDOW)
-- Wave H (Chat 32): held-model overrides (SetHeldWeapon: the local player's predicted slot).
local heldOverrides: { [number]: { Item: string, Skin: string? } } = {}
local localCombatantId: number? = nil
local qualityScale = 1
local predictedState: (() -> number?)? = nil
local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}
local lastBulkCount = 0
local frameContext: Puppet.FrameContext = {
	CameraPosition = Vector3.zero,
	QualityScale = 1,
	Parts = bulkParts,
	CFrames = bulkCFrames,
	Count = 0,
}
local statTime = 0
local statFrames = 0
local statMs = 0
local lastUpdateMs = 0
local hideTimer = 0
local nextDisplaySeed = 0
local viewportContexts: { [Puppet]: Puppet.FrameContext } = {}
-- (weapon showroom, 2026-10-08) DisplayPuppet:SetWeaponOffset: a procedural pose of a display puppet's held gun, turned
-- about the gun's box centre (Center, in the grip's frame) on top of the hand's grip.
type GunPose = { Offset: CFrame, Model: Model?, Grip: BasePart?, Parts: { [BasePart]: boolean }, Center: CFrame }
local gunPoses: { [Puppet]: GunPose } = {}
-- (2026-10-10, gun inspect) the live puppets' inspect gun poses (made on a puppet's first inspect, dropped on unbind)
local inspectPoses: { [Puppet]: GunPose } = {}
local outlinesActive = false -- a gameplay match phase (TeamOutline.isActivePhase)
local outlineTracker: OutlineTracker.Tracker? = nil -- (Chat 36) hidden teammates + Highlight budget
local outlinePalette: TeamOutline.Palette = TeamOutline.palette(false) -- (Chat 36) ColorblindInks
-- (match end build, 2026-10-09) SetLiveHidden: the live puppets' frame context while hidden (its camera is far past
-- the cull distance, so every live puppet culls itself; nothing is ever appended to it)
local liveHidden = false
local LIVE_HIDDEN_EYE = Vector3.new(0, 1e6, 0)
local hiddenContext: Puppet.FrameContext = {
	CameraPosition = LIVE_HIDDEN_EYE,
	QualityScale = 1,
	Parts = {},
	CFrames = {},
	Count = 0,
}
-- Studio-only freeze frame (DevCommand) for deterministic screenshots of transient poses.
local frozen = false
local freezeTrigger: { Event: string, Delay: number, Id: number?, Countdown: number? }? = nil
-- (Chat 37) Studio diagnostics (DevCommand "Profile"): seconds per part of the render step while a table.
local controllerProfile: { [string]: number }? = nil

-- Helpers ----------------------------------------------------------------------------------------

local function recordNumber(record: Instance, name: string): number?
	local value = record:GetAttribute(name)
	if type(value) == "number" and value == value then
		return value
	end
	return nil
end

local function recordState(record: Instance): number
	local value = record:GetAttribute(ATTR.State)
	if CharacterState.IsValidId(value) then
		return value :: number
	end
	return ID.None
end

local function inkColorFor(record: Instance): Color3
	local owner: number = recordNumber(record, ATTR.PaintOwnerId) or 0
	if owner == 0 then
		-- Not assigned an owner yet: team colours double as owners in team modes.
		owner = recordNumber(record, ATTR.TeamId) or 0
	end
	local colors = inkColors
	if colors == nil then
		return InkColors.fallback(owner)
	end
	return colors:Get(owner)
end

local function applyInk(entry: Entry)
	local record = entry.Binding.Record
	local ink = recordNumber(record, ATTR.Ink)
	local maxInk = recordNumber(record, ATTR.MaxInk) or 100
	if ink ~= nil and maxInk > 0 then
		entry.Puppet.Animator:SetInkFill(ink / maxInk)
	end
end

-- The state the puppet shows: the local player's predicted locomotion state when the movement
-- controller provides one; server-owned states (death, specials, super jump, rolls) always come
-- from the record.
local function displayedState(entry: Entry): number
	local fromRecord = entry.RecordState
	if entry.Puppet.IsLocal and predictedState ~= nil then
		local recordInfo = CharacterState.Info[fromRecord]
		if recordInfo ~= nil and (recordInfo.ClientRequestable or fromRecord == ID.None) then
			local ok, predicted = pcall(predictedState :: () -> number?)
			if ok and CharacterState.IsValidId(predicted) then
				local predictedInfo = CharacterState.Info[predicted :: number]
				if predictedInfo.ClientRequestable and recordInfo.Alive then
					return predicted :: number
				end
			end
		end
	end
	return fromRecord
end

local function localMannequin(): Model
	local existing = mannequin
	if existing ~= nil then
		return existing
	end
	local built = Mannequin.build()
	mannequin = built
	return built
end

--[[
	Gives `puppet` the best avatar available for a combatant (or a user): its own template, else the
	Default template, else the local Mannequin. Never the old squidkid.
]]
local function applyTemplate(puppet: Puppet, combatantId: number?, userId: number?): Selection
	local source = avatarSource
	if source ~= nil then
		if userId ~= nil and combatantId == nil then
			local byUser = source:FindByUserId(userId)
			if byUser ~= nil and puppet:SetTemplate(byUser) then
				return "Own"
			end
		end
		local template, selection = source:Get(combatantId)
		if template ~= nil and puppet:SetTemplate(template) then
			return if selection == "Own" then "Own" else "Default"
		end
		if selection == "Own" then
			-- an unusable own template (never expected): the Default one, if any
			local default = source:Get(nil)
			if default ~= nil and puppet:SetTemplate(default) then
				return "Default"
			end
		end
	end
	puppet:SetTemplate(localMannequin())
	return "Mannequin"
end

-- Team outlines -----------------------------------------------------------------------------------

-- (Chat 38) Outlines at all: only while the local player is deployed in a live round (TeamOutline.shown).
local function outlinesShown(): boolean
	local player = Players.LocalPlayer
	local deployed = if player ~= nil then player:GetAttribute(Keys.PlayerAttributes.Deployed) else nil
	return TeamOutline.shown(deployed, outlinesActive)
end

-- Every bound combatant's relation to the local player (TeamOutline.classify).
local function refreshRelations()
	local id = localCombatantId
	local localRecord = if id ~= nil and binder ~= nil then (binder :: Binder.Binder):GetRecord(id) else nil
	local localTeam = if localRecord then localRecord:GetAttribute(ATTR.TeamId) else nil
	local shown = outlinesShown()
	for _, entry in active do
		local team = entry.Binding.Record:GetAttribute(ATTR.TeamId)
		entry.Puppet:SetRelation(TeamOutline.classify(entry.Puppet.IsLocal, outlinesActive, localTeam, team, shown))
	end
end

local function flashHit(victimId: any)
	local entry = if type(victimId) == "number" then active[victimId] else nil
	if entry then
		entry.Puppet:FlashHit()
	end
end

-- The server confirmed one of the local player's hits (DamageService CombatFeedback).
local function onCombatFeedback(payload: any)
	if type(payload) == "table" and payload.Blocked ~= true and type(payload.Amount) == "number" and payload.Amount > 0 then
		flashHit(payload.VictimId)
	end
end

-- The equipped weapon of a combatant record (its held model), nil when none. Wave H (Chat 32): the
-- active slot's item (Weapon<Slot>, the Ink Grenade included) and its skin; the legacy WeaponId before
-- the slot attributes exist.
local function weaponOf(record: Instance?): (string?, string?)
	if record == nil then
		return nil, nil
	end
	local slot = WeaponSlots.NameOf(record:GetAttribute(ATTR.ActiveSlot))
	if slot ~= nil then
		local item = record:GetAttribute(WeaponSlots.WeaponAttribute(slot))
		if type(item) == "string" then
			local skin = record:GetAttribute(WeaponSlots.SkinAttribute(slot))
			return if item ~= "" then item else nil, if type(skin) == "string" and skin ~= "" then skin else nil
		end
	end
	local value = record:GetAttribute(ATTR.WeaponId)
	return if type(value) == "string" and value ~= "" then value else nil, nil
end

-- Wave H: the backpack's skin id follows the primary weapon's (future skins).
local function packSkinOf(record: Instance?): string?
	local skin = if record ~= nil then record:GetAttribute(ATTR.SkinPrimary) else nil
	return if type(skin) == "string" and skin ~= "" then skin else nil
end

-- Wave H: the runtime backpack template (the server's clone of Workspace.InkBackpack), if any.
local function backpackTemplate(): Model?
	local template = ReplicatedStorage:FindFirstChild(CharacterVisualConfig.Backpack.Template)
	return if template ~= nil and template:IsA("Model") then template else nil
end

-- Wave H: the held model of a bound puppet — the local override (WeaponController's predicted slot)
-- or the record's active slot.
local function applyHeld(entry: Entry)
	local override = heldOverrides[entry.Id]
	if override ~= nil then
		entry.Puppet:SetWeaponModel(if override.Item ~= "" then override.Item else nil, override.Skin)
		return
	end
	entry.Puppet:SetWeaponModel(weaponOf(entry.Binding.Record))
end

local function applyBackpack(entry: Entry)
	entry.Puppet:SetBackpack(backpackTemplate(), packSkinOf(entry.Binding.Record))
end

-- (2026-11-07, FFA spawn protection; the user's pick "Roblox force field bubble") CharacterVisualConfig.Spawn.ForceField:
-- the modes that show spawn protection as a force-field bubble instead of the white flash, and its look.
local FORCE_FIELD: any = (CharacterVisualConfig.Spawn :: any).ForceField or {}
local FORCE_FIELD_COLOR: Color3 = if typeof(FORCE_FIELD.Color) == "Color3" then FORCE_FIELD.Color else Color3.fromRGB(120, 200, 255)
local FORCE_FIELD_SIZE: number = if type(FORCE_FIELD.BubbleSize) == "number" then FORCE_FIELD.BubbleSize else 7.5
local FORCE_FIELD_LIFT = Vector3.new(0, if type(FORCE_FIELD.BubbleLift) == "number" then FORCE_FIELD.BubbleLift else 0, 0)

local function forceFieldMode(): boolean
	if FORCE_FIELD.Enabled ~= true or type(FORCE_FIELD.Modes) ~= "table" then
		return false
	end
	local modeId = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId)
	return type(modeId) == "string" and FORCE_FIELD.Modes[modeId] == true
end

local function applySpawnProtection(entry: Entry)
	local value = entry.Binding.Record:GetAttribute(ATTR.SpawnProtected)
	local protected: boolean? = if type(value) == "boolean" then value else nil
	-- (2026-11-07) in a ForceField-look mode the bubble replaces the flash while protected (false, not nil: nil would
	-- fall back to the inferred respawn flash). Another combatant gets a ball of ForceField material around it (a Roblox
	-- ForceField instance draws nothing on a puppet: not a Humanoid character); the local player's own protection shows
	-- on the first-person arms instead (onCameraRendered -> FpsViewModel.SetShield).
	local shielded = protected == true and forceFieldMode()
	entry.Puppet.Animator:SetSpawnProtected(if shielded then false else protected)
	entry.Shielded = shielded
	local wantsBall = shielded and not entry.Puppet.IsLocal
	local ball = entry.Shield
	if wantsBall and ball == nil then
		local part = Instance.new("Part")
		part.Name = "SpawnShield"
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(FORCE_FIELD_SIZE, FORCE_FIELD_SIZE, FORCE_FIELD_SIZE)
		part.Material = Enum.Material.ForceField
		part.Color = FORCE_FIELD_COLOR
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Massless = true
		local root = entry.Binding.Root
		part.CFrame = CFrame.new(root.Position + FORCE_FIELD_LIFT)
		part.Parent = entry.Puppet.Model
		entry.Shield = part
	elseif not wantsBall and ball ~= nil then
		ball:Destroy()
		entry.Shield = nil
	end
end

-- (2026-10-10, gun inspect) Another combatant's gun inspect (record attribute InspectEndsAt, ServerTime; decision
-- I2 = A) plays from elapsed = Duration - (InspectEndsAt - now), clamped to [0, Duration], so a puppet bound part-way
-- sees the rest of it. nil (the server clears it on a cancel, a shot, a reload, a switch, a zoom, death, a respawn, a
-- controls lock and at expiry) or an elapsed at Duration ends it with a blend: a no-op once the motion has finished by
-- itself (stream D, D_NOTES.md). The local character is driven by WeaponController (PlayAction "Inspect" /
-- "InspectEnd"), never by its own record.
local function applyInspect(entry: Entry)
	local puppet = entry.Puppet
	if puppet.IsLocal then
		return
	end
	local record = entry.Binding.Record
	local endsAt = recordNumber(record, ATTR.InspectEndsAt)
	-- (2026-11-10, weapon inspect build) the Showcase inspect: the held gun's preset gives the length (nil = the Classic
	-- 3 s); InspectHoldAt is the time it stands at while its player holds the key (the clock is pinned there)
	local weaponId = puppet.WeaponModelId
	local preset = InspectShow.presetFor(weaponId)
	local duration = InspectShow.duration(preset)
	local elapsed = duration
	local holdAt = recordNumber(record, ATTR.InspectHoldAt)
	if endsAt ~= nil then
		elapsed = if holdAt ~= nil
			then math.clamp(holdAt, 0, duration)
			else math.clamp(duration - (endsAt - Workspace:GetServerTimeNow()), 0, duration)
	end
	if elapsed < duration then
		puppet.Animator:PlayAction("Inspect", { Elapsed = elapsed, Preset = preset, Weapon = weaponId, Hold = endsAt ~= nil and holdAt ~= nil })
	else
		puppet.Animator:PlayAction("InspectEnd")
	end
end

-- (2026-10-14, GameplayNew quick melee) Another combatant's gun-butt swing (record attribute MeleeAt: the server time it
-- started, WeaponService/Melee) plays from now - MeleeAt; one already over is not played. The local character's swing is
-- WeaponController's (PlayAction "Melee" at the press), never its own record's.
local function applyMelee(entry: Entry)
	local puppet = entry.Puppet
	if puppet.IsLocal then
		return
	end
	local startedAt = recordNumber(entry.Binding.Record, MeleeConfig.Attribute)
	if startedAt == nil then
		return
	end
	local elapsed = math.max(Workspace:GetServerTimeNow() - startedAt, 0)
	if elapsed < MeleeMotion.Duration then
		puppet.Animator:PlayAction("Melee", { Elapsed = elapsed })
	end
end

local function onAttribute(entry: Entry, name: string)
	local record = entry.Binding.Record
	local puppet = entry.Puppet
	if name == ATTR.State then
		local previous = entry.RecordState
		entry.RecordState = recordState(record)
		spawnPops:State(entry.Id, previous, entry.RecordState) -- (2026-10-12, live fix "streaming pop")
	elseif name == ATTR.PaintOwnerId or name == ATTR.TeamId then
		puppet:SetInkColor(inkColorFor(record))
		if name == ATTR.TeamId then
			refreshRelations()
		end
	elseif name == ATTR.Ink or name == ATTR.MaxInk then
		applyInk(entry)
	elseif name == ATTR.SpecialReady then
		puppet:SetSpecialReady(record:GetAttribute(ATTR.SpecialReady) == true)
	elseif name == ATTR.SpawnProtected then
		applySpawnProtection(entry)
	elseif name == ATTR.InspectEndsAt or name == ATTR.InspectHoldAt then
		applyInspect(entry) -- (2026-10-10, gun inspect; 2026-11-10: the hold)
	elseif name == MeleeConfig.Attribute then
		applyMelee(entry) -- (2026-10-14, GameplayNew quick melee)
	elseif HELD_ATTRIBUTES[name] then
		applyHeld(entry)
		if name == ATTR.SkinPrimary then
			applyBackpack(entry)
		end
	elseif name == ATTR.HP then
		local hp = recordNumber(record, ATTR.HP)
		local last = entry.LastHP
		entry.LastHP = hp
		if hp ~= nil and last ~= nil and hp < last and hp > 0 then
			puppet.Animator:PlayAction("Flinch", { Amount = last - hp })
		end
	end
end

local function onBind(binding: Binding)
	local puppetPool = pool
	local folder = visualsFolder
	if puppetPool == nil or folder == nil then
		return
	end
	local started = os.clock()
	local puppet = puppetPool:Acquire()
	local record = binding.Record
	local entry: Entry = {
		Id = binding.Id,
		Puppet = puppet,
		Binding = binding,
		RecordState = recordState(record),
		LastHP = recordNumber(record, ATTR.HP),
		Selection = "Mannequin",
		Maid = Maid.new(),
	}
	puppet.IsLocal = localCombatantId ~= nil and binding.Id == localCombatantId
	puppet:Assign(binding.Id, displayedState(entry))
	-- (Chat 48) into the folder before the avatar (a parked puppet: a move), so a parked or pre-warmed avatar
	-- clone moves in as well instead of leaving the Workspace and entering it again with the puppet
	puppet.Model.Name = "Puppet_" .. tostring(binding.Id)
	puppet.Model.Parent = folder
	entry.Selection = applyTemplate(puppet, binding.Id)
	puppet:SetCharacter(binding.Character, binding.Root)
	puppet:SetInkColor(inkColorFor(record))
	puppet:SetOutlinePalette(outlinePalette)
	puppet:SetSpecialReady(record:GetAttribute(ATTR.SpecialReady) == true)
	applyInk(entry)
	applySpawnProtection(entry)
	applyHeld(entry)
	applyBackpack(entry)
	applyInspect(entry) -- (2026-10-10, gun inspect) bound part-way through another combatant's inspect: the rest of it
	-- respawned through a new character model: same pop + flash as a state respawn. (2026-10-12, live fix "streaming
	-- pop") only when the record shows the life ended since the puppet was lost (SpawnPop), not for a living combatant
	-- whose root streamed out and back in
	if spawnPops:Bind(binding.Id, record, entry.RecordState) then
		puppet.Animator:PlaySpawn(true)
	end
	entry.Maid:Add(record.AttributeChanged:Connect(function(name: string)
		onAttribute(entry, name)
	end))
	active[binding.Id] = entry
	refreshRelations()
	noteTiming(bindTiming, binding.Id, started) -- (Chat 48) this controller's share of the bind
	CharacterVisualController.PuppetAdded:Fire(binding.Id, puppet.Model)
end

local function onUnbind(binding: Binding)
	local entry = active[binding.Id]
	if entry == nil or entry.Binding ~= binding then
		return
	end
	active[binding.Id] = nil
	aims[binding.Id] = nil -- (audit 2026-11-12, client_gameplay#43) a remote aim sample goes with its puppet
	if entry.Shield ~= nil then
		-- (2026-11-07) the pooled puppet must not keep the spawn ForceField
		entry.Shield:Destroy()
		entry.Shield = nil
	end
	spawnPops:Unbind(binding.Id, binding.Record, recordState(binding.Record)) -- (2026-10-12, live fix "streaming pop")
	inspectPoses[entry.Puppet] = nil -- (2026-10-10, gun inspect)
	entry.Maid:Cleanup()
	local tracker = outlineTracker
	if tracker ~= nil then
		tracker:Forget(entry.Puppet)
	end
	CharacterVisualController.PuppetRemoving:Fire(binding.Id, entry.Puppet.Model)
	local puppetPool = pool
	if puppetPool then
		local started = os.clock()
		puppetPool:Release(entry.Puppet)
		noteTiming(unbindTiming, binding.Id, started) -- (Chat 48) the release: hide, park, avatar back to the cache
	end
end

local function refreshLocalFlags()
	for id, entry in active do
		entry.Puppet.IsLocal = localCombatantId ~= nil and id == localCombatantId
	end
end

local function recolorAll()
	for _, entry in active do
		entry.Puppet:SetInkColor(inkColorFor(entry.Binding.Record))
	end
end

-- A template became usable or went away: re-resolve the puppets that may show it.
local function onAvatarChanged(name: string)
	if name == RigContract.DefaultTemplateName then
		for _, entry in active do
			if entry.Selection ~= "Own" then
				entry.Selection = applyTemplate(entry.Puppet, entry.Id)
			end
		end
		for puppet, info in displays do
			if info.Selection ~= "Own" then
				info.Selection = applyTemplate(puppet, info.CombatantId, info.UserId)
			end
		end
		return
	end
	local id = tonumber(name)
	if id == nil then
		return
	end
	local entry = active[id]
	if entry then
		entry.Selection = applyTemplate(entry.Puppet, id)
	end
	for puppet, info in displays do
		if info.CombatantId == id or info.UserId ~= nil then
			info.Selection = applyTemplate(puppet, info.CombatantId, info.UserId)
		end
	end
end

-- Avatar pre-warm (Chat 48) -----------------------------------------------------------------------

-- Worth a clone ahead: still in the Avatars folder, complete, no clone cached, no puppet showing it.
local function wantsWarm(template: Model): boolean
	local source = avatarSource
	local cache = avatarCache
	if source == nil or cache == nil then
		return false
	end
	local folder = source:GetFolder()
	if folder == nil or template.Parent ~= folder or not AvatarSource.isComplete(template) or cache:Has(template) then
		return false
	end
	for _, entry in active do
		if entry.Puppet.Template == template then
			return false
		end
	end
	for puppet in displays do
		if puppet.Template == template then
			return false
		end
	end
	return true
end

-- A template became complete: a prebuilt bot look is queued for a clone ahead.
local function onTemplateReady(template: Instance)
	local planner = prewarm
	if planner ~= nil then
		planner:Offer(template)
	end
end

-- A template left the folder: its cached clones go (spread), it is never cloned ahead.
local function onTemplateGone(template: Instance)
	local planner = prewarm
	if planner ~= nil then
		planner:Withdraw(template)
	end
	local cache = avatarCache
	if cache ~= nil and template:IsA("Model") then
		cache:Forget(template :: Model)
	end
end

--[[
	Once per frame (Heartbeat): the cache's chunked Workspace entries / exits first (its frame budget), else
	at most one new clone ahead (AvatarPrewarm paces them), else one more parked puppet (Pool.Prewarm).
]]
local function maintainCache(_dt: number)
	local cache = avatarCache
	if cache == nil then
		return
	end
	if cache:IsBusy() then
		cache:Step()
		return
	end
	local planner = prewarm
	local template = if planner ~= nil then planner:Next() else nil
	if template ~= nil then
		cache:Warm(template) -- false only for a template it must not warm (forgotten, cached, unusable)
		return
	end
	local puppetPool = pool
	if puppetPool ~= nil and parkFolder ~= nil then
		local stats = puppetPool:GetStats()
		if stats.Pooled + stats.Active < POOL.Prewarm then
			puppetPool:Prewarm(stats.Pooled + 1)
		end
	end
end

type Pending = { n: number, [number]: any }

local pendingSignals: { Pending } = {}

local function queueSignal(...: any)
	table.insert(pendingSignals, table.pack(...))
end

local function dispatchEvents(id: number, puppet: Puppet, events: { PuppetAnimator.Event })
	for _, event in events do
		local trigger = freezeTrigger
		if trigger and trigger.Countdown == nil and trigger.Event == event and (trigger.Id == nil or trigger.Id == id) then
			trigger.Countdown = trigger.Delay
		end
		if event == "Died" then
			queueSignal("Burst", id, puppet:GetBurstPosition(), puppet.InkColor)
		elseif event == "FormChanged" then
			queueSignal("FormChanged", id, puppet.Animator.Shown)
		else
			local data: { [string]: any }? = nil
			local eventData = puppet.Animator.EventData
			if event == "Landed" then
				data = { Speed = eventData.LandSpeed }
			elseif event == "Footstep" then
				-- (Chat 28) the puppet's real foot contacts (FXController plays footsteps on them)
				data = { Foot = eventData.Foot, Position = eventData.FootPosition, Speed = eventData.FootSpeed }
			end
			queueSignal("AnimationEvent", id, event, data)
		end
	end
end

local function publishStats()
	local folder = visualsFolder
	local puppetPool = pool
	if folder == nil or puppetPool == nil then
		return
	end
	local stats = puppetPool:GetStats()
	folder:SetAttribute(STATS.Active, stats.Active)
	folder:SetAttribute(STATS.Pooled, stats.Pooled)
	folder:SetAttribute(STATS.Built, stats.Built)
	folder:SetAttribute(STATS.Parts, lastBulkCount)
	folder:SetAttribute(STATS.UpdateMs, math.floor(lastUpdateMs * 1000) / 1000)
end

-- (weapon showroom, 2026-10-08) A gun pose's model: the held clone (Puppet:SetWeaponModel parents it under the puppet's
-- model with its WeaponModels name), its parts and its box centre in the grip's frame. False while no gun is held.
local GUN_BOX_CORNERS = {
	Vector3.new(-1, -1, -1),
	Vector3.new(-1, -1, 1),
	Vector3.new(-1, 1, -1),
	Vector3.new(-1, 1, 1),
	Vector3.new(1, -1, -1),
	Vector3.new(1, -1, 1),
	Vector3.new(1, 1, -1),
	Vector3.new(1, 1, 1),
}

local function refreshGunPose(puppet: Puppet, pose: GunPose): boolean
	local id = puppet.WeaponModelId
	local found = if id ~= nil then puppet.Model:FindFirstChild(id) else nil
	local gun = if found ~= nil and found:IsA("Model") and found.PrimaryPart ~= nil then found else nil
	if gun == nil then
		pose.Model = nil
		pose.Grip = nil
		return false
	end
	if pose.Model == gun then
		return true
	end
	-- the parts move rigidly with the grip, so their current CFrames give the layout whatever pose they were left in
	local grip = gun.PrimaryPart :: BasePart
	local gripCFrame = grip.CFrame
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = -minV
	table.clear(pose.Parts)
	for _, item in gun:GetDescendants() do
		if item:IsA("BasePart") then
			pose.Parts[item] = true
			if item.Transparency < 1 then
				local half = item.Size / 2
				for _, corner in GUN_BOX_CORNERS do
					local point = gripCFrame:PointToObjectSpace(item.CFrame:PointToWorldSpace(half * corner))
					minV = minV:Min(point)
					maxV = maxV:Max(point)
				end
			end
		end
	end
	pose.Model = gun
	pose.Grip = grip
	pose.Center = if minV.X <= maxV.X then CFrame.new((minV + maxV) / 2) else CFrame.identity
	return true
end

-- Turns a display puppet's gun entries among [first, last] of a bulk-move list (the ones its Step just wrote) by its
-- gun pose: about the gun's centre, in the grip's frame. (2026-10-10, gun inspect) `pivotAt` (0..1, default 0) moves
-- the pivot from the centre toward the grip: the live inspect turns the gun in the hand (InspectMotion.PivotAt).
local function applyGunPose(
	puppet: Puppet,
	pose: GunPose,
	parts: { BasePart },
	cframes: { CFrame },
	first: number,
	last: number,
	pivotAt: number?
)
	if last < first or not refreshGunPose(puppet, pose) then
		return
	end
	local grip = pose.Grip
	local gripCFrame: CFrame? = nil
	for index = first, last do
		if parts[index] == grip then
			gripCFrame = cframes[index]
			break
		end
	end
	if gripCFrame == nil then
		return
	end
	local center = pose.Center
	if pivotAt ~= nil and pivotAt ~= 0 then
		center = CFrame.new(center.Position * (1 - pivotAt)) -- (2026-10-10, gun inspect)
	end
	local pivot = (gripCFrame :: CFrame) * center
	local move = pivot * pose.Offset * pivot:Inverse()
	local members = pose.Parts
	for index = first, last do
		if members[parts[index]] then
			cframes[index] = move * cframes[index]
		end
	end
end

local function newInspectPose(puppet: Puppet): GunPose
	local pose: GunPose = { Offset = CFrame.identity, Model = nil, Grip = nil, Parts = {}, Center = CFrame.identity }
	inspectPoses[puppet] = pose
	return pose
end

-- (2026-10-10, gun inspect) A live puppet's gun inspect turns its held gun like the showroom's gun pose: the animator's
-- Kid.InspectGun (identity when idle) with the held gun's lift (InspectMotion.withLift), in the hand
-- (InspectMotion.PivotAt), on the frame context's entries its Step just wrote from `first` on (none on a skipped LOD
-- frame: the parts keep the last turn).
local function applyInspectGun(puppet: Puppet, first: number)
	local turn = puppet.Animator.Kid.InspectGun
	if turn == CFrame.identity then
		return
	end
	local pose = inspectPoses[puppet] or newInspectPose(puppet)
	pose.Offset = InspectMotion.withLift(turn, puppet.WeaponModelId)
	local count = frameContext.Count
	applyGunPose(puppet, pose, frameContext.Parts, frameContext.CFrames, first, count, InspectMotion.PivotAt)
end

-- (2026-10-10, user request: "add the gun to first person view") In first person the local puppet's own held gun
-- is placed in front of the camera right after the camera is written (CameraController.Rendered), before the
-- weapons' frame (Camera + 2) reads its Muzzle; Puppet.PlaceViewGun gives the parts, ViewGun the Grip.
local viewGun = ViewGun.new()
-- (2026-11-03, FPS template port; reference/fps_template/CHANGES.md) the FPS System template's arms + animations carry
-- the held gun in first person (FpsViewModel); guns without a rig keep ViewGun. Sounds go through AudioController,
-- the opt-in template recoil through the camera (both required late: no load-order change).
local fpsView = FpsViewModel.new({
	PlayCue = function(cue: string)
		(require(script.Parent.AudioController) :: any):Play(cue)
	end,
	AddLook = function(yawDelta: number, pitchDelta: number)
		CameraController:AddLook(yawDelta, pitchDelta)
	end,
	SetFovKick = function(degrees: number?)
		CameraController:SetFovKick("FpsRecoil", degrees)
	end,
	-- the predicted reload (WeaponController requires this module at load, so it is reached at run time)
	GetReloadEndsAt = function(): number?
		return (require(script.Parent.WeaponController) :: any):GetReloadEndsAt()
	end,
	Warm = true, -- both rigs built a few seconds after boot: their animations are loaded before the first draw
	-- (2026-11-11, first-person polish) the fire button, so the run carry comes up on the very frame it goes down
	-- (InputController required late, like the others above)
	IsTriggerDown = function(): boolean
		local input = require(script.Parent.InputController) :: any
		return input:IsDown("Fire") == true and input:GetContext() == "Gameplay"
	end,
})
local viewParts: { BasePart } = {}
local viewCFrames: { CFrame } = {}
local viewCount = 0
local viewParams = RaycastParams.new()
viewParams.FilterType = Enum.RaycastFilterType.Exclude
viewParams.IgnoreWater = true
viewParams.RespectCanCollide = true

-- (2026-11-10, weapon inspect build) What the first-person arms rig needs of a Showcase inspect (one table, re-used):
-- the animator's clock, how much of the motion is on screen, its preset and the hold's sway. nil = none.
local showState: FpsViewModel.ShowInput = { Elapsed = 0, Fade = 0, Preset = "", Sway = 0, SwayT = 0 }
local function showInput(kid: any): FpsViewModel.ShowInput?
	if not (kid.InspectFade > 0) or kid.InspectPreset == "" then
		return nil
	end
	showState.Elapsed = kid.InspectElapsed
	showState.Fade = kid.InspectFade
	showState.Preset = kid.InspectPreset
	showState.Sway = kid.InspectSway
	showState.SwayT = kid.InspectSwayT
	return showState
end

-- (2026-11-10, weapon inspect build, decision D12) The local avatar's arm colour for the first-person arms (nil: not
-- known: the rig uses its default skin tone).
local function skinColorOf(puppet: Puppet): Color3?
	local avatar = (puppet :: any).Avatar
	local model = if avatar ~= nil then avatar.Model else nil
	if model == nil then
		return nil
	end
	local arm = model:FindFirstChild("Right Arm") or model:FindFirstChild("RightLowerArm") or model:FindFirstChild("RightHand")
	return if arm ~= nil and arm:IsA("BasePart") then arm.Color else nil
end

local function onCameraRendered(cameraCFrame: CFrame, dt: number)
	local id = localCombatantId
	local entry = if id ~= nil then active[id] else nil
	local puppet = if entry ~= nil then entry.Puppet else nil
	local length = if puppet ~= nil then puppet:GetGunLength() else nil
	-- (2026-11-03, squid first person) a squid in first person holds nothing: no gun, no arms (KidVisible = the kid form)
	if entry == nil or puppet == nil or length == nil or liveHidden or frozen or not puppet.FirstPersonHidden or puppet.Culled
		or not puppet.Animator.KidVisible
	then
		ViewGun.reset(viewGun)
		fpsView:SetShield(false) -- (2026-11-07)
		-- (2026-11-11, first-person polish) a living squid in first person: the gun it holds comes back up with the quick
		-- draw (FpsViewModel.MarkQuickDraw) instead of the template's 0.5 s Equip on every dive
		if puppet ~= nil and puppet.FirstPersonHidden and not liveHidden and not frozen and not puppet.Animator.KidVisible then
			local info = CharacterState.GetInfo(puppet.StateId)
			if info ~= nil and info.Alive and info.Form == "Squid" then
				fpsView:MarkQuickDraw(puppet.WeaponModelId)
			end
		end
		fpsView:Hide() -- (2026-11-03, FPS template port) the template rig leaves with first person
		return
	end
	local binding = entry.Binding
	local root = binding.Root
	local velocity = if root.Parent ~= nil then root.AssemblyLinearVelocity else Vector3.zero
	local reloadEnds = recordNumber(binding.Record, ATTR.ReloadEndsAt)
	local exclude: { Instance } = { binding.Character, puppet.Model }
	local holder = puppet.Model.Parent
	if holder ~= nil and holder ~= Workspace then
		table.insert(exclude, holder)
	end
	viewParams.FilterDescendantsInstances = exclude
	local hit = Workspace:Raycast(cameraCFrame.Position, cameraCFrame.LookVector * ViewGun.reach(length), viewParams)
	local kid = puppet.Animator.Kid
	-- (2026-11-03, FPS template port) the template's arms carry the held gun when it has a rig (FpsViewModel: the rig's
	-- animated gun Body -> the Grip); nil = no rig (the grenade, specials) or the port is off: ViewGun as before
	local muzzle = puppet:GetAttachment(RigContract.Attachments.Muzzle)
	local camera = Workspace.CurrentCamera
	local stridePhase, strideStrength = CameraController:GetFirstPersonStride() -- (2026-11-11, first-person polish)
	local grip = fpsView:Step({
		Camera = cameraCFrame,
		Dt = dt,
		WeaponId = puppet.WeaponModelId,
		Velocity = velocity,
		Zoomed = CameraController:GetLookScale("Zoom") ~= nil,
		Clearance = if hit ~= nil then hit.Distance else nil,
		Length = length,
		MuzzleOffset = if muzzle ~= nil then muzzle.Position else nil,
		Inspect = if kid.InspectView ~= CFrame.identity then kid.InspectView else nil,
		Center = puppet:GetGunCenter(),
		-- (2026-11-10, weapon inspect build) the Showcase inspect for the arms rig, the left hand's point on the gun and
		-- the arms' colours (ArmLook "Glove")
		Show = showInput(kid),
		Support = puppet:GetGunSupport(),
		SkinColor = skinColorOf(puppet),
		InkColor = inkColorFor(binding.Record),
		FieldOfView = if camera ~= nil then camera.FieldOfView else 70,
		ReloadEndsAt = reloadEnds,
		Now = Workspace:GetServerTimeNow(),
		-- (2026-11-11, first-person polish) ViewFeel: the animator's ground state and aim, the eye's stride clock, the
		-- run's top speed and the VIEW MOTION setting's factor
		Grounded = kid.Grounded > 0.5,
		Aiming = kid.AimBlend,
		Stride = stridePhase,
		StrideK = strideStrength,
		TopSpeed = PlayerConfig.Movement.Run.TopSpeed,
		Motion = (require(script.ViewMotion) :: any).scale(),
	})
	-- (2026-11-07, FFA spawn protection) the local player's own force field: a ForceField-material coat on the arms
	fpsView:SetShield(entry.Shielded == true, FORCE_FIELD_COLOR, FORCE_FIELD.ArmCoat)
	if grip ~= nil then
		ViewGun.reset(viewGun)
	else
		local stride = CameraController:GetFirstPersonStride()
		grip = ViewGun.step(viewGun, dt, {
			Camera = cameraCFrame,
			Speed = Vector2.new(velocity.X, velocity.Z).Magnitude,
			-- (2026-10-11, walk anim polish) the animator's ground state (KidAir vs the ground states, landings settled);
			-- |vy| < 4 was also true at the top of every jump
			Grounded = kid.Grounded > 0.5,
			Zoomed = CameraController:GetLookScale("Zoom") ~= nil,
			Reloading = reloadEnds ~= nil and reloadEnds > Workspace:GetServerTimeNow(),
			Length = length,
			Clearance = if hit ~= nil then hit.Distance else nil,
			-- (2026-10-10, gun inspect: first person) the animator's inspect pose for the view gun (identity = none)
			Inspect = if kid.InspectView ~= CFrame.identity then kid.InspectView else nil,
			-- (2026-10-11, walk anim polish) the walk / run feel: the body's velocity, the head bob's stride clock, recent
			-- shots / held aim, and the gun's centre for the inspect's turn
			Velocity = velocity,
			Stride = stride,
			Aiming = kid.AimBlend,
			Center = puppet:GetGunCenter(),
		})
	end
	local count = puppet:PlaceViewGun(grip, viewParts, viewCFrames)
	for index = count + 1, viewCount do
		viewParts[index] = nil
		viewCFrames[index] = nil
	end
	viewCount = count
	if count > 0 then
		Workspace:BulkMoveTo(viewParts, viewCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	fpsView:ApplyHeldLook(viewParts, count) -- (2026-11-03) GunLook "Template": the held gun only carries the muzzle
end

local function onRenderStep(dt: number)
	if frozen then
		return
	end
	dt = math.min(dt, 0.1) -- (audit 2026-11-12, client_gameplay#16) a hitch steps the puppets at most 0.1 s
	local started = os.clock()
	local camera = Workspace.CurrentCamera
	local cameraCFrame = if camera then camera.CFrame else CFrame.identity
	frameContext.CameraPosition = cameraCFrame.Position
	-- (Chat 37) a crowd (8 v 8: 16 avatars) pulls the LOD distances in: fewer full-rate poses per frame
	local puppets = 0
	for _ in active do
		puppets += 1
	end
	local crowded = puppets > LOD.CrowdThreshold
	frameContext.QualityScale = if crowded then qualityScale * LOD.CrowdScale else qualityScale
	frameContext.Crowded = crowded
	frameContext.Count = 0
	-- (Chat 37) the view cone (half diagonal field of view + a margin) for the off-screen pose LOD
	if camera ~= nil then
		local viewport = camera.ViewportSize
		local aspect = viewport.X / math.max(viewport.Y, 1)
		local halfVertical = math.rad(camera.FieldOfView) / 2
		local halfDiagonal = math.atan(math.tan(halfVertical) * math.sqrt(1 + aspect * aspect))
		frameContext.CameraLook = cameraCFrame.LookVector
		frameContext.CosLimit = math.cos(math.min(halfDiagonal + LOD.OffscreenMarginRadians, math.pi / 2 - 0.01))
	else
		frameContext.CameraLook = nil
		frameContext.CosLimit = nil
	end

	-- Local aim = where the camera looks (third-person shooter aim ray).
	local look = cameraCFrame.LookVector
	local localYaw = math.atan2(-look.X, -look.Z)
	local localPitch = math.asin(math.clamp(look.Y, -1, 1))
	local now = os.clock()

	local serverNow = Workspace:GetServerTimeNow()
	-- (2026-10-10, CameraView setting) in first person the local kid is hidden from its own camera (still posed)
	local eyeHidden = FirstPerson.hidesBody(CameraController:GetFirstPersonBlend())
	for id, entry in active do
		local puppet = entry.Puppet
		puppet.StateId = displayedState(entry)
		puppet.FlightProgress = flightProgress(id, puppet.StateId, serverNow)
		if puppet.IsLocal then
			puppet.AimYaw, puppet.AimPitch = localYaw, localPitch
			puppet.FirstPersonHidden = eyeHidden
		else
			local aim = aims[id]
			if aim and now - aim.Time < AIM_FRESH_SECONDS then
				puppet.AimYaw, puppet.AimPitch = aim.Yaw, aim.Pitch
			else
				puppet.AimYaw, puppet.AimPitch = nil, nil
			end
		end
		-- (2026-10-10, gun inspect) this puppet's bulk-move entries start after the ones already written
		local first = frameContext.Count + 1
		local events = puppet:Step(dt, if liveHidden then hiddenContext else frameContext)
		if not liveHidden then
			applyInspectGun(puppet, first) -- (2026-10-10, gun inspect) the held gun's inspect turn
		end
		-- (2026-11-07, FFA spawn protection) the force-field ball rides with the body; never on the local player's own
		-- puppet (its protection shows on the first-person arms)
		local shield = entry.Shield
		if shield ~= nil then
			if puppet.IsLocal then
				shield:Destroy()
				entry.Shield = nil
			else
				local root = entry.Binding.Root
				if root.Parent ~= nil then
					shield.CFrame = CFrame.new(root.Position + FORCE_FIELD_LIFT)
				end
			end
		end
		if #events > 0 then
			dispatchEvents(id, puppet, events)
		end
	end
	if hiddenContext.Count > 0 then
		-- (match end) a culled puppet appends nothing; never let a stray entry reach a bulk move
		hiddenContext.Count = 0
		table.clear(hiddenContext.Parts)
		table.clear(hiddenContext.CFrames)
	end

	-- Display puppets: in the workspace they join the bulk move; elsewhere (a ViewportFrame's
	-- WorldModel) they are moved on their own world root.
	for puppet in displays do
		local model = puppet.Model
		local gunPose = gunPoses[puppet] -- (weapon showroom, 2026-10-08)
		if model:IsDescendantOf(Workspace) then
			local first = frameContext.Count + 1
			puppet:Step(dt, frameContext)
			if gunPose ~= nil then
				applyGunPose(puppet, gunPose, frameContext.Parts, frameContext.CFrames, first, frameContext.Count)
			end
		else
			local worldRoot = model:FindFirstAncestorWhichIsA("WorldRoot")
			if worldRoot then
				local ownContext = viewportContexts[puppet]
				if ownContext == nil then
					ownContext = { CameraPosition = Vector3.zero, QualityScale = 100, Parts = {}, CFrames = {}, Count = 0 }
					viewportContexts[puppet] = ownContext
				end
				ownContext.CameraPosition = frameContext.CameraPosition
				ownContext.Count = 0
				table.clear(ownContext.Parts)
				table.clear(ownContext.CFrames)
				puppet:Step(dt, ownContext)
				if gunPose ~= nil then
					applyGunPose(puppet, gunPose, ownContext.Parts, ownContext.CFrames, 1, ownContext.Count)
				end
				if ownContext.Count > 0 then
					worldRoot:BulkMoveTo(ownContext.Parts, ownContext.CFrames, Enum.BulkMoveMode.FireCFrameChanged)
				end
			end
		end
	end

	local profile = controllerProfile
	local trackerStart = if profile ~= nil then os.clock() else 0
	if profile ~= nil then
		profile.Puppets = (profile.Puppets or 0) + (trackerStart - started)
	end
	-- (Chat 36) Outlines: hidden teammates (rays from the camera) and the Highlight budget, ~10 Hz.
	local tracker = outlineTracker
	if tracker ~= nil and tracker:Advance(dt) then
		tracker:Begin(frameContext.CameraPosition)
		for _, entry in active do
			tracker:Sample(entry.Puppet)
		end
		for puppet in displays do
			tracker:Sample(puppet)
		end
		tracker:Finish()
	end
	local bulkStart = if profile ~= nil then os.clock() else 0
	if profile ~= nil then
		profile.Outlines = (profile.Outlines or 0) + (bulkStart - trackerStart)
	end

	local count = frameContext.Count
	for index = count + 1, lastBulkCount do
		bulkParts[index] = nil
		bulkCFrames[index] = nil
	end
	lastBulkCount = count
	if count > 0 then
		Workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if profile ~= nil then
		profile.BulkMove = (profile.BulkMove or 0) + (os.clock() - bulkStart)
		profile.Frames = (profile.Frames or 0) + 1
		profile.BulkParts = (profile.BulkParts or 0) + count
	end

	local elapsedMs = (os.clock() - started) * 1000

	-- Fire signals after the loop so handlers never mutate the tables being iterated.
	if #pendingSignals > 0 then
		local controller = CharacterVisualController :: any
		for _, item in pendingSignals do
			controller[item[1]]:Fire(table.unpack(item, 2, item.n))
		end
		table.clear(pendingSignals)
	end

	statMs += elapsedMs
	statFrames += 1
	statTime += dt
	if statTime >= STATS_PERIOD then
		lastUpdateMs = statMs / math.max(statFrames, 1)
		statTime, statFrames, statMs = 0, 0, 0
		publishStats()
	end
	hideTimer += dt
	if hideTimer >= HIDE_ENFORCE_PERIOD and binder then
		hideTimer = 0;
		(binder :: Binder.Binder):EnforceHidden()
		refreshRelations() -- also catches a team change of the (unbound) local record
	end
	local trigger = freezeTrigger
	if trigger and trigger.Countdown ~= nil then
		trigger.Countdown -= dt
		if (trigger.Countdown :: number) <= 0 then
			frozen = true
			freezeTrigger = nil
		end
	end
end

-- Lifecycle --------------------------------------------------------------------------------------

function CharacterVisualController:Init()
	maid = Maid.new()
	-- (Chat 48) the holder (CharacterVisuals.<Prewarm.Folder>) is set in Start, when the folder exists
	local cache = AvatarKid.newCache(AVATAR.CacheSize, {
		WarmSize = if PREWARM.Enabled then PREWARM.WarmSize else 0,
		FrameBudget = PREWARM.FrameBudgetMs / 1000,
		Park = PREWARM.Park,
	})
	avatarCache = cache
	maid:Add(function()
		cache:Destroy()
	end)
	pool = PuppetPool.new(function(): Puppet
		return Puppet.new(cache)
	end, function(puppet: Puppet)
		-- (Chat 48) parked hidden in the Workspace (nil before Start)
		puppet:Release(if parkingOn then parkFolder else nil)
	end, function(puppet: Puppet)
		puppet:Destroy()
	end, POOL.MaxPooled)
end

-- Graphics quality (PlayerSettings.GraphicsQuality) scales the LOD distances; visuals only.
local function applyQuality(value: any)
	-- (audit 2026-11-13, Round 5, client_gameplay#8) "Auto" = the shared tier while SharedAuto is on (else Medium)
	local level = if value == "Auto" then (FxQuality.sharedAuto() or "Medium") else value
	local scale = if type(level) == "string" then (LOD.QualityScale :: any)[level] else nil
	if type(scale) == "number" then
		qualityScale = scale
	end
end

-- (Chat 36) ColorblindInks: outline colours from the colour-blind palette (TeamOutline.palette).
local function applyColorblind(value: any)
	local palette = TeamOutline.palette(value == true)
	if palette == outlinePalette then
		return
	end
	outlinePalette = palette
	for _, entry in active do
		entry.Puppet:SetOutlinePalette(palette)
	end
	for puppet in displays do
		puppet:SetOutlinePalette(palette)
	end
end

local function hookSettingsController()
	local settings = SettingsController :: any
	if type(settings.GetValue) == "function" then
		local ok, value = pcall(settings.GetValue, settings, "GraphicsQuality")
		if ok then
			applyQuality(value)
		end
		local okColorblind, colorblind = pcall(settings.GetValue, settings, "ColorblindInks")
		if okColorblind then
			applyColorblind(colorblind)
		end
	end
	local changed = settings.Changed
	if type(changed) == "table" and type(changed.Connect) == "function" then
		maid:Add(changed:Connect(function(key: any, value: any)
			if key == "GraphicsQuality" then
				applyQuality(value)
			elseif key == "ColorblindInks" then
				applyColorblind(value)
			end
		end))
	end
end

local function hookMovementController()
	local movement = MovementController :: any
	if type(movement.GetState) == "function" then
		predictedState = function(): number?
			return movement:GetState()
		end
	end
	local jumped = movement.Jumped
	if type(jumped) == "table" and type(jumped.Connect) == "function" then
		maid:Add(jumped:Connect(function()
			local id = localCombatantId
			local entry = if id then active[id] else nil
			if entry then
				entry.Puppet.Animator:TriggerJump()
			end
		end))
	end
end

local function installDevCommand(folder: Folder)
	if not RunService:IsStudio() then
		return
	end
	local command = Instance.new("BindableFunction")
	command.Name = RigContract.DevCommandName
	command.OnInvoke = function(name: string, a: any, b: any, c: any): any
		local controller = CharacterVisualController :: any
		if name == "Stats" then
			return controller:GetStats()
		elseif name == "List" then
			local ids = {}
			for id in active do
				table.insert(ids, id)
			end
			table.sort(ids)
			return ids
		elseif name == "Describe" then
			local entry = active[a]
			if entry == nil then
				return nil
			end
			local anim = entry.Puppet.Animator
			local avatar = entry.Puppet.Avatar
			local template = entry.Puppet.Template
			return {
				State = CharacterState.GetName(anim:GetStateId()),
				Shown = anim.Shown,
				KidVisible = anim.KidVisible,
				SquidVisible = anim.SquidVisible,
				Ghost = anim.SquidGhost,
				Mound = anim.MoundVisible,
				Flash = anim.Flash,
				IsLocal = entry.Puppet.IsLocal,
				Culled = entry.Puppet.Culled,
				KidPresence = anim.KidPresence,
				KidStretch = anim.KidStretch,
				SquidScale = anim.SquidScale,
				Feet = anim.Feet,
				Speed = anim.Velocity.Magnitude,
				InkFill = anim.Kid.InkFill,
				Color = entry.Puppet.InkColor,
				Avatar = entry.Selection,
				AvatarVisible = avatar ~= nil and avatar.Visible,
				Template = if template then template:GetFullName() else nil,
				TemplateUserId = if template then template:GetAttribute(TEMPLATE_ATTR.UserId) else nil,
				TemplateSource = if template then template:GetAttribute(TEMPLATE_ATTR.Source) else nil,
			}
		elseif name == "Avatar" then
			-- geometry check of a bound puppet's avatar: parts, accessories, soles vs the feet
			local entry = active[a]
			local avatar = if entry then entry.Puppet.Avatar else nil
			if entry == nil or avatar == nil then
				return nil
			end
			local lowest = math.huge
			for _, partName in { "LeftFoot", "RightFoot", "Left Leg", "Right Leg" } do -- (2026-11-08) the legs: R6
				local index = avatar.Skeleton.PartIndex[partName]
				if index then
					local part = avatar.Skeleton.Parts[index]
					local low = AvatarRig.boxExtents(part.CFrame, part.Size)
					lowest = math.min(lowest, low)
				end
			end
			local accessories, scripts, interactive = 0, 0, 0
			for _, descendant in avatar.Model:GetDescendants() do
				if descendant:IsA("Accessory") then
					accessories += 1
				elseif descendant:IsA("LuaSourceContainer") then
					scripts += 1
				elseif descendant:IsA("BasePart") and (descendant.CanCollide or descendant.CanQuery or descendant.CanTouch) then
					interactive += 1
				end
			end
			return {
				Selection = entry.Selection,
				Template = avatar.Template:GetFullName(),
				UserId = avatar.Template:GetAttribute(TEMPLATE_ATTR.UserId),
				Source = avatar.Template:GetAttribute(TEMPLATE_ATTR.Source),
				BodyHeight = avatar.Skeleton.BodyHeight,
				BodyParts = #avatar.Skeleton.Parts,
				Accessories = accessories,
				Scripts = scripts,
				InteractiveParts = interactive,
				Visible = avatar.Visible,
				SoleY = lowest,
				FeetY = entry.Puppet.Animator.Feet.Y,
				HeadY = avatar.World[avatar.Head].Position.Y,
				Cached = if avatarCache then (avatarCache :: AvatarKid.Cache):Count() else 0,
			}
		elseif name == "Outline" then
			-- (Chat 36) outline state of every bound puppet (or of combatant `a`): relation, style,
			-- hidden teammate, budget, the Accent highlight as drawn; plus the tracker's cost
			local tracker = outlineTracker
			local rows: { [string]: any } = {}
			for id, entry in active do
				if a ~= nil and a ~= id then
					continue
				end
				local puppet = entry.Puppet
				local row: { [string]: any } = if tracker then tracker:Describe(puppet) :: any else {}
				row.Style = TeamOutline.style(puppet.Relation, puppet.AllyHidden)
				local found = puppet.Model:FindFirstChild("Accent")
				local accent: Highlight? = if found ~= nil and found:IsA("Highlight") then found else nil
				row.Enabled = accent ~= nil and accent.Enabled
				if accent ~= nil then
					row.DepthMode = accent.DepthMode.Name
					row.OutlineColor = accent.OutlineColor:ToHex()
					row.OutlineTransparency = accent.OutlineTransparency
					row.FillColor = accent.FillColor:ToHex()
					row.FillTransparency = accent.FillTransparency
					row.Adornee = if accent.Adornee then accent.Adornee.Name else nil
				end
				rows[tostring(id)] = row
			end
			-- (Chat 38) display puppets (the lobby avatar): relation and whether their Accent draws
			local shownDisplays: { [string]: any } = {}
			for puppet in displays do
				local found = puppet.Model:FindFirstChild("Accent")
				local accent: Highlight? = if found ~= nil and found:IsA("Highlight") then found else nil
				shownDisplays[puppet.Model.Name] = {
					Relation = puppet.Relation,
					Style = TeamOutline.style(puppet.Relation, puppet.AllyHidden),
					Enabled = accent ~= nil and accent.Enabled,
					OutlineTransparency = if accent ~= nil then accent.OutlineTransparency else nil,
				}
			end
			return {
				Puppets = rows,
				Displays = shownDisplays,
				Stats = if tracker then tracker:GetStats() else nil,
				Colorblind = outlinePalette == TeamOutline.palette(true),
				Active = outlinesActive,
				Shown = outlinesShown(),
			}
		elseif name == "Gear" then
			-- (wave H, Chat 32) the held gun (both halves) and the worn backpack of combatant `a`
			local entry = active[a]
			return if entry ~= nil then entry.Puppet:DescribeGear() else nil
		elseif name == "PlayAction" then
			controller:PlayAction(a, b, c)
			return true
		elseif name == "Inspect" then
			-- (2026-10-10, gun inspect) combatant `a`'s inspect state ({ Active, Elapsed }; nil without a puppet)
			return controller:GetInspect(a)
		elseif name == "SetEmote" then
			controller:SetEmote(a, b)
			return true
		elseif name == "SetAim" then
			controller:SetAim(a, b, c)
			return true
		elseif name == "SetQuality" then
			controller:SetQuality(a)
			return true
		elseif name == "Profile" then
			-- (Chat 37) true starts a profile of the render step (controller parts + Puppet.Step parts);
			-- false stops it and returns the seconds per part ({ Controller, Puppet })
			if a == true then
				controllerProfile = {}
				Puppet.Profile = {}
				return true
			end
			local result = { Controller = controllerProfile, Puppet = Puppet.Profile }
			controllerProfile = nil
			Puppet.Profile = nil
			return result
		elseif name == "AvatarCache" then
			-- (Chat 48) the avatar clone cache (counters; idle / warm / entering / doomed), the pre-warm queue,
			-- the parked folder and the puppet pool
			local cache = avatarCache
			local planner = prewarm
			local parked = parkFolder
			local parkedPuppets, parkedAvatars = 0, 0
			if parked ~= nil then
				for _, child in parked:GetChildren() do
					if child.Name == RigContract.ModelNames.Kid then
						parkedAvatars += 1
					else
						parkedPuppets += 1
					end
				end
			end
			if a == "ResetTimings" then
				bindTiming = { Count = 0, TotalMs = 0, MaxMs = 0, Recent = {} }
				unbindTiming = { Count = 0, TotalMs = 0, MaxMs = 0, Recent = {} }
			end
			return {
				Stats = if cache ~= nil then cache:GetStats() else nil,
				Queue = if planner ~= nil then planner:Size() else 0,
				Prewarm = if planner ~= nil then planner:IsEnabled() else false,
				ParkedAvatars = parkedAvatars,
				ParkedPuppets = parkedPuppets,
				Pool = if pool ~= nil then (pool :: PuppetPool.Pool<Puppet>):GetStats() else nil,
				Binds = table.clone(bindTiming), -- Recent = { { At = os.clock(), Ms, Id } } (last 32)
				Unbinds = table.clone(unbindTiming),
			}
		elseif name == "AvatarPrewarm" then
			-- (Chat 48, Studio A/B) the clones ahead of prebuilt bot looks on (a = true) / off (a = false)
			local planner = prewarm
			if planner ~= nil then
				planner:SetEnabled(a == true)
			end
			return planner ~= nil
		elseif name == "AvatarPark" then
			-- (Chat 48, Studio A/B) parking on (a = true) / off (a = false: released avatars and puppets are
			-- unparented again, the parked ones leave the Workspace now; with "AvatarPrewarm" false this is the
			-- Chat 18B bind / release path)
			parkingOn = a == true
			local cache = avatarCache
			local parked = parkFolder
			if cache ~= nil then
				cache:SetHolder(if parkingOn then parked else nil)
			end
			if not parkingOn and parked ~= nil then
				for _, child in parked:GetChildren() do
					child.Parent = nil -- the pool and the cache keep their references
				end
			end
			return parkingOn
		elseif name == "CreateDisplay" then
			local display = controller:CreateDisplayPuppet(a)
			return display.Model:GetFullName()
		elseif name == "LiveHidden" then
			-- (match end, 2026-10-09) a = true / false hides / shows the live puppets; nil just reads it
			if type(a) == "boolean" then
				controller:SetLiveHidden(a)
			end
			return liveHidden
		elseif name == "Freeze" then
			frozen = true
			return true
		elseif name == "Unfreeze" then
			frozen = false
			freezeTrigger = nil
			return true
		elseif name == "FreezeOn" then
			-- freeze `b` seconds after animation event `a` ("Jumped", "Landed", "FormChanged", "Died",
			-- "Spawned") of combatant `c` (any when nil)
			frozen = false
			freezeTrigger = { Event = a, Delay = b or 0, Id = c, Countdown = nil }
			return true
		elseif name == "IsFrozen" then
			return frozen
		elseif name == "DestroyDisplays" then
			for puppet in displays do
				displays[puppet] = nil
				viewportContexts[puppet] = nil
				gunPoses[puppet] = nil
				if outlineTracker ~= nil then
					(outlineTracker :: OutlineTracker.Tracker):Forget(puppet)
				end
				local puppetPool = pool
				if puppetPool then
					puppetPool:Release(puppet)
				end
			end
			return true
		end
		return nil
	end
	command.Parent = folder
end

function CharacterVisualController:Start()
	local folder = Instance.new("Folder")
	folder.Name = RigContract.VisualsFolderName
	folder.Parent = Workspace
	visualsFolder = folder
	maid:Add(folder)
	-- (Chat 48) hidden idle avatar clones and released puppets wait here (moves instead of Workspace entries)
	local parked = Instance.new("Folder")
	parked.Name = PREWARM.Folder
	parked.Parent = folder
	parkFolder = parked
	maid:Add(function()
		parkFolder = nil
	end)
	if avatarCache ~= nil then
		(avatarCache :: AvatarKid.Cache):SetHolder(parked)
	end
	installDevCommand(folder)
	outlineTracker = OutlineTracker.new() -- (Chat 36) map rays, 10 Hz, Highlight budget
	maid:Add(function()
		outlineTracker = nil
	end)

	local colors = InkColors.new(ReplicatedStorage)
	inkColors = colors
	maid:Add(colors)
	maid:Add(colors.Changed:Connect(recolorAll))

	-- (Chat 48) the next round's prebuilt bot looks are cloned ahead (see AvatarPrewarm)
	prewarm = AvatarPrewarm.new({
		Prefix = PREWARM.Prefix,
		Interval = PREWARM.Interval,
		IsWanted = wantsWarm,
		Enabled = PREWARM.Enabled,
	})
	maid:Add(function()
		prewarm = nil
	end)

	local source = AvatarSource.new(ReplicatedStorage)
	avatarSource = source
	maid:Add(source)
	maid:Add(source.Changed:Connect(onAvatarChanged))
	maid:Add(source.TemplateReady:Connect(onTemplateReady))
	maid:Add(source.TemplateGone:Connect(onTemplateGone))
	-- templates already complete before the hooks (the source evaluates the folder when it is made)
	local avatarsFolder = source:GetFolder()
	if avatarsFolder ~= nil then
		for _, template in avatarsFolder:GetChildren() do
			if AvatarSource.isComplete(template) then
				onTemplateReady(template)
			end
		end
	end
	maid:Add(function()
		local built = mannequin
		mannequin = nil
		if built then
			built:Destroy()
		end
	end)

	local localPlayer = Players.LocalPlayer
	if localPlayer then
		local function readLocalId()
			local value = localPlayer:GetAttribute(Keys.PlayerAttributes.CombatantId)
			localCombatantId = if type(value) == "number" then value else nil
			refreshLocalFlags()
			refreshRelations()
		end
		readLocalId()
		maid:Add(localPlayer:GetAttributeChangedSignal(Keys.PlayerAttributes.CombatantId):Connect(readLocalId))
	end

	maid:Add(CameraController.Rendered:Connect(onCameraRendered)) -- (2026-10-10) the first-person gun
	maid:Add(function() -- (2026-11-03, FPS template port) the first-person rigs
		fpsView:Destroy()
	end)
	hookMovementController()
	hookSettingsController()
	-- (Chat 28) super-jump flight times: the puppet shows the kid form from 82 % of the flight
	local listened, connection = pcall(Net.Client.On, "SuperJumpEvent", onSuperJumpEvent)
	if listened then
		maid:Add(connection)
	end
	maid:Add(function()
		table.clear(flights)
	end)

	-- Team outlines: gameplay phases and the server's hit confirmations.
	local function readPhase()
		outlinesActive = TeamOutline.isActivePhase(ReplicatedStorage:GetAttribute(MATCH_PHASE))
		refreshRelations()
	end
	readPhase()
	maid:Add(ReplicatedStorage:GetAttributeChangedSignal(MATCH_PHASE):Connect(readPhase))
	if localPlayer then
		-- (Chat 38) lobby <-> round: outlines only while deployed
		maid:Add(localPlayer:GetAttributeChangedSignal(Keys.PlayerAttributes.Deployed):Connect(refreshRelations))
	end
	local heard, feedback = pcall(Net.Client.On, "CombatFeedback", onCombatFeedback)
	if heard then
		maid:Add(feedback)
	end

	-- (Chat 48) puppets are built ahead one per frame by maintainCache (Pool.Prewarm), parked hidden; the
	-- cache's chunked entries / exits and the clones ahead run there too
	maid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap("CharacterVisualController.Cache", maintainCache)))

	local newBinder = Binder.new({
		CombatantsParent = ReplicatedStorage,
		BotsParent = Workspace,
		Players = Players,
		OnBind = onBind,
		OnUnbind = onUnbind,
	})
	binder = newBinder
	newBinder:Start()
	maid:Add(function()
		newBinder:Destroy()
	end)

	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, PerfProbe.Wrap("CharacterVisualController", onRenderStep))
	maid:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	end)
	publishStats()
end

-- Public API -------------------------------------------------------------------------------------

function CharacterVisualController:GetPuppet(combatantId: number): Model?
	local entry = active[combatantId]
	return if entry then entry.Puppet.Model else nil
end

-- Named attachment (RigContract.Attachments) of a combatant's puppet, e.g. "WeaponGrip", "Muzzle".
function CharacterVisualController:GetAttachment(combatantId: number, name: string): Attachment?
	if liveHidden then
		return nil -- (match end) hidden live puppets: no tag, bar or FX anchor on them
	end
	local entry = active[combatantId]
	return if entry then entry.Puppet:GetAttachment(name) else nil
end

--[[
	Cosmetic action on a combatant's puppet (never affects gameplay):
	  "Fire" (aim pose + recoil; (2026-11-11) { Recoil: Recoil.Kick? } = the round's kick, local shots),
	  "AimStart"/"AimEnd" (hold the aim pose while charging),
	  "ThrowWindup"/"Throw"/"ThrowCancel" (sub weapon), "Flinch" { Amount: number?, From: Vector3? },
	  (Chat 28) "Dodge" { Direction: Vector3? } (dualies roll starts now), "Roll" / "Spin" { Active }
	  (roller push lean / splatling brace), "Flick" (roller swing), "SpecialLeap" / "SpecialSlam"
	  (Tidal Slam rise / dive poses), (2026-10-10, gun inspect) "Inspect" { Elapsed: number? } (start or restart the
	  gun inspect Elapsed s in) / "InspectEnd" { Snap: boolean? } (Snap: back in the hold at once, else a short fade).
	AnimationEvent also reports "Footstep" { Foot: "L" | "R", Position: Vector3, Speed: number }.
]]
function CharacterVisualController:PlayAction(combatantId: number, action: Action, data: { [string]: any }?)
	if type(combatantId) ~= "number" then
		error("CharacterVisualController:PlayAction: combatantId must be a number", 2)
	end
	local entry = active[combatantId]
	if entry then
		entry.Puppet.Animator:PlayAction(action, data)
	end
	-- (2026-11-03, FPS template port) each local round plays the first-person rig's Shoot (when it shows)
	-- (2026-11-11, first-person polish) with the round's recoil (data.Recoil: Shared/Weapons/Recoil.shot) for the gun's kick
	if action == "Fire" and combatantId == localCombatantId then
		fpsView:OnShot(if data ~= nil then data.Recoil else nil)
	end
end

--[[
	(2026-10-10, gun inspect) The gun inspect on combatant `combatantId`'s puppet (the local player's or anyone's):
	Active while its motion plays (a cancel's fade-out does not count), Elapsed = seconds into it; nil without a bound
	puppet. For DevBridges and specs.
]]
function CharacterVisualController:GetInspect(combatantId: number): { Active: boolean, Elapsed: number }?
	local entry = active[combatantId]
	if entry == nil then
		return nil
	end
	local playing, elapsed = entry.Puppet.Animator:GetInspect()
	return { Active = playing, Elapsed = elapsed }
end

-- Remote aim (yaw/pitch in radians, Roblox yaw convention) for the upper-body aim pose.
function CharacterVisualController:SetAim(combatantId: number, yaw: number, pitch: number)
	if type(yaw) ~= "number" or type(pitch) ~= "number" or yaw ~= yaw or pitch ~= pitch then
		error("CharacterVisualController:SetAim: yaw and pitch must be finite numbers", 2)
	end
	aims[combatantId] = { Yaw = yaw, Pitch = pitch, Time = os.clock() }
end

-- Results poses: "Victory", "Defeat" or "None".
function CharacterVisualController:SetEmote(combatantId: number, emote: EmoteKind)
	local entry = active[combatantId]
	if entry then
		entry.Puppet.Animator:SetEmote(emote)
	end
end

-- Hide the placeholder weapon once a real weapon model is attached at WeaponGrip.
function CharacterVisualController:SetPlaceholderWeaponVisible(combatantId: number, visible: boolean)
	local entry = active[combatantId]
	if entry then
		entry.Puppet:SetWeaponHidden(not visible)
	end
end

-- The local player's (predicted) hit on `combatantId`: an enemy's outline fills solid red.
function CharacterVisualController:FlashHit(combatantId: number)
	flashHit(combatantId)
end

--[[
	Wave H (Chat 32): the model `combatantId`'s puppet holds — `itemId` (a WeaponModels id; "" = nothing)
	with `skin` (a skin id, future skins) — instead of its record's active slot (WeaponController: the local
	player's predicted slot switch, so the model changes the frame the key is pressed). nil itemId goes
	back to the record.
]]
function CharacterVisualController:SetHeldWeapon(combatantId: number, itemId: string?, skin: string?)
	if type(combatantId) ~= "number" then
		error("CharacterVisualController:SetHeldWeapon: combatantId must be a number", 2)
	end
	if itemId == nil then
		heldOverrides[combatantId] = nil
	else
		heldOverrides[combatantId] = { Item = itemId, Skin = skin }
	end
	local entry = active[combatantId]
	if entry then
		applyHeld(entry)
	end
end

--[[
	(match end build, helper C, 2026-10-09; CONTRACT.md §8) Hides / shows every live puppet (players and bots, the local
	one too) on this client only; display puppets are unaffected. Hidden puppets keep animating, culled (see the
	header), so showing them again never brings back a splatted body. Additive; idempotent.
]]
function CharacterVisualController:SetLiveHidden(hidden: boolean)
	if type(hidden) ~= "boolean" then
		error("CharacterVisualController:SetLiveHidden: hidden must be a boolean", 2)
	end
	liveHidden = hidden
end

function CharacterVisualController:IsLiveHidden(): boolean
	return liveHidden
end

-- (2026-10-12, live fix "streaming pop") rebinds within the respawn window: Pops (the life ended in between) and
-- Skipped (the same life: a root that streamed back). Additive; diagnostics / live checks.
function CharacterVisualController:GetSpawnPopStats(): SpawnPop.Stats
	return spawnPops:GetStats()
end

-- (match end) the camera position hidden live puppets are stepped with (specs build the same frame context)
CharacterVisualController.LiveHiddenEye = LIVE_HIDDEN_EYE

function CharacterVisualController:SetQuality(level: Quality)
	local scale = (LOD.QualityScale :: any)[level]
	if type(scale) ~= "number" then
		error("CharacterVisualController:SetQuality: unknown level " .. tostring(level), 2)
	end
	qualityScale = scale
end

function CharacterVisualController:GetStats(): Stats
	local puppetPool = pool
	local poolStats = if puppetPool then puppetPool:GetStats() else { Active = 0, Pooled = 0, Built = 0 }
	local displayCount = 0
	for _ in displays do
		displayCount += 1
	end
	return {
		Active = poolStats.Active - displayCount,
		Display = displayCount,
		Pooled = poolStats.Pooled,
		Built = poolStats.Built,
		Parts = lastBulkCount,
		UpdateMs = lastUpdateMs,
	}
end

--[[
	A standalone posed puppet (results podium, lobby, menus) that is not bound to a combatant.
	It stands at options.CFrame, animates (idle or an emote) and is pooled like any puppet.
]]
function CharacterVisualController:CreateDisplayPuppet(options: DisplayOptions): DisplayPuppet
	assert(type(options) == "table" and typeof(options.CFrame) == "CFrame", "CreateDisplayPuppet: options.CFrame is required")
	local puppetPool = pool
	local folder = visualsFolder
	if puppetPool == nil or folder == nil then
		error("CharacterVisualController:CreateDisplayPuppet called before Start", 2)
	end
	if options.CombatantId ~= nil and type(options.CombatantId) ~= "number" then
		error("CreateDisplayPuppet: options.CombatantId must be a number", 2)
	end
	if options.UserId ~= nil and type(options.UserId) ~= "number" then
		error("CreateDisplayPuppet: options.UserId must be a number", 2)
	end
	nextDisplaySeed += 1
	local puppet = puppetPool:Acquire()
	local stateId = if options.Form == "Squid" then ID.SquidDry else ID.KidGround
	puppet:Assign(-nextDisplaySeed, stateId)
	-- (Chat 48) parented before the avatar is set (parked puppet and clone: moves within the Workspace)
	puppet.Model.Name = "DisplayPuppet_" .. tostring(nextDisplaySeed)
	puppet.Model.Parent = options.Parent or folder
	local info: DisplayInfo = { CombatantId = options.CombatantId, UserId = options.UserId, Selection = "Mannequin" }
	info.Selection = applyTemplate(puppet, options.CombatantId, options.UserId)
	puppet.Anchor = options.CFrame
	local color = options.Color
	if color == nil then
		color = if inkColors then (inkColors :: InkColors.InkColors):Get(options.PaintOwnerId or 0) else InkColors.fallback(options.PaintOwnerId or 0)
	end
	puppet:SetInkColor(color :: Color3)
	puppet:SetOutlinePalette(outlinePalette)
	puppet:SetRelation("Muted") -- (Chat 38) a display puppet (lobby avatar, podium) never gets an outline
	local record = if options.CombatantId ~= nil and binder ~= nil then (binder :: Binder.Binder):GetRecord(options.CombatantId) else nil
	local recordWeapon, recordSkin = weaponOf(record)
	if options.Unarmed == true then
		-- (2026-10-18, lobby camera) empty hands: no model, the placeholder hidden, the unarmed pose (Assign reset it)
		puppet:SetWeaponModel(nil, nil)
		puppet:SetWeaponHidden(true)
		puppet.Animator.Kid.Unarmed = true
	elseif options.WeaponId ~= nil then
		puppet:SetWeaponModel(options.WeaponId, options.Skin)
	else
		puppet:SetWeaponModel(recordWeapon, options.Skin or recordSkin)
	end
	-- Wave H: display puppets wear the backpack too (lobby, loadout screens).
	puppet:SetBackpack(backpackTemplate(), options.BackpackSkin or packSkinOf(record))
	puppet.Animator:SetEmote(options.Emote or "None")
	displays[puppet] = info

	local handle = {} :: DisplayPuppet
	handle.Model = puppet.Model
	function handle.SetCFrame(_self: DisplayPuppet, cframe: CFrame)
		puppet.Anchor = cframe
	end
	function handle.SetEmote(_self: DisplayPuppet, emote: EmoteKind)
		puppet.Animator:SetEmote(emote)
	end
	function handle.SetColor(_self: DisplayPuppet, newColor: Color3)
		puppet:SetInkColor(newColor)
	end
	function handle.SetForm(_self: DisplayPuppet, form: "Kid" | "Squid")
		puppet.StateId = if form == "Squid" then ID.SquidDry else ID.KidGround
	end
	function handle.GetSelection(_self: DisplayPuppet): string
		return info.Selection
	end
	-- (weapon showroom, 2026-10-08) only while this handle's puppet is on display (a released puppet may already be
	-- another combatant's or another display's)
	local function shown(): boolean
		return displays[puppet] == info
	end
	function handle.PlayAction(_self: DisplayPuppet, action: Action, data: { [string]: any }?)
		if shown() then
			puppet.Animator:PlayAction(action, data)
		end
	end
	function handle.SetAim(_self: DisplayPuppet, yaw: number?, pitch: number?)
		if yaw == nil or pitch == nil then
			if shown() then
				puppet.AimYaw, puppet.AimPitch = nil, nil
			end
			return
		end
		if yaw ~= yaw or pitch ~= pitch or math.abs(yaw) == math.huge or math.abs(pitch) == math.huge then
			error("DisplayPuppet:SetAim: yaw and pitch must be finite numbers", 2)
		end
		if shown() then
			puppet.AimYaw, puppet.AimPitch = yaw, pitch
		end
	end
	function handle.SetWeapon(_self: DisplayPuppet, weaponId: string?, skin: string?)
		if shown() then
			puppet.Animator.Kid.Unarmed = nil -- (2026-10-18) a weapon given later arms an Unarmed display again
			puppet:SetWeaponModel(weaponId, skin)
		end
	end
	function handle.SetWeaponOffset(_self: DisplayPuppet, offset: CFrame?)
		if not shown() then
			return
		end
		-- (2026-10-11, walk anim polish) the free hand lets go of a gun turned on top of the hand
		puppet.GunOffsetHeld = not (offset == nil or offset == CFrame.identity)
		if offset == nil or offset == CFrame.identity then
			gunPoses[puppet] = nil
			return
		end
		local pose = gunPoses[puppet]
		if pose == nil then
			gunPoses[puppet] = { Offset = offset, Model = nil, Grip = nil, Parts = {}, Center = CFrame.identity }
		else
			pose.Offset = offset
		end
	end
	function handle.GetAttachment(_self: DisplayPuppet, name: string): Attachment?
		return if shown() then puppet:GetAttachment(name) else nil
	end
	-- (2026-10-12, lobby plate) the walking lobby avatars: the kid on the ground or in the air (the animator times the
	-- jump and the landing from the anchor's own motion)
	function handle.SetState(_self: DisplayPuppet, stateId: number)
		if shown() and (stateId == ID.KidGround or stateId == ID.KidAir) then
			puppet.StateId = stateId
		end
	end
	function handle.Destroy(_self: DisplayPuppet)
		if displays[puppet] then
			displays[puppet] = nil
			viewportContexts[puppet] = nil
			gunPoses[puppet] = nil
			local tracker = outlineTracker
			if tracker ~= nil then
				tracker:Forget(puppet)
			end
			local currentPool = pool
			if currentPool then
				currentPool:Release(puppet)
			end
		end
	end
	return handle
end

return CharacterVisualController
