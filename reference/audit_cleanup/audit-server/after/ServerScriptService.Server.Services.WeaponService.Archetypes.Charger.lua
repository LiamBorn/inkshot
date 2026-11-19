--!strict
--[[
	Charger behaviour (server) — Ink Sniper. INKWAVE_Weapons.md §B.3 (weapons.js:142-174, 915-960).

	The charge clock is the server's: BeginPrimary (action stream) starts it at max(press ClientTime,
	last shot + FireInterval) — held through a cooldown the next charge starts when the cooldown ends.
	Validate: the shot must carry Charge >= MinCharge; a charge must be running (a BeginPrimary, or the
	trigger still held); the claimed charge may not exceed the S-curve value of the time the server saw
	it charging (+ ChargeTolerance) — else "ChargeTime" (Weapon.Charge). InkCost = 18 x max(0.12, c).
	Resolve: a lag-compensated ProjectileService:Hitscan from the validated muzzle over lerp(44, 108, c)
	with the 2.08-stud hit radius: the nearest hostile before the wall takes 160 at full charge
	(>= 0.999) or lerp(40, 99.2, c) (never a one-shot); splats every 4.8 studs along the beam, projected
	onto the ground within 14 studs (r 2.2 x (0.8 + 0.4 c), stretched 1.2), and an end splat on the wall
	/ floor it met without a victim (r 4.8 x (0.6 + 0.4 c)).
	Telegraph (the laser sight other players see): while charging, a cosmetic ShotFired "ChargeBegin"
	then "ChargeHold" every TelegraphInterval carrying the charge and the relayed aim; "ChargeEnd" when
	the charge is dropped without a shot (the shot itself ends it). Busy while charging.
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local WeaponTypes = require(script.Parent.Parent.WeaponTypes)
local ServerKit = require(script.Parent.Common.ServerKit)

type ServerContext = WeaponTypes.ServerContext
type Runtime = WeaponTypes.Runtime
type WeaponDefinition = WeaponTypes.WeaponDefinition

type ChargerState = {
	TriggerHeld: boolean,
	ChargeStart: number?, -- server-clock start of the running charge (nil = none)
	ReleasedAt: number?, -- EndPrimary ClientTime (a released charge cannot be fired later)
	LastShotTime: number?,
	TelegraphLive: boolean,
	NextTelegraph: number,
	Busy: boolean,
}

local FULL_TAGS = table.freeze({ "Direct", "FullCharge" })
local PARTIAL_TAGS = table.freeze({ "Direct", "Partial" })
local FRAMEWORK = WeaponData.Framework

local function stateOf(runtime: Runtime): ChargerState
	return runtime.ArchetypeState :: any
end

local function isCharging(state: ChargerState, now: number): boolean
	local start = state.ChargeStart
	return state.TriggerHeld and start ~= nil and now >= start
end

-- The laser-sight telegraph: the shooter's muzzle and relayed aim (their facing when none).
local function telegraph(context: ServerContext, runtime: Runtime, variant: string, now: number)
	local id = runtime.CombatantId
	local definition = runtime.Definition :: WeaponDefinition
	local root = context.GetRootPart(id)
	if root == nil then
		return
	end
	local yaw, pitch = context.GetAim(id)
	local direction = if yaw ~= nil and pitch ~= nil then Spread.FromYawPitch(yaw, pitch) else root.CFrame.LookVector
	local chest = ShotMath.GetChest(ShotMath.GetFeet(root.Position))
	local state = stateOf(runtime)
	local start = state.ChargeStart
	local charge = if start ~= nil then ChargerRules.ChargeAt(definition, math.max(0, now - start)) else 0
	context.SendTelegraph(id, {
		ShooterId = id,
		WeaponId = definition.Id,
		Origin = ShotMath.GetMuzzle(chest, direction),
		Direction = direction,
		Seed = 0,
		ServerTime = now,
		Charge = charge,
		Variant = variant,
	})
end

local Charger: WeaponTypes.Behaviour = {
	Archetype = "Charger",

	NewState = function(_definition: WeaponDefinition): { [string]: any }
		return {
			TriggerHeld = false,
			ChargeStart = nil,
			LastShotTime = nil,
			TelegraphLive = false,
			NextTelegraph = 0,
			Busy = false,
		}
	end,

	OnAction = function(context: ServerContext, runtime: Runtime, request): (boolean, string?)
		local state = stateOf(runtime)
		local definition = runtime.Definition :: WeaponDefinition
		local now = context.Now()
		if request.Action == "BeginPrimary" then
			state.TriggerHeld = true
			state.ReleasedAt = nil
			local last = state.LastShotTime
			local start = math.min(request.ClientTime, now)
			if last ~= nil then
				start = math.max(start, last + definition.FireInterval)
			end
			state.ChargeStart = start
		elseif request.Action == "EndPrimary" then
			state.TriggerHeld = false
			state.ReleasedAt = math.min(request.ClientTime, now)
			if state.TelegraphLive then
				state.TelegraphLive = false
				telegraph(context, runtime, "ChargeEnd", now)
			end
		end
		return true, nil
	end,

	Validate = function(_context: ServerContext, runtime: Runtime, request, time: number): (boolean, string?, string?)
		local definition = runtime.Definition :: WeaponDefinition
		local params = ChargerRules.Params(definition)
		-- (audit 2026-11-12, D2 / server_match#4) the charge is judged at a time never ahead of the server's clock
		local clientTime = math.min(request.ClientTime, time)
		local charge = request.Charge
		if type(charge) ~= "number" or charge < params.MinCharge - 1e-3 then
			return false, "Charge", "Weapon.Malformed"
		end
		local state = stateOf(runtime)
		local start = state.ChargeStart
		if start == nil then
			return false, "NotCharging", "Weapon.Charge"
		end
		local released = state.ReleasedAt
		if not state.TriggerHeld and (released == nil or clientTime > released + params.ChargeTolerance) then
			return false, "NotCharging", "Weapon.Charge"
		end
		local held = math.max(0, clientTime - start + params.ChargeTolerance)
		local allowed = math.max(params.MinCharge, ChargerRules.ChargeAt(definition, held))
		if charge > allowed + 1e-3 then
			return false, "ChargeTime", "Weapon.Charge"
		end
		return true, nil, nil
	end,

	InkCost = function(definition: WeaponDefinition, request, _runtime: Runtime): number
		return ChargerRules.InkCost(definition, request.Charge or 0)
	end,

	Resolve = function(context: ServerContext, shot: WeaponTypes.ValidatedShot): WeaponTypes.ResolvedShot?
		local definition = shot.Definition
		local params = ChargerRules.Params(definition)
		local state = stateOf(shot.Runtime)
		local charge = math.clamp(shot.Request.Charge or 0, params.MinCharge, 1)
		local direction = shot.Direction
		local range = ChargerRules.Range(definition, charge)
		local hit = context.Projectiles:Hitscan(shot.CombatantId, shot.Origin, direction, range, ChargerRules.HitRadius(definition), shot.ViewDelay)
		local length = if hit ~= nil then hit.Distance else range
		local ownerId = shot.CombatantId
		if hit ~= nil and hit.CombatantId ~= nil then
			-- Wave H (Chat 32): the beam's hit zone scales the charge damage (a full charge on the head
			-- one-shots: 120 x 1.75 = 210).
			local zone = hit.Zone
			context.ApplyDamage({
				VictimId = hit.CombatantId,
				AttackerId = ownerId,
				Amount = HitZones.Apply(ChargerRules.Damage(definition, charge), zone, definition),
				SourceKind = "Weapon",
				WeaponId = definition.Id,
				SourcePosition = shot.Origin,
				Tags = HitZones.Tags(if ChargerRules.IsFull(definition, charge) then FULL_TAGS else PARTIAL_TAGS, zone),
			})
		end
		-- Ink along the beam, projected onto the ground below it.
		local source = { OwnerId = shot.PaintOwnerId, CombatantId = ownerId, Kind = "Weapon" } :: any
		local lineRadius = params.LinePaintRadius * (0.8 + 0.4 * charge)
		for _, distance in ChargerRules.LinePoints(definition, length) do
			ServerKit.PaintBelow(context, source, shot.Origin + direction * distance, lineRadius, params.LinePaintProbe, {
				Direction = direction,
				Stretch = params.LinePaintStretch,
			})
		end
		if hit ~= nil and hit.CombatantId == nil and hit.Normal ~= nil and shot.PaintOwnerId > 0 then
			local normal = hit.Normal :: Vector3
			context.Paint(source, {
				Position = hit.Position + normal * FRAMEWORK.ImpactNormalOffset,
				Radius = params.EndSplatRadius * (0.6 + 0.4 * charge),
				Normal = normal,
				Direction = direction,
				Stretch = params.EndSplatStretch,
			})
		end
		state.LastShotTime = shot.ClientTime
		state.ChargeStart = if state.TriggerHeld then shot.ClientTime + definition.FireInterval else nil
		state.TelegraphLive = false -- the shot's ShotFired ends the laser on every client
		return { Direction = direction, Seed = shot.Seed, Charge = charge }
	end,

	Step = function(context: ServerContext, runtime: Runtime, _dt: number)
		local state = stateOf(runtime)
		local definition = runtime.Definition
		if definition == nil then
			return
		end
		local now = context.Now()
		if not ServerKit.IsAlive(context, runtime.CombatantId) then
			-- A splat loses the charge (INKWAVE resets the runner).
			if state.TelegraphLive then
				telegraph(context, runtime, "ChargeEnd", now)
			end
			state.TriggerHeld = false
			state.ChargeStart = nil
			state.TelegraphLive = false
			state.Busy = false
			return
		end
		-- Chat 24B (W7): no charge builds while the charger cannot fire (squid, locked controls, a
		-- special): a held trigger's clock restarts when it can fire again, a latency allowance early
		-- (the client restarts its own charge as soon as it can fire).
		local start = state.ChargeStart
		local canFire = context.CanFire
		if start ~= nil and canFire ~= nil and not canFire(runtime.CombatantId) then
			local allowance = if context.TimingAllowance ~= nil then context.TimingAllowance(runtime.CombatantId) else 0
			state.ChargeStart = math.max(start, now - allowance)
		end
		local charging = isCharging(state, now)
		state.Busy = charging
		if charging and (not state.TelegraphLive or now >= state.NextTelegraph) then
			local params = ChargerRules.Params(definition)
			telegraph(context, runtime, if state.TelegraphLive then "ChargeHold" else "ChargeBegin", now)
			state.TelegraphLive = true
			state.NextTelegraph = now + params.TelegraphInterval
		end
	end,

	IsBusy = function(runtime: Runtime): boolean
		return stateOf(runtime).Busy
	end,
}

return table.freeze(Charger)
