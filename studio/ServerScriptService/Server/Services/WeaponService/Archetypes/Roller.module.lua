--!strict
--[[
	Roller behaviour (server) — Swell Roller. INKWAVE_Weapons.md §B.2 (weapons.js:179-245, 894-913).

	Flick (RequestWeaponFire, Variant "Flick" | "FlickVertical"): Validate requires the press that
	started its wind-up (a BeginPrimary action whose ClientTime lies FlickWindup (- tolerance) to
	FlickWindup + fire buffer + PressWindowSlack before the shot, one flick per press) and a flick
	variant; the rate check spaces flicks by FireInterval (0.62 s); FlickInk (9) is charged. Resolve
	builds the 9 drops from the seed (Common/RollerRules, the same drops the shooter and remote players
	draw) and spawns them: gravity 104, drag 0.4, 1.4 s; a drop that meets a body deals
	lerp(125, 30, distance from launch / 28) (every drop counts, INKWAVE; DropHitsPerVictim caps it),
	a drop that lands paints r 4 x U(0.85, 1.15) x U(0.85, 1.15) stretched 0.7, drips every 7.2 studs.
	Rolling (Step, every server frame): trigger held (action stream), grounded kid state, ink >
	RollMinInk and the flick cooldown <= RollStartFlickCooldown (0.37 s after the press / 0.15 s after
	the flick) -> contact damage 140 to hostile hurtboxes in the drum box (INKWAVE: forward -0.8..5.4,
	half-width 5.2, |dy| < 4.8, own speed > 4 studs/s; the same victim again after 0.5 s; victims
	rewound by the roller's view delay), and every RollInkStep studs moved 0.275 ink/stud and three
	"Stripe" band splats across the drum. Busy (kid refill blocked) while winding up or rolling.
	(audit 2026-11-13, Lows: server_match#42) Rolling also waits for the slot's switch to end (SlotReadyAt, set
	by WeaponService on a switch), as the client's rolling does.
	Chat 24B (security, SECURITY.md §4):
	  W7  a press that arrives while an earlier press still winds up its flick is queued for the next
	      flick (overwriting it failed the pending flick as "Windup"); press times are latency-bounded by
	      WeaponService.
	  W4  "FlickVertical" (the longer airborne column) is refused while the server state is grounded (the
	      client's air-state request always reaches the server before its flick).
	  W6  the drum's speed gate and direction come from the server-observed feet motion over
	      SecurityConfig RollGateWindow (not the client's AssemblyLinearVelocity); the body must face
	      within 90 degrees of that motion, and a wall between the drum and the victim blocks the hit.
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local RollerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.RollerRules)
local WeaponTypes = require(script.Parent.Parent.WeaponTypes)
local ServerKit = require(script.Parent.Common.ServerKit)

type ServerContext = WeaponTypes.ServerContext
type Runtime = WeaponTypes.Runtime
type WeaponDefinition = WeaponTypes.WeaponDefinition

type RollerState = {
	TriggerHeld: boolean,
	PressTime: number?,
	PressUsed: boolean,
	FlickExpected: boolean,
	LastFlickTime: number?,
	ViewDelay: number,
	Rolling: boolean,
	LastRollFeet: Vector3?,
	RollHits: { [number]: number },
	Busy: boolean,
	-- Chat 24B (security):
	NextPress: number?, -- W7: a press queued while the pending press still winds up its flick
	NextFlickExpected: boolean,
	GateFeet: Vector3?, -- W6: server-observed motion (feet and time of the last gate sample)
	GateTime: number?,
	ObservedVelocity: Vector3, -- W6: horizontal feet velocity over RollGateWindow
	-- (audit 2026-11-13, Lows: server_match#42) declared here, set by WeaponService (activate): when the slot in hand
	-- may act (its Arsenal ReadyAt, a switch's end); -math.huge = nothing to wait for
	SlotReadyAt: number?,
}

local FIRE_BUFFER = PlayerConfig.Movement.FireBuffer
local ROLL_TAGS = table.freeze({ "Roll" })
local DROP_TAGS = table.freeze({ "Direct", "Flick" })
local TARGET_REACH = 8 -- studs: broad-phase window around the roller
local WEAPON_SECURITY = SecurityConfig.Validation.Weapons

local function stateOf(runtime: Runtime): RollerState
	return runtime.ArchetypeState :: any
end

local function resetTransient(state: RollerState)
	state.TriggerHeld = false
	state.PressTime = nil
	state.PressUsed = true
	state.FlickExpected = false
	state.Rolling = false
	state.LastRollFeet = nil
	state.Busy = false
	state.NextPress = nil
	state.GateFeet = nil
	state.GateTime = nil
	state.ObservedVelocity = Vector3.zero
end

-- Seconds after a press in which its flick may still come (wind-up + fire buffer + slack).
local function pressWindow(definition: WeaponDefinition): number
	local params = RollerRules.Params(definition)
	return params.FlickWindup + FIRE_BUFFER + params.PressWindowSlack
end

--[[
	W7 (Chat 24B): the press a flick at `clientTime` belongs to. A queued press takes over when the
	pending one is used, or when its flick never came (a flick cancelled on the client loses its press).
]]
local function pressFor(definition: WeaponDefinition, state: RollerState, clientTime: number): number?
	local press = if state.PressUsed then nil else state.PressTime
	local queued = state.NextPress
	if queued ~= nil and (press == nil or clientTime - press > pressWindow(definition)) then
		state.PressTime = queued
		state.PressUsed = false
		state.FlickExpected = state.NextFlickExpected
		state.NextPress = nil
		press = queued
	end
	return press
end

-- W6 (Chat 24B): the server-observed horizontal feet velocity, refreshed every RollGateWindow.
local function observeMotion(state: RollerState, feet: Vector3, now: number)
	local gateFeet, gateTime = state.GateFeet, state.GateTime
	local window = WEAPON_SECURITY.RollGateWindow
	if gateFeet == nil or gateTime == nil or now - gateTime > 4 * window then
		state.GateFeet, state.GateTime = feet, now
		state.ObservedVelocity = Vector3.zero
		return
	end
	local span = now - gateTime
	if span >= window then
		state.ObservedVelocity = Vector3.new(feet.X - gateFeet.X, 0, feet.Z - gateFeet.Z) / span
		state.GateFeet, state.GateTime = feet, now
	end
end

-- When rolling may start (INKWAVE: flick cooldown <= RollStartFlickCooldown).
local function rollAllowedAt(definition: WeaponDefinition, state: RollerState): number
	local params = RollerRules.Params(definition)
	local afterFlick = definition.FireInterval - params.FlickWindup - params.RollStartFlickCooldown
	local allowed = -math.huge
	local last = state.LastFlickTime
	if last ~= nil then
		allowed = last + afterFlick
	end
	local press = state.PressTime
	if press ~= nil and state.FlickExpected and not state.PressUsed then
		allowed = math.max(allowed, press + params.FlickWindup + afterFlick)
	end
	return allowed
end

local function spawnDrops(context: ServerContext, shot: WeaponTypes.ValidatedShot)
	local definition = shot.Definition
	local params = RollerRules.Params(definition)
	local dropParams = RollerRules.DropParams(definition)
	local hitsByVictim: { [number]: number } = {}
	local ownerId = shot.CombatantId
	for _, drop in RollerRules.Drops(definition, shot.Origin, shot.Direction, shot.Request.Variant, shot.Seed) do
		local launch = drop.Origin
		context.Projectiles:Spawn({
			OwnerId = ownerId,
			Origin = launch,
			Velocity = drop.Velocity,
			Params = dropParams,
			Radius = params.DropRadius,
			SpawnTime = shot.SpawnTime,
			ViewDelay = shot.ViewDelay,
			Seed = ShotMath.MixSeed(shot.Seed, drop.Index),
			PaintOwnerId = shot.PaintOwnerId,
			SourceKind = "Weapon",
			WeaponId = definition.Id,
			ImpactPaint = {
				Radius = drop.PaintRadius,
				JitterMin = 0.85,
				JitterMax = 1.15,
				Stretch = params.DropImpactStretch,
				Kind = "Weapon",
			},
			TrailPaint = { Radius = params.DropTrailRadius, Every = params.DropTrailEvery, JitterMin = 0.8, JitterMax = 1.2, Kind = "Trail" },
			-- Damage falls off with the distance the drop flew (no spec.Damage: applied here).
			OnHitCombatant = function(_projectile, victimId: number, position: Vector3): boolean?
				local count = hitsByVictim[victimId] or 0
				if count >= params.DropHitsPerVictim then
					return nil
				end
				hitsByVictim[victimId] = count + 1
				local request: Combat.DamageRequest = {
					VictimId = victimId,
					AttackerId = ownerId,
					Amount = RollerRules.DropDamage(definition, (position - launch).Magnitude),
					SourceKind = "Weapon",
					WeaponId = definition.Id,
					SourcePosition = launch,
					Tags = DROP_TAGS,
				}
				context.ApplyDamage(request)
				return nil
			end,
		})
	end
end

local function stepRolling(context: ServerContext, runtime: Runtime, definition: WeaponDefinition, now: number)
	local state = stateOf(runtime)
	local params = RollerRules.Params(definition)
	local id = runtime.CombatantId
	local root = context.GetRootPart(id)
	local info = CharacterState.GetInfo(context.GetState(id))
	local canRoll = root ~= nil
		and state.TriggerHeld
		and info.Form == "Kid"
		and info.Grounded
		and info.CanFire
		and context.GetInk(id) > params.RollMinInk
		and now >= rollAllowedAt(definition, state)
		and now >= (state.SlotReadyAt or -math.huge) -- (audit 2026-11-13, Lows: server_match#42) the slot's switch is over
	if not canRoll or root == nil then
		state.Rolling = false
		state.LastRollFeet = nil
		return
	end
	local feet = ShotMath.GetFeet(root.Position)
	if not state.Rolling then
		state.Rolling = true
		state.LastRollFeet = feet
	end
	-- W6 (Chat 24B): the server-observed motion, not the client's replicated velocity; the drum faces
	-- the body, which must face within 90 degrees of that motion.
	local velocity = state.ObservedVelocity
	local speed = velocity.Magnitude
	local forward = RollerRules.Forward(root.CFrame.LookVector)
	-- Contact damage in front of the drum.
	if speed > params.RollMinOwnSpeed and forward:Dot(velocity) >= 0 then
		local sight = Vector3.new(0, WEAPON_SECURITY.RollSightHeight, 0)
		for _, target in context.GetTargets(id, feet, TARGET_REACH, now - state.ViewDelay) do
			local victim = target.CombatantId
			if
				RollerRules.InRollBox(definition, feet, forward, target.Feet)
				and now - (state.RollHits[victim] or -math.huge) > params.RollRehitInterval
				and not context.IsLineBlocked(feet + sight, target.Feet + sight)
			then
				state.RollHits[victim] = now
				context.ApplyDamage({
					VictimId = victim,
					AttackerId = id,
					Amount = definition.Damage,
					SourceKind = "Weapon",
					WeaponId = definition.Id,
					SourcePosition = feet,
					Tags = ROLL_TAGS,
				})
			end
		end
	end
	-- Ink and the band, per distance rolled.
	local last = state.LastRollFeet or feet
	local moved = (feet - last).Magnitude
	if moved < params.RollInkStep then
		return
	end
	state.LastRollFeet = feet
	local ink = context.GetInk(id)
	context.ConsumeInk(id, math.min(ink, params.RollInkPerStud * moved))
	local owner = context.GetPaintOwnerId(id)
	if owner <= 0 then
		return
	end
	for _, centre in RollerRules.BandCentres(definition, feet, forward) do
		context.Paint(
			{ OwnerId = owner, CombatantId = id, Kind = "Roller" },
			{ Position = centre, Radius = params.RollPaintRadius, Direction = forward, Shape = "Stripe" }
		)
	end
end

local Roller: WeaponTypes.Behaviour = {
	Archetype = "Roller",

	NewState = function(_definition: WeaponDefinition): { [string]: any }
		return {
			TriggerHeld = false,
			PressTime = nil,
			PressUsed = true,
			FlickExpected = false,
			LastFlickTime = nil,
			ViewDelay = 0,
			Rolling = false,
			LastRollFeet = nil,
			RollHits = {},
			Busy = false,
			NextPress = nil,
			NextFlickExpected = false,
			GateFeet = nil,
			GateTime = nil,
			ObservedVelocity = Vector3.zero,
			SlotReadyAt = -math.huge, -- (audit 2026-11-13, Lows: server_match#42) WeaponService sets the switch's end
		}
	end,

	OnAction = function(context: ServerContext, runtime: Runtime, request): (boolean, string?)
		local state = stateOf(runtime)
		local definition = runtime.Definition :: WeaponDefinition
		local now = context.Now()
		if request.Action == "BeginPrimary" then
			state.TriggerHeld = true
			local press = math.min(request.ClientTime, now)
			-- A press with flick ink winds up a flick: rolling waits for it (INKWAVE: 0.37 s).
			local expected = context.GetInk(runtime.CombatantId) >= definition.InkCost
			local pending = state.PressTime
			if pending ~= nil and not state.PressUsed and state.FlickExpected and press - pending <= pressWindow(definition) then
				-- W7 (Chat 24B): the pending press still winds up its flick: this one is for the next flick.
				state.NextPress = press
				state.NextFlickExpected = expected
			else
				state.PressTime = press
				state.PressUsed = false
				state.FlickExpected = expected
				state.NextPress = nil
			end
			state.ViewDelay = ServerKit.ViewDelay(request.ClientTime, now)
		elseif request.Action == "EndPrimary" then
			state.TriggerHeld = false
		end
		return true, nil
	end,

	Validate = function(context: ServerContext, runtime: Runtime, request, time: number): (boolean, string?, string?)
		if not RollerRules.IsFlickVariant(request.Variant) then
			return false, "Variant", "Weapon.Malformed"
		end
		-- W4 (Chat 24B): the vertical flick is the airborne one.
		if request.Variant == "FlickVertical" and CharacterState.GetInfo(context.GetState(runtime.CombatantId)).Grounded then
			return false, "Variant", "Weapon.Timing"
		end
		local definition = runtime.Definition :: WeaponDefinition
		local params = RollerRules.Params(definition)
		local state = stateOf(runtime)
		-- (audit 2026-11-12, D2 / server_match#4) the wind-up is judged at a time never ahead of the server's clock
		local clientTime = math.min(request.ClientTime, time)
		local press = pressFor(definition, state, clientTime)
		if press == nil then
			return false, "NoPress", "Weapon.Timing"
		end
		local windup = clientTime - press
		if windup < params.FlickWindup - params.TimingTolerance then
			return false, "Windup", "Weapon.Timing"
		end
		if windup > params.FlickWindup + FIRE_BUFFER + params.PressWindowSlack then
			return false, "NoPress", "Weapon.Timing"
		end
		return true, nil, nil
	end,

	Resolve = function(context: ServerContext, shot: WeaponTypes.ValidatedShot): WeaponTypes.ResolvedShot?
		local state = stateOf(shot.Runtime)
		state.PressUsed = true
		state.FlickExpected = false
		state.LastFlickTime = shot.ClientTime
		state.Rolling = false
		-- W7 (Chat 24B): a press queued during this flick's wind-up winds up the next one.
		local queued = state.NextPress
		if queued ~= nil then
			state.PressTime = queued
			state.PressUsed = false
			state.FlickExpected = state.NextFlickExpected
			state.NextPress = nil
		end
		spawnDrops(context, shot)
		return { Direction = shot.Direction, Seed = shot.Seed, Variant = shot.Request.Variant }
	end,

	Step = function(context: ServerContext, runtime: Runtime, _dt: number)
		local definition = runtime.Definition
		if definition == nil then
			return
		end
		local state = stateOf(runtime)
		local id = runtime.CombatantId
		if not ServerKit.IsAlive(context, id) then
			resetTransient(state)
			return
		end
		local now = context.Now()
		local root = context.GetRootPart(id)
		if root ~= nil then
			observeMotion(state, ShotMath.GetFeet(root.Position), now) -- W6 (Chat 24B)
		end
		stepRolling(context, runtime, definition, now)
		local params = RollerRules.Params(definition)
		local press = state.PressTime
		local windingUp = press ~= nil and state.FlickExpected and not state.PressUsed and now < press + params.FlickWindup + FIRE_BUFFER
		state.Busy = state.Rolling or windingUp
	end,

	IsBusy = function(runtime: Runtime): boolean
		return stateOf(runtime).Busy
	end,
}

return table.freeze(Roller)
