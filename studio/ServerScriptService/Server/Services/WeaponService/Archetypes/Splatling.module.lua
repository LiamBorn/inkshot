--!strict
--[[
	Splatling behaviour (server) — Gyre Splatling. INKWAVE_Weapons.md §B.7 (weapons.js:337-383).

	The spin-up clock is the server's: BeginPrimary starts it at max(press ClientTime, last stream end
	+ CooldownAfterStream). Every stream shot carries the stream's charge (Charge). Validate:
	  * a shot inside the running stream window [start, start + lerp(0.3, 1.7, c)] must repeat that
	    stream's charge and may not exceed the stream's shot count (MaxShots) — "Charge" / "BurstShots";
	  * otherwise it starts a new stream: a spin-up must be running (else "NotCharging"; a charge released
	    earlier cannot stream later) and the charge may not exceed the linear spin-up the server saw
	    (+ ChargeTolerance) — "ChargeTime" (Weapon.Charge).
	The rate check spaces stream shots by FireInterval (0.066 s); 0.6 ink per shot. Resolve opens the
	stream on its first shot (bloom reset to 0), then one Shooter-family round per shot: 28 flat
	damage, 160 studs/s, cone 3.2 / 7 degrees x lerp(0.6, 1, bloom), +0.05 bloom per shot, impact r 3.2 and
	drips r 1.68 every 4.8 studs. Busy (kid refill blocked) while spinning up or streaming.
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local SplatlingRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.SplatlingRules)
local WeaponTypes = require(script.Parent.Parent.WeaponTypes)
local ServerKit = require(script.Parent.Common.ServerKit)

type ServerContext = WeaponTypes.ServerContext
type Runtime = WeaponTypes.Runtime
type WeaponDefinition = WeaponTypes.WeaponDefinition

type Stream = { Start: number, End: number, Charge: number, Shots: number }

type SplatlingState = {
	TriggerHeld: boolean,
	ChargeStart: number?,
	ReleasedAt: number?,
	Stream: Stream?,
	BloomAfter: number,
	LastShotTime: number?,
	Busy: boolean,
}

local function stateOf(runtime: Runtime): SplatlingState
	return runtime.ArchetypeState :: any
end

-- The running stream a shot at `clientTime` belongs to (nil = the shot would open a new one).
local function streamFor(definition: WeaponDefinition, state: SplatlingState, clientTime: number): Stream?
	local stream = state.Stream
	if stream == nil then
		return nil
	end
	local tolerance = SplatlingRules.Params(definition).StreamTolerance
	if clientTime >= stream.Start - tolerance and clientTime <= stream.End + tolerance then
		return stream
	end
	return nil
end

