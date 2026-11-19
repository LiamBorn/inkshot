--!strict
--[[
	WeaponClient — the client weapon framework: one object per equipped weapon implementing
	Types/Combat.WeaponClient. Archetype modules (Shared/Weapons/Archetypes/<ArchetypeId>) supply
	`Hooks` (their firing model and presentation); everything shared lives here:

	  * trigger handling: primary held, INKWAVE fire buffer (a press while unable to fire is kept for
	    PlayerConfig.Movement.FireBuffer until movement allows the shot: the squid -> kid emerge delay
	    is MovementController's, read through Context.IsMovementReady);
	  * CanFire gate: combatant known, CharacterState.CanFire, controls not locked, predicted ink;
	  * aim: the context's muzzle/convergence solution + ballistic pitch correction (Ballistics);
	  * shot construction: per-session Seq, ShotMath.ShotSeed, ClientTime, predicted ink spend,
	    the spread cone remembered per Seq so RenderShot reproduces the server's spread exactly;
	  * action requests for archetypes that stream begin/end (charge, roll...);
	  * firing move speed linger (FiringLinger) and the reticle state.

	Context (built by WeaponController; specs pass fakes) — see `Context` below. Nothing here touches
	remotes: WeaponController sends BuildServerRequest(shot) and drains TakeActionRequests() and
	TakeDodgeRequests().

	Chat 12 additions (additive, all optional): Context GetFeet / GetMoveInput / NextDodgeSeq /
	StartDodgeRoll / PlayCue / OnLocalImpact; hooks OnJumpPressed (Dualies dodge roll),
	IsMovementLocked, IsAimHeld, GetCameraEffects, OnUnequip, MinInk, GetLoop; helpers HasPendingPress,
	IsFiringRecently, QueueDodgeRoll, PlayCue; queries HandleJumpPressed, IsMovementLocked, IsAimHeld,
	GetCameraEffects, GetLoop, TakeDodgeRequests (read by WeaponController every frame). RenderImpact
	reports predicted impacts to Context.OnLocalImpact. Renderer: optional PlayBurst / PlayBeam /
	SetLaser visuals.
	Wave H (Chat 32, additive): Context GetAmmo / SpendRound / IsWeaponReady (WeaponController's slot and
	magazine prediction, Shared/Weapons/Arsenal): a weapon with a Magazine spends a round per shot
	(TrySpendInk), CanFire needs a round, and CanUseWeapon is false while a slot switch or a reload runs.
	Helpers UsesMagazine, HasRound.
	Zoom (2026-10-07, additive; rules in Shared/Weapons/Zoom): a weapon with a `Zoom` block aims down the sights
	while WeaponController's SetZoom(wanted) says so and CanZoom (a kid that may fire, controls free; a reload or
	a slot switch keeps it). Every change queues a BeginZoom / EndZoom action for ANY archetype (the server
	resolves the shots' cones with it). While zoomed: GetCameraEffects adds the zoom's FOV kick and boom (the
	deeper of it and the archetype's, Zoom.Combine), GetMoveSpeed caps the walk at the zoom's MoveSpeed,
	IsAimHeld is true and the reticle state carries Zoom. Archetypes scale their cones with
	GetZoomSpreadScale(shotTime) / GetZoomPelletScale(shotTime).
	(2026-10-10, gun inspect) QueueInspectAction("BeginInspect" | "EndInspect", time?): the cosmetic gun inspect's
	requests, queued for ANY archetype while the gun is in hand (WeaponController's InspectGate decides when; the server
	publishes the record attribute InspectEndsAt so the other clients play it too).
	Owner: Chat 07. Archetypes: Chat 12 (Roller, Charger, Blaster, Dualies, Slosher, Splatling).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Ballistics = require(script.Parent.Ballistics)
local ShotMath = require(script.Parent.ShotMath)
local Spread = require(script.Parent.Spread)
local WeaponData = require(script.Parent.WeaponData)
local Zoom = require(script.Parent.Zoom)

type ShotSpec = Combat.ShotSpec
type ImpactInfo = Combat.ImpactInfo
type ReticleState = Combat.ReticleState
type WeaponFireRequest = Combat.WeaponFireRequest
type WeaponActionRequest = Combat.WeaponActionRequest
type WeaponActionKind = Combat.WeaponActionKind
type WeaponDefinition = WeaponData.WeaponDefinition
type DodgeRollRequest = Net.DodgeRollRequest

local FRAMEWORK = WeaponData.Framework
local FIRE_BUFFER = PlayerConfig.Movement.FireBuffer
local ZOOM = FRAMEWORK.Zoom

-- Where the shot leaves and where it is aimed (muzzle, LOS fallback and convergence already applied).
export type AimSolution = {
	Origin: Vector3,
	Direction: Vector3, -- unit, muzzle -> aim point (or the camera ray)
	AimPoint: Vector3,
}

-- A capsule the visual projectile may stop at (predicted hits on other combatants).
export type HitTarget = { CombatantId: number, Feet: Vector3, Height: number }

-- A live laser sight: origin, unit direction, maximum length (walls shorten it) and width; nil hides it.
export type LaserProvider = () -> (Vector3?, Vector3?, number?, number?)

-- The subset of ProjectileRenderer the framework uses (Client/Rendering/ProjectileRenderer).
export type Renderer = {
	Spawn: (self: any, kind: string, origin: Vector3, velocity: Vector3, data: { [string]: any }?) -> number,
	PlayImpact: (self: any, position: Vector3, normal: Vector3, color: Color3, size: number) -> (),
	-- Chat 12 visuals (optional so spec fakes stay small).
	PlayBurst: ((self: any, position: Vector3, color: Color3, radius: number) -> ())?, -- blaster explosion
	PlayExplosion: ((self: any, position: Vector3, color: Color3, radius: number) -> ())?, -- Ink RPG fireball
	PlayBeam: ((self: any, from: Vector3, to: Vector3, color: Color3, width: number) -> ())?, -- charger shot
	-- Laser sight under `key` (nil provider removes it); it also disappears `ttl` seconds after the last call.
	SetLaser: ((self: any, key: string, provider: LaserProvider?, color: Color3?, ttl: number?) -> ())?,
}

export type Context = {
	Now: () -> number, -- shared clock (workspace:GetServerTimeNow())
	GetCombatantId: () -> number?,
	NextSeq: () -> number, -- RequestWeaponFire sequence (per session, strictly increasing)
	NextActionSeq: () -> number, -- RequestWeaponAction sequence
	GetState: () -> number, -- predicted CharacterState id
	-- Movement allows a shot now: kid form, CanFire state, emerge delay over, controls free
	-- (MovementController:CanFire on the client).
	IsMovementReady: () -> boolean,
	GetInk: () -> number, -- predicted ink
	SpendInk: (amount: number) -> (),
	IsControlsLocked: () -> boolean,
	GetAimSolution: () -> AimSolution?,
	GetCrosshairTarget: () -> number?,
	GetInkColor: () -> Color3,
	GetHitTargets: (() -> { HitTarget })?,
	Renderer: Renderer?,
	OnEmptyClick: (() -> ())?,
	-- Chat 12 (optional):
	GetFeet: (() -> Vector3?)?, -- gameplay feet of the local character (ShotMath.GetFeet)
	GetMoveInput: (() -> Vector3)?, -- world-space horizontal move input, magnitude 0..1
	NextDodgeSeq: (() -> number)?, -- RequestDodgeRoll sequence
	-- MovementController:StartDodgeRoll (kid, grounded, free control); false = refused.
	StartDodgeRoll: ((direction: Vector3, distance: number, duration: number) -> boolean)?,
	PlayCue: ((cue: string, position: Vector3?) -> ())?, -- AudioController one-shot (nil position = 2D)
	OnLocalImpact: ((impact: ImpactInfo) -> ())?, -- a predicted impact (WeaponController.LocalImpact)
	-- Wave H (Chat 32, optional): the active slot's magazine (WeaponController's Arsenal prediction).
	GetAmmo: (() -> number?)?, -- rounds in the magazine; nil = no magazine (the weapon spends ink per shot)
	SpendRound: (() -> boolean)?, -- spends one predicted round; false when the magazine is empty
	IsWeaponReady: (() -> boolean)?, -- the weapon is in hand: the slot switch is over, no reload running
}

local WeaponClient = {}
WeaponClient.__index = WeaponClient

type Fields = {
	WeaponId: string,
	Archetype: Combat.ArchetypeId,
	Definition: WeaponDefinition,
	Context: Context,
	State: { [string]: any }, -- archetype-owned runtime state
	_hooks: Hooks,
	_primaryDown: boolean,
	_pressTime: number?,
	_firingUntil: number,
	_lastEmptyClick: number,
	_cones: { [number]: number },
	_actions: { WeaponActionRequest },
	_dodges: { DodgeRollRequest },
	_equipped: boolean,
	_destroyed: boolean,
	_zoomSince: number?, -- (2026-10-07) Context.Now() of the BeginZoom; nil = not zoomed
	_zoomChangedAt: number, -- when the zoom last went in or out (Framework.Zoom.MinChangeInterval)
}

export type Weapon = typeof(setmetatable({} :: Fields, WeaponClient))

--[[
	Archetype hooks. `Step` is the firing model: advance timers by dt and append the shots that leave
	this frame (use weapon:FireShot). Everything else is optional.
]]
export type Hooks = {
	Step: (weapon: Weapon, dt: number, out: { ShotSpec }) -> (),
	Reset: ((weapon: Weapon) -> ())?,
	OnBeginPrimary: ((weapon: Weapon) -> ())?,
	OnEndPrimary: ((weapon: Weapon) -> ())?,
	OnSecondary: ((weapon: Weapon) -> ())?,
	GetSpread: ((weapon: Weapon) -> number)?, -- current cone (degrees) for the reticle
	GetCharge: ((weapon: Weapon) -> number?)?,
	GetMoveSpeed: ((weapon: Weapon) -> number?)?, -- overrides the firing speed rule
	IsBusy: ((weapon: Weapon) -> boolean)?,
	RenderShot: ((weapon: Weapon, shot: ShotSpec) -> ())?,
	RenderImpact: ((weapon: Weapon, impact: ImpactInfo) -> ())?,
	SendsActions: boolean?, -- BeginPrimary/EndPrimary/Secondary become RequestWeaponAction
	-- Chat 12 (optional):
	OnJumpPressed: ((weapon: Weapon) -> boolean)?, -- true = the press was used (a dodge roll, not a jump)
	IsMovementLocked: ((weapon: Weapon) -> boolean)?, -- steering and jumping locked (a dodge roll)
	IsAimHeld: ((weapon: Weapon) -> boolean)?, -- hold the aim pose (charging, rolling, heaving...)
	GetCameraEffects: ((weapon: Weapon) -> (number?, number?))?, -- FOV kick (degrees, < 0 zooms), boom delta
	OnUnequip: ((weapon: Weapon) -> ())?, -- drop presentation state (lasers...)
	MinInk: ((weapon: Weapon) -> number)?, -- ink needed to start firing (CanFire / reticle); default InkCost
	-- The weapon's sound loop right now (cue, pitch, volume): charge / spin / roll loops (nil = none).
	GetLoop: ((weapon: Weapon) -> (string?, number?, number?))?,
}

function WeaponClient.new(definition: WeaponDefinition, context: Context, hooks: Hooks): Weapon
	if type(definition) ~= "table" or type(definition.Id) ~= "string" then
		error("WeaponClient.new: definition must be a WeaponConfig entry", 2)
	end
	if type(hooks) ~= "table" or type(hooks.Step) ~= "function" then
		error("WeaponClient.new: hooks.Step is required", 2)
	end
	local self = setmetatable({
		WeaponId = definition.Id,
		Archetype = definition.Archetype,
		Definition = definition,
		Context = context,
		State = {},
		_hooks = hooks,
		_primaryDown = false,
		_pressTime = nil,
		_firingUntil = -math.huge,
		_lastEmptyClick = -math.huge,
		_cones = {},
		_actions = {},
		_dodges = {},
		_equipped = false,
		_destroyed = false,
		_zoomSince = nil,
		_zoomChangedAt = -math.huge,
	} :: Fields, WeaponClient)
	if hooks.Reset then
		hooks.Reset(self)
	end
	return self
end

------------------------------------------------------------------------------------------------
-- Types/Combat.WeaponClient
------------------------------------------------------------------------------------------------

function WeaponClient.Equip(self: Weapon)
	self._equipped = true
	self._primaryDown = false
	self._pressTime = nil
	self._zoomSince = nil
	self._zoomChangedAt = -math.huge
	if self._hooks.Reset then
		self._hooks.Reset(self)
	end
end

function WeaponClient.Unequip(self: Weapon)
	if self._primaryDown then
		self:EndPrimary()
	end
	if self._zoomSince ~= nil then
		self._zoomSince = nil
		self:_queueZoomAction("EndZoom", self.Context.Now())
	end
	if self._hooks.OnUnequip and self._equipped then
		self._hooks.OnUnequip(self)
	end
	self._equipped = false
	self._pressTime = nil
	self._firingUntil = -math.huge
	table.clear(self._cones)
	table.clear(self._dodges)
end

function WeaponClient.BeginPrimary(self: Weapon)
	if self._primaryDown then
		return
	end
	self._primaryDown = true
	self._pressTime = self.Context.Now()
	self:_queueAction("BeginPrimary")
	if self._hooks.OnBeginPrimary then
		self._hooks.OnBeginPrimary(self)
	end
end

function WeaponClient.EndPrimary(self: Weapon)
	if not self._primaryDown then
		return
	end
	self._primaryDown = false
	self:_queueAction("EndPrimary")
	if self._hooks.OnEndPrimary then
		self._hooks.OnEndPrimary(self)
	end
end

function WeaponClient.UseSecondary(self: Weapon)
	self:_queueAction("Secondary")
	if self._hooks.OnSecondary then
		self._hooks.OnSecondary(self)
	end
end

-- Could a shot leave right now (reticle / HUD)? Ink included (hooks.MinInk for charge weapons); wave H:
-- a round in the magazine for weapons with one.
function WeaponClient.CanFire(self: Weapon): boolean
	if self:UsesMagazine() then
		return self:CanUseWeapon() and self:HasRound()
	end
	local needed = if self._hooks.MinInk then self._hooks.MinInk(self) else self.Definition.InkCost
	return self:CanUseWeapon() and self.Context.GetInk() >= needed
end

-- Wave H (Chat 32): this weapon fires rounds from a magazine (its definition has one and the context
-- predicts it) instead of spending ink per shot.
function WeaponClient.UsesMagazine(self: Weapon): boolean
	local getAmmo = self.Context.GetAmmo
	return self.Definition.Magazine ~= nil and getAmmo ~= nil and getAmmo() ~= nil
end

-- Wave H (Chat 32): a round is in the magazine (always true for ink weapons).
function WeaponClient.HasRound(self: Weapon): boolean
	if not self:UsesMagazine() then
		return true
	end
	local getAmmo = self.Context.GetAmmo :: () -> number?
	return (getAmmo() or 0) >= 1
end

function WeaponClient.Predict(self: Weapon, dt: number): { ShotSpec }
	local shots: { ShotSpec } = {}
	if self._destroyed or not self._equipped then
		return shots
	end
	self._hooks.Step(self, dt, shots)
	return shots
end

function WeaponClient.BuildServerRequest(self: Weapon, shot: ShotSpec): WeaponFireRequest
	return {
		Seq = shot.Seq,
		WeaponId = shot.WeaponId,
		Origin = shot.Origin,
		Direction = shot.Direction,
		ClientTime = shot.ClientTime,
		Charge = shot.Charge,
		Variant = shot.Variant,
	}
end

function WeaponClient.RenderShot(self: Weapon, shot: ShotSpec)
	if self._hooks.RenderShot then
		self._hooks.RenderShot(self, shot)
	end
	self._cones[shot.Seq] = nil
end

function WeaponClient.RenderImpact(self: Weapon, impact: ImpactInfo)
	-- Chat 12: predicted impacts reach FX/audio at once (WeaponController.LocalImpact).
	local onLocalImpact = self.Context.OnLocalImpact
	if impact.Predicted and onLocalImpact ~= nil then
		onLocalImpact(impact)
	end
	if self._hooks.RenderImpact then
		self._hooks.RenderImpact(self, impact)
		return
	end
	local renderer = self.Context.Renderer
	local paint = self.Definition.Paint
	if renderer ~= nil then
		renderer:PlayImpact(impact.Position, impact.Normal, self.Context.GetInkColor(), if paint then paint.ImpactRadius else 2)
	end
end

function WeaponClient.GetReticleState(self: Weapon): ReticleState
	local context = self.Context
	return {
		Kind = self.Definition.Reticle,
		Spread = if self._hooks.GetSpread then self._hooks.GetSpread(self) else 0,
		Charge = if self._hooks.GetCharge then self._hooks.GetCharge(self) else nil,
		CanFire = self:CanFire(),
		LowInk = context.GetInk() < FRAMEWORK.LowInkThreshold,
		TargetHostile = context.GetCrosshairTarget() ~= nil,
		Zoom = self:GetZoom(),
	}
end

function WeaponClient.Destroy(self: Weapon)
	if self._destroyed then
		return
	end
	self:Unequip()
	self._destroyed = true
	table.clear(self._actions)
	table.clear(self._dodges)
end

------------------------------------------------------------------------------------------------
-- Framework queries used by WeaponController
------------------------------------------------------------------------------------------------

-- Kid top speed while firing (nil = normal run speed); while zoomed, at most the zoom's MoveSpeed.
function WeaponClient.GetMoveSpeed(self: Weapon): number?
	local speed: number? = nil
	if self._hooks.GetMoveSpeed then
		speed = self._hooks.GetMoveSpeed(self)
	elseif self.Context.Now() < self._firingUntil then
		speed = self.Definition.MoveSpeedFiring
	end
	if self._zoomSince ~= nil then
		return Zoom.MoveSpeed(Zoom.Params(self.Definition), speed)
	end
	return speed
end

function WeaponClient.IsBusy(self: Weapon): boolean
	return self._hooks.IsBusy ~= nil and self._hooks.IsBusy(self)
end

function WeaponClient.IsEquipped(self: Weapon): boolean
	return self._equipped and not self._destroyed
end

function WeaponClient.SendsActions(self: Weapon): boolean
	return self._hooks.SendsActions == true
end

-- Action requests queued since the last call (sent by WeaponController as RequestWeaponAction).
function WeaponClient.TakeActionRequests(self: Weapon): { WeaponActionRequest }
	local actions = self._actions
	self._actions = {}
	return actions
end

-- Dodge roll requests queued since the last call (sent by WeaponController as RequestDodgeRoll).
function WeaponClient.TakeDodgeRequests(self: Weapon): { DodgeRollRequest }
	local dodges = self._dodges
	self._dodges = {}
	return dodges
end

-- A jump press (InputController.JumpPressed): true when the weapon used it (Dualies dodge roll).
function WeaponClient.HandleJumpPressed(self: Weapon): boolean
	if self._destroyed or not self._equipped or self._hooks.OnJumpPressed == nil then
		return false
	end
	return self._hooks.OnJumpPressed(self) == true
end

-- Steering and jumping locked by the weapon (WeaponController holds a MovementController control lock).
function WeaponClient.IsMovementLocked(self: Weapon): boolean
	return self._equipped and self._hooks.IsMovementLocked ~= nil and self._hooks.IsMovementLocked(self)
end

-- The local puppet should hold its aim pose (CharacterVisualController "AimStart" / "AimEnd"); zoomed too.
function WeaponClient.IsAimHeld(self: Weapon): boolean
	if not self._equipped then
		return false
	end
	if self._zoomSince ~= nil then
		return true
	end
	return self._hooks.IsAimHeld ~= nil and self._hooks.IsAimHeld(self)
end

-- Camera FOV kick (degrees, negative zooms in) and boom delta (studs) while the weapon wants them. Zoomed:
-- the zoom's kick and boom, or the archetype's when they go deeper (a charging sniper keeps its scope).
-- (2026-10-15, InkShot Settings) zoomFovScale (nil = 1): the player's Aiming FOV Scale on the zoom's FOV kick only (not
-- the boom, not the archetype's charge zoom); camera only, the zoom's accuracy is unchanged (Zoom.ScaleKick).
function WeaponClient.GetCameraEffects(self: Weapon, zoomFovScale: number?): (number?, number?)
	if not self._equipped then
		return nil, nil
	end
	local fov: number?, boom: number? = nil, nil
	if self._hooks.GetCameraEffects ~= nil then
		fov, boom = self._hooks.GetCameraEffects(self)
	end
	if self._zoomSince ~= nil then
		local zoomFov, zoomBoom = Zoom.CameraEffects(Zoom.Params(self.Definition), zoomFovScale)
		fov, boom = Zoom.Combine(fov, zoomFov), Zoom.Combine(boom, zoomBoom)
	end
	return fov, boom
end

------------------------------------------------------------------------------------------------
-- (2026-10-07) Zoom: aiming down the sights (Shared/Weapons/Zoom)
------------------------------------------------------------------------------------------------

-- The weapon's Zoom block (nil: it cannot zoom).
function WeaponClient.GetZoomParams(self: Weapon): Zoom.Params?
	return Zoom.Params(self.Definition)
end

-- May the weapon aim down the sights now: a Zoom block, in hand, a known combatant, free controls and a kid
-- state that may fire. A reload or a slot switch keeps the zoom; squid form, a splat, a dodge roll or a
-- locked special end it.
function WeaponClient.CanZoom(self: Weapon): boolean
	if Zoom.Params(self.Definition) == nil or not self._equipped or self._destroyed then
		return false
	end
	local context = self.Context
	if context.GetCombatantId() == nil or context.IsControlsLocked() then
		return false
	end
	local stateId = context.GetState()
	return CharacterState.IsValidId(stateId) and CharacterState.GetInfo(stateId).CanFire
end

--[[
	The zoom button's state this frame (WeaponController calls it every frame, before the frame's shots).
	Zooms in while `wanted` and CanZoom, out otherwise; each change queues BeginZoom / EndZoom (ClientTime = the
	change). Changes are at least Framework.Zoom.MinChangeInterval apart (a quick re-press waits a few frames);
	leaving because zooming became impossible never waits. Returns whether the weapon is zoomed now.
]]
function WeaponClient.SetZoom(self: Weapon, wanted: boolean): boolean
	if Zoom.Params(self.Definition) == nil or not self._equipped or self._destroyed then
		return false
	end
	local possible = self:CanZoom()
	local want = wanted and possible
	local zoomed = self._zoomSince ~= nil
	if want == zoomed then
		return zoomed
	end
	local now = self.Context.Now()
	if possible and now - self._zoomChangedAt < ZOOM.MinChangeInterval then
		return zoomed
	end
	self._zoomChangedAt = now
	if want then
		self._zoomSince = now
		self:_queueZoomAction("BeginZoom", now)
	else
		self._zoomSince = nil
		self:_queueZoomAction("EndZoom", now)
	end
	return want
end

function WeaponClient.IsZoomed(self: Weapon): boolean
	return self._zoomSince ~= nil
end

-- How far the zoom has come at `time` (default now): 0..1, the same ramp the server reads for a shot.
function WeaponClient.GetZoom(self: Weapon, time: number?): number
	return Zoom.Factor(Zoom.Params(self.Definition), self._zoomSince, time or self.Context.Now())
end

-- The spread cone multiplier of a shot leaving at `time` (default now).
function WeaponClient.GetZoomSpreadScale(self: Weapon, time: number?): number
	return Zoom.SpreadScale(Zoom.Params(self.Definition), self:GetZoom(time))
end

-- The pellet cone multiplier of a shot leaving at `time` (default now).
function WeaponClient.GetZoomPelletScale(self: Weapon, time: number?): number
	return Zoom.PelletScale(Zoom.Params(self.Definition), self:GetZoom(time))
end

-- The sound loop the weapon wants now: cue, pitch, volume (WeaponController drives AudioController).
function WeaponClient.GetLoop(self: Weapon): (string?, number?, number?)
	if not self._equipped or self._destroyed or self._hooks.GetLoop == nil then
		return nil, nil, nil
	end
	return self._hooks.GetLoop(self)
end

-- A one-shot sound cue through the context (no-op without audio, e.g. in specs).
function WeaponClient.PlayCue(self: Weapon, cue: string, position: Vector3?)
	local play = self.Context.PlayCue
	if play ~= nil then
		play(cue, position)
	end
end

------------------------------------------------------------------------------------------------
-- Helpers for archetype hooks
------------------------------------------------------------------------------------------------

-- Primary held, or a press still inside the fire buffer.
function WeaponClient.IsTriggerActive(self: Weapon): boolean
	if self._primaryDown then
		return true
	end
	local pressed = self._pressTime
	return pressed ~= nil and self.Context.Now() - pressed <= FIRE_BUFFER
end

function WeaponClient.IsPrimaryDown(self: Weapon): boolean
	return self._primaryDown
end

-- The buffered press was used (a shot left): forget it.
function WeaponClient.ConsumePress(self: Weapon)
	self._pressTime = nil
end

-- A press that has not produced a shot yet and is still inside the fire buffer (press-edge weapons:
-- the roller's flick).
function WeaponClient.HasPendingPress(self: Weapon): boolean
	local pressed = self._pressTime
	return pressed ~= nil and self.Context.Now() - pressed <= FIRE_BUFFER
end

-- Inside the firing linger (MarkFiring within the last Framework.FiringLinger seconds).
function WeaponClient.IsFiringRecently(self: Weapon): boolean
	return self.Context.Now() < self._firingUntil
end

-- Queues a RequestDodgeRoll (world direction, magnitude = move input); nil without a dodge context.
function WeaponClient.QueueDodgeRoll(self: Weapon, direction: Vector3): DodgeRollRequest?
	local nextSeq = self.Context.NextDodgeSeq
	if nextSeq == nil or not self._equipped then
		return nil
	end
	local request: DodgeRollRequest = {
		Seq = nextSeq(),
		Direction = direction,
		ClientTime = self.Context.Now(),
	}
	table.insert(self._dodges, request)
	return request
end

-- Alive kid form that may fire, controls free, movement ready (emerge delay over), combatant known;
-- wave H: the weapon in hand (no slot switch or reload running).
function WeaponClient.CanUseWeapon(self: Weapon): boolean
	local context = self.Context
	if not self._equipped or self._destroyed or context.GetCombatantId() == nil or context.IsControlsLocked() then
		return false
	end
	local stateId = context.GetState()
	if not CharacterState.IsValidId(stateId) or not CharacterState.GetInfo(stateId).CanFire then
		return false
	end
	local ready = context.IsWeaponReady
	if ready ~= nil and not ready() then
		return false
	end
	return context.IsMovementReady()
end

-- Grounded per the CharacterState flag (the server resolves spread from the same confirmed state).
function WeaponClient.IsGrounded(self: Weapon): boolean
	local stateId = self.Context.GetState()
	return CharacterState.IsValidId(stateId) and CharacterState.GetInfo(stateId).Grounded
end

-- Re-arms the firing move speed (INKWAVE firingT: every frame the trigger is held).
function WeaponClient.MarkFiring(self: Weapon)
	self._firingUntil = self.Context.Now() + FRAMEWORK.FiringLinger
end

-- Spends predicted ink; false when the tank is too low (nothing spent). Wave H: a weapon with a
-- magazine spends one round instead (`amount` is ignored); false when the magazine is empty.
function WeaponClient.TrySpendInk(self: Weapon, amount: number): boolean
	if self:UsesMagazine() then
		local spend = self.Context.SpendRound
		return spend ~= nil and spend()
	end
	if self.Context.GetInk() < amount then
		return false
	end
	self.Context.SpendInk(amount)
	return true
end

-- Out-of-ink click with INKWAVE's repeat guard.
function WeaponClient.EmptyClick(self: Weapon)
	local now = self.Context.Now()
	if now - self._lastEmptyClick < FRAMEWORK.EmptyClickInterval then
		return
	end
	self._lastEmptyClick = now
	local callback = self.Context.OnEmptyClick
	if callback then
		callback()
	end
end

--[[
	The launch solution for this weapon: the context's muzzle/convergence plus INKWAVE's ballistic
	pitch correction for weapons that use it. nil when there is no character/camera.
]]
function WeaponClient.GetAimSolution(self: Weapon): AimSolution?
	local solution = self.Context.GetAimSolution()
	if solution == nil then
		return nil
	end
	local projectile = self.Definition.Projectile
	if projectile == nil or not projectile.BallisticSolve then
		return solution
	end
	local corrected = Ballistics.CorrectDirection(
		solution.Origin,
		solution.Direction,
		solution.AimPoint,
		projectile.Speed,
		projectile,
		self.Definition.Range
	)
	return { Origin = solution.Origin, Direction = corrected, AimPoint = solution.AimPoint }
end

--[[
	Builds the ShotSpec for a shot leaving at `clientTime` (Seq, deterministic Seed, origin and
	pre-spread direction) and remembers its spread cone for RenderShot.
]]
function WeaponClient.FireShot(
	self: Weapon,
	solution: AimSolution,
	clientTime: number,
	cone: number?,
	charge: number?,
	variant: string?
): ShotSpec
	local combatantId = self.Context.GetCombatantId() or 0
	local seq = self.Context.NextSeq()
	if cone ~= nil then
		self._cones[seq] = cone
	end
	self._pressTime = nil
	return {
		Seq = seq,
		WeaponId = self.WeaponId,
		Origin = solution.Origin,
		Direction = solution.Direction.Unit,
		ClientTime = clientTime,
		Charge = charge,
		Variant = variant,
		Seed = ShotMath.ShotSeed(combatantId, seq),
	}
end

-- The spread cone recorded for a predicted shot (0 when unknown).
function WeaponClient.GetShotCone(self: Weapon, seq: number): number
	return self._cones[seq] or 0
end

-- The direction the server will give this shot: the request direction deviated by its seed.
function WeaponClient.GetFinalDirection(self: Weapon, shot: ShotSpec): Vector3
	return Spread.Deviate(shot.Direction, self:GetShotCone(shot.Seq), Random.new(shot.Seed))
end

function WeaponClient._queueAction(self: Weapon, action: WeaponActionKind)
	if not self._hooks.SendsActions or not self._equipped then
		return
	end
	table.insert(self._actions, {
		Seq = self.Context.NextActionSeq(),
		WeaponId = self.WeaponId,
		Action = action,
		ClientTime = self.Context.Now(),
	})
end

-- (2026-10-07) BeginZoom / EndZoom go out for every archetype (the server needs them for the shots' cones).
function WeaponClient._queueZoomAction(self: Weapon, action: WeaponActionKind, time: number)
	if not self._equipped then
		return
	end
	table.insert(self._actions, {
		Seq = self.Context.NextActionSeq(),
		WeaponId = self.WeaponId,
		Action = action,
		ClientTime = time,
	})
end

--[[
	(2026-10-10, gun inspect) BeginInspect / EndInspect: the cosmetic gun inspect (reference/gun_inspect). Queued like
	the zoom's actions, for ANY archetype, only while the gun is in hand; WeaponController drains them with the frame's
	other actions (TakeActionRequests -> RequestWeaponAction). ClientTime = `time` (default Context.Now()). Returns the
	queued request, nil when the weapon is not in hand.
	(2026-11-10, weapon inspect build) HoldInspect / ResumeInspect too: the Showcase inspect held still and let go.
]]
function WeaponClient.QueueInspectAction(self: Weapon, action: WeaponActionKind, time: number?): WeaponActionRequest?
	if action ~= "BeginInspect" and action ~= "EndInspect" and action ~= "HoldInspect" and action ~= "ResumeInspect" then
		error(string.format("WeaponClient:QueueInspectAction: BeginInspect or EndInspect expected (got %s)", tostring(action)), 2)
	end
	if not self._equipped or self._destroyed then
		return nil
	end
	local request: WeaponActionRequest = {
		Seq = self.Context.NextActionSeq(),
		WeaponId = self.WeaponId,
		Action = action,
		ClientTime = if time ~= nil then time else self.Context.Now(),
	}
	table.insert(self._actions, request)
	return request
end

return WeaponClient
