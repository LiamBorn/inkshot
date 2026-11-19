--!strict
--[[
	InkTempest — server behaviour of the Ink Tempest special (INKWAVE weapons.js:1019-1031, 1062-1086,
	1302-1328, actor.js:778-799; numbers in SpecialConfig.Specials.InkTempest; rules in
	Shared/Weapons/Specials/InkTempestSim).

	Activation throws a canister along the request's AimDirection (the camera aim; default the body
	facing) with the Ink Grenade formula at 64 studs/s, and locks the thrower for ThrowLock (0.35 s:
	SpecialLocked, server-driven, horizontal speed decaying), then control returns ("End").
	The canister flies without bouncing: first world contact or 1.1 s -> a cloud forms 18.4 studs
	above the ground under it and drifts along the throw for 6.5 s. While it rains (t < 6.2 s) the
	server paints one splat every 0.045 s under the cloud (Kind "Special": turf points, no special
	charge, GAMEPLAY Q12) and every Damage.TickInterval applies PerSecond x TickInterval to hostile
	combatants in the column with a clear line to the cloud. Clouds outlive their thrower's death.
	Events: "Throw" (Data.StormId, Data.Velocity), "End", "Cloud" (Data.StormId, Direction, Duration,
	Radius, DriftSpeed, Elapsed), "CloudEnd" (Data.StormId, Reason).
	Owner: Chat 11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only

-- Chat 24B (security S2): the movement checks resume this soon after the special hands the body back.
local HAND_BACK_GRACE = SecurityConfig.Validation.Movement.HandBackGrace
-- Chat 24B (security S1): the thrower's lift never rises faster than any locomotion can.
local MAX_RISE_SPEED = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement.MaxRiseSpeed -- (audit 2026-11-12, D4 / shared#3) server only
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)
local InkTempestSim = require(ReplicatedStorage.Shared.Weapons.Specials.InkTempestSim)
local Motion = require(script.Parent.Motion)
local SpecialTypes = require(script.Parent.SpecialTypes)

type Context = SpecialTypes.Context
type Active = SpecialTypes.Active

type ThrowData = {
	Handle: Motion.Handle,
	Velocity: Vector3,
	Grounded: boolean,
	Elapsed: number,
	Finished: boolean,
}

export type Storm = {
	Id: number,
	OwnerId: number,
	PaintOwnerId: number,
	SpecialId: string,
	Definition: any,
	Phase: "Canister" | "Cloud",
	Canister: BombSim.State,
	Params: BombSim.Params,
	Direction: Vector3, -- horizontal drift direction
	Start: Vector3?, -- cloud centre when it formed
	Position: Vector3, -- canister or cloud centre now
	Elapsed: number, -- seconds since the cloud formed
	RainTimer: number,
	DamageTimer: number,
	Rng: Random,
	Splats: number,
	CellsClaimed: number,
	DamageTicks: number,
}

export type StormInfo = {
	Id: number,
	OwnerId: number,
	Phase: string,
	Position: Vector3,
	Elapsed: number,
	Splats: number,
	CellsClaimed: number,
	DamageTicks: number,
}

local STATE = CharacterState.Id
local FRAMEWORK = SpecialConfig.Framework
local GRAVITY = PlayerConfig.Movement.Gravity

local storms: { Storm } = {}
local nextStormId = 0
local simEvents: { BombSim.Event } = {}

local InkTempest = {}
InkTempest.Kind = "Storm"

local function clampHorizontal(velocity: Vector3): Vector3
	local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
	local magnitude = horizontal.Magnitude
	if magnitude ~= magnitude then
		return Vector3.zero
	end
	if magnitude > FRAMEWORK.MaxInheritSpeed then
		horizontal *= FRAMEWORK.MaxInheritSpeed / magnitude
	end
	return horizontal
end

function InkTempest.Start(ctx: Context, active: Active, request: NetTypes.SpecialUseRequest): (boolean, string?)
	local id = active.CombatantId
	local root = ctx.GetRoot(id)
	if root == nil then
		return false, "NoCharacter"
	end
	if not ctx.SetState(id, STATE.SpecialLocked, "InkTempest") then
		return false, "CannotUse"
	end
	local definition = active.Definition
	local bodyVelocity = root.AssemblyLinearVelocity
	local inherit = clampHorizontal(bodyVelocity)
	-- Chat 24B (B1): the replicated velocity is the client's claim: capped by its movement envelope.
	local envelope = if ctx.SpeedEnvelope ~= nil then ctx.SpeedEnvelope(id) else math.huge
	if inherit.Magnitude > envelope then
		inherit = inherit.Unit * envelope
	end
	local facing = root.CFrame.LookVector
	local handle = Motion.Begin(root, ctx.GetPlayer(id))
	local aim = request.AimDirection or facing
	local origin = ThrowMath.SpawnOrigin(handle.Feet, definition.Throw)
	local velocity = ThrowMath.LaunchVelocity(aim, definition.Throw, inherit, FRAMEWORK.MaxInheritSpeed, facing)

	nextStormId += 1
	local storm: Storm = {
		Id = nextStormId,
		OwnerId = id,
		PaintOwnerId = ctx.GetPaintOwnerId(id),
		SpecialId = active.SpecialId,
		Definition = definition,
		Phase = "Canister",
		Canister = BombSim.newState(origin, velocity),
		Params = InkTempestSim.CanisterParams(definition),
		Direction = InkTempestSim.DriftDirection(velocity),
		Start = nil,
		Position = origin,
		Elapsed = 0,
		RainTimer = 0,
		DamageTimer = 0,
		Rng = Random.new(ctx.Random:NextInteger(0, 2 ^ 30)),
		Splats = 0,
		CellsClaimed = 0,
		DamageTicks = 0,
	}
	table.insert(storms, storm)

	local data: ThrowData = {
		Handle = handle,
		-- Chat 24B (S1): the client's vertical velocity is clamped (it lifted the thrower unbounded).
		Velocity = Vector3.new(inherit.X, math.clamp(bodyVelocity.Y, 0, MAX_RISE_SPEED), inherit.Z),
		Grounded = false,
		Elapsed = 0,
		Finished = false,
	}
	active.Data = data
	ctx.FireEvent(id, active.SpecialId, "Throw", origin, { StormId = storm.Id, Velocity = velocity })
	return true, nil
end

function InkTempest.Step(ctx: Context, active: Active, dt: number): boolean
	local data = active.Data :: ThrowData
	if data.Finished then
		return false
	end
	if not Motion.IsValid(data.Handle) then
		data.Finished = true
		return false
	end
	local definition = active.Definition
	data.Elapsed += dt
	data.Velocity = InkTempestSim.ThrowLockVelocity(data.Velocity, dt, definition, GRAVITY, data.Grounded)
	local result = Motion.Move(data.Handle, data.Velocity * dt)
	data.Grounded = result.Grounded
	if result.Grounded and data.Velocity.Y < 0 then
		data.Velocity = Vector3.new(data.Velocity.X, 0, data.Velocity.Z)
	end
	if data.Elapsed + 1e-9 < definition.ThrowLock then
		return true
	end
	data.Finished = true
	local id = active.CombatantId
	Motion.End(data.Handle, data.Velocity)
	if ctx.IsAlive(id) then
		ctx.SetState(id, if data.Grounded then STATE.KidGround else STATE.KidAir, "InkTempestEnd")
		ctx.GrantGrace(id, HAND_BACK_GRACE) -- Chat 24B (S2): was 1 s
	end
	ctx.FireEvent(id, active.SpecialId, "End", result.Feet, nil)
	return false
end

function InkTempest.Cancel(ctx: Context, active: Active, _reason: string)
	local data = active.Data :: ThrowData?
	if data == nil or data.Finished then
		return
	end
	data.Finished = true
	Motion.End(data.Handle, data.Velocity)
	local id = active.CombatantId
	if ctx.IsAlive(id) and ctx.GetState(id) == STATE.SpecialLocked then
		ctx.SetState(id, STATE.KidAir, "InkTempestCancel")
		ctx.GrantGrace(id, HAND_BACK_GRACE) -- Chat 24B (S2): was 1 s
	end
end

------------------------------------------------------------------------------------------------
-- Canisters and clouds (outlive the activation)
------------------------------------------------------------------------------------------------

local function cloudEvent(ctx: Context, storm: Storm, phase: string, data: { [string]: any })
	data.StormId = storm.Id
	ctx.FireEvent(storm.OwnerId, storm.SpecialId, phase, storm.Position, data)
end

local function formCloud(ctx: Context, storm: Storm, at: Vector3)
	local cloudDef = storm.Definition.Cloud
	local probeFrom = at + Vector3.new(0, cloudDef.GroundProbeLift, 0)
	local hit = ctx.World.Raycast(probeFrom, Vector3.new(0, -cloudDef.GroundProbeLength, 0))
	local groundY = if hit ~= nil then hit.Position.Y else nil
	local center = InkTempestSim.CloudCenter(at, groundY, storm.Definition)
	storm.Phase = "Cloud"
	storm.Start = center
	storm.Position = center
	storm.Elapsed = 0
	storm.RainTimer = 0
	storm.DamageTimer = 0
	cloudEvent(ctx, storm, "Cloud", {
		Direction = storm.Direction,
		Duration = cloudDef.Duration,
		Radius = cloudDef.Radius,
		DriftSpeed = cloudDef.DriftSpeed,
		Elapsed = 0,
	})
end

local function rain(ctx: Context, storm: Storm, dt: number)
	local definition = storm.Definition
	local rainDef = definition.Rain
	local source = { OwnerId = storm.PaintOwnerId, CombatantId = storm.OwnerId, Kind = "Special" :: "Special" }
	storm.RainTimer -= dt
	while storm.RainTimer <= 0 do
		storm.RainTimer += rainDef.Interval
		local offset = InkTempestSim.RainOffset(storm.Rng, definition)
		local radius = InkTempestSim.RainRadius(storm.Rng, definition)
		local from = storm.Position + offset - Vector3.new(0, rainDef.DropBelowCloud, 0)
		local hit = ctx.World.Raycast(from, Vector3.new(0, -rainDef.ProbeLength, 0))
		if hit ~= nil then
			storm.Splats += 1
			storm.CellsClaimed += ctx.Paint(source, {
				Position = hit.Position + hit.Normal * rainDef.SurfaceOffset,
				Radius = radius,
			})
		end
	end
end

local function damage(ctx: Context, storm: Storm, dt: number)
	local definition = storm.Definition
	local interval = definition.Damage.TickInterval
	storm.DamageTimer += dt
	while storm.DamageTimer >= interval - 1e-9 do
		storm.DamageTimer -= interval
		storm.DamageTicks += 1
		local amount = InkTempestSim.DamagePerTick(definition)
		for _, target in ctx.HostileTargets(storm.OwnerId) do
			if InkTempestSim.InColumn(storm.Position, target.Feet, definition) then
				local from, to = InkTempestSim.LosPoints(storm.Position, target.Feet, definition)
				if not ctx.IsBlocked(from, to) then
					local request: Combat.DamageRequest = {
						VictimId = target.Id,
						AttackerId = storm.OwnerId,
						Amount = amount,
						SourceKind = "Special",
						SpecialId = storm.SpecialId,
						SourcePosition = storm.Position,
						Tags = { "Storm" },
					}
					ctx.ApplyDamage(request)
				end
			end
		end
	end
end

local function removeAt(index: number)
	table.remove(storms, index)
end

function InkTempest.StepWorld(ctx: Context, dt: number)
	local index = 1
	while index <= #storms do
		local storm = storms[index]
		local keep = true
		if storm.Phase == "Canister" then
			table.clear(simEvents)
			BombSim.Step(storm.Canister, storm.Params, ctx.World, dt, simEvents)
			storm.Position = storm.Canister.Position
			for _, event in simEvents do
				if event.Kind == "Contact" or event.Kind == "Expired" then
					formCloud(ctx, storm, event.Position)
				elseif event.Kind == "Lost" then
					cloudEvent(ctx, storm, "CloudEnd", { Reason = "Lost" })
					keep = false
				end
			end
		else
			local definition = storm.Definition
			storm.Elapsed += dt
			storm.Position = InkTempestSim.CloudPosition(storm.Start :: Vector3, storm.Direction, storm.Elapsed, definition)
			if InkTempestSim.IsRaining(storm.Elapsed, definition) then
				rain(ctx, storm, dt)
				damage(ctx, storm, dt)
			end
			if InkTempestSim.IsOver(storm.Elapsed, definition) then
				cloudEvent(ctx, storm, "CloudEnd", { Reason = "Done" })
				keep = false
			end
		end
		if keep then
			index += 1
		else
			removeAt(index)
		end
	end
end

-- Removes canisters/clouds (all, or one owner's) and tells clients.
function InkTempest.ClearWorld(ctx: Context, ownerId: number?, reason: string)
	local index = 1
	while index <= #storms do
		local storm = storms[index]
		if ownerId == nil or storm.OwnerId == ownerId then
			cloudEvent(ctx, storm, "CloudEnd", { Reason = reason })
			removeAt(index)
		else
			index += 1
		end
	end
end

function InkTempest.GetWorld(): { any }
	local list: { StormInfo } = {}
	for _, storm in storms do
		table.insert(list, {
			Id = storm.Id,
			OwnerId = storm.OwnerId,
			Phase = storm.Phase :: string,
			Position = storm.Position,
			Elapsed = storm.Elapsed,
			Splats = storm.Splats,
			CellsClaimed = storm.CellsClaimed,
			DamageTicks = storm.DamageTicks,
		})
	end
	return list :: any
end

return InkTempest