local Splatling: WeaponTypes.Behaviour = {
	Archetype = "Splatling",

	NewState = function(_definition: WeaponDefinition): { [string]: any }
		return {
			TriggerHeld = false,
			ChargeStart = nil,
			ReleasedAt = nil,
			Stream = nil,
			BloomAfter = 0,
			LastShotTime = nil,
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
			local start = math.min(request.ClientTime, now)
			local stream = state.Stream
			if stream ~= nil then
				start = math.max(start, stream.End + SplatlingRules.Params(definition).CooldownAfterStream)
			end
			state.ChargeStart = start
		elseif request.Action == "EndPrimary" then
			state.TriggerHeld = false
			state.ReleasedAt = math.min(request.ClientTime, now)
		end
		return true, nil
	end,

	Validate = function(_context: ServerContext, runtime: Runtime, request, time: number): (boolean, string?, string?)
		local definition = runtime.Definition :: WeaponDefinition
		local params = SplatlingRules.Params(definition)
		-- (audit 2026-11-12, D2 / server_match#4) the spin-up is judged at a time never ahead of the server's clock
		local clientTime = math.min(request.ClientTime, time)
		local charge = request.Charge
		if type(charge) ~= "number" then
			return false, "Charge", "Weapon.Malformed"
		end
		local state = stateOf(runtime)
		local stream = streamFor(definition, state, clientTime)
		if stream ~= nil then
			if math.abs(charge - stream.Charge) > 1e-3 then
				return false, "Charge", "Weapon.Charge"
			end
			if stream.Shots >= SplatlingRules.MaxShots(definition, stream.Charge) then
				return false, "BurstShots", "Weapon.FireRate"
			end
			return true, nil, nil
		end
		local start = state.ChargeStart
		if start == nil or clientTime < start - params.StreamTolerance then
			return false, "NotCharging", "Weapon.Charge"
		end
		local released = state.ReleasedAt
		if not state.TriggerHeld and (released == nil or clientTime > released + params.ChargeTolerance) then
			return false, "NotCharging", "Weapon.Charge"
		end
		local allowed = SplatlingRules.ChargeAt(definition, clientTime - start + params.ChargeTolerance)
		if charge > allowed + 1e-3 then
			return false, "ChargeTime", "Weapon.Charge"
		end
		return true, nil, nil
	end,

	Resolve = function(context: ServerContext, shot: WeaponTypes.ValidatedShot): WeaponTypes.ResolvedShot?
		local definition = shot.Definition
		local spreadParams = definition.Spread
		if definition.Projectile == nil or spreadParams == nil then
			return nil
		end
		local params = SplatlingRules.Params(definition)
		local state = stateOf(shot.Runtime)
		local charge = math.clamp(shot.Request.Charge or 0, 0, 1)
		local stream = streamFor(definition, state, shot.ClientTime)
		if stream == nil then
			local opened: Stream = {
				Start = shot.ClientTime,
				End = shot.ClientTime + SplatlingRules.StreamWindow(definition, charge),
				Charge = charge,
				Shots = 0,
			}
			stream = opened
			state.Stream = opened
			state.BloomAfter = 0
			state.LastShotTime = nil
			-- Still held after the release request races: the next spin-up waits for the stream.
			state.ChargeStart = if state.TriggerHeld then opened.End + params.CooldownAfterStream else nil
		end
		local current = stream :: Stream
		current.Shots += 1
		local last = state.LastShotTime
		local bloom = if last ~= nil
			then Spread.BloomBeforeShot(state.BloomAfter, shot.ClientTime - last, definition.FireInterval, spreadParams.BloomRecoveryTime)
			else 0
		local cone = Spread.ConeDegrees(spreadParams, shot.Grounded, bloom)
		state.BloomAfter = Spread.BloomAfterShot(bloom, spreadParams.BloomPerShot)
		state.LastShotTime = shot.ClientTime
		local direction = Spread.Deviate(shot.Direction, cone, Random.new(shot.Seed))
		context.Projectiles:Spawn(ServerKit.RoundSpec(shot, direction))
		return { Direction = direction, Seed = shot.Seed, Charge = current.Charge }
	end,

	Step = function(context: ServerContext, runtime: Runtime, _dt: number)
		local state = stateOf(runtime)
		if not ServerKit.IsAlive(context, runtime.CombatantId) then
			state.TriggerHeld = false
			state.ChargeStart = nil
			state.Busy = false
			return
		end
		local now = context.Now()
		local start = state.ChargeStart
		-- Chat 24B (W7): no spin-up builds while the splatling cannot fire (squid, locked controls, a
		-- special): a held trigger's clock restarts when it can fire again, a latency allowance early.
		local canFire = context.CanFire
		if state.TriggerHeld and start ~= nil and canFire ~= nil and not canFire(runtime.CombatantId) then
			local allowance = if context.TimingAllowance ~= nil then context.TimingAllowance(runtime.CombatantId) else 0
			start = math.max(start, now - allowance)
			state.ChargeStart = start
		end
		local spinning = state.TriggerHeld and start ~= nil and now >= start
		local stream = state.Stream
		state.Busy = spinning or (stream ~= nil and now <= stream.End)
	end,

	IsBusy = function(runtime: Runtime): boolean
		return stateOf(runtime).Busy
	end,
}

return table.freeze(Splatling)
