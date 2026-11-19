--!strict
--[[
	TidalSlam — server behaviour of the Tidal Slam special (INKWAVE actor.js:773-846; numbers in
	SpecialConfig.Specials.TidalSlam; timeline in Shared/Weapons/Specials/TidalSlamSim).

	Start: state SpecialLocked (no weapon, bomb, squid, regen or enemy-ink damage), the root taken
	over by Motion (server-driven leap), Armored x0.25 until the impact. Steps: Rise (steerable with
	"Steer" actions: AimDirection = the move vector, magnitude <= 1) -> Hang -> Fall. Impact: paint
	(Kind "Special": turf points, no special charge, GAMEPLAY Q12), damage to hostile combatants within
	Blast.Radius (feet to feet, line of sight from centre + 0.8 m), then Invulnerable for 0.3 s
	(GAMEPLAY Q5) and control returns (KidGround / KidAir).
	Events: "Rise" (start), "Hang", "Slam" (the fall begins), "Impact" (Data.Radius), "End"; "Cancel"
	is sent by the service when the slam is cut short.
	Owner: Chat 11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only

-- Chat 24B (security S2): the movement checks resume this soon after the special hands the body back.
local HAND_BACK_GRACE = SecurityConfig.Validation.Movement.HandBackGrace
local TidalSlamSim = require(ReplicatedStorage.Shared.Weapons.Specials.TidalSlamSim)
local Motion = require(script.Parent.Motion)
local SpecialTypes = require(script.Parent.SpecialTypes)

type Context = SpecialTypes.Context
type Active = SpecialTypes.Active

type Data = {
	Handle: Motion.Handle,
	Sim: TidalSlamSim.State,
	Steer: Vector3,
	Events: { string },
	Finished: boolean,
}

local STATE = CharacterState.Id
local MODIFIER = CharacterState.Modifier
local FRAMEWORK = SpecialConfig.Framework
-- Armour lasts until the impact removes it; this only bounds a slam that never ends.
local ARMOR_SAFETY = 4

local TidalSlam = {}
TidalSlam.Kind = "Slam"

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

function TidalSlam.Start(ctx: Context, active: Active, _request: NetTypes.SpecialUseRequest): (boolean, string?)
	local id = active.CombatantId
	local root = ctx.GetRoot(id)
	if root == nil then
		return false, "NoCharacter"
	end
	if not ctx.SetState(id, STATE.SpecialLocked, "TidalSlam") then
		return false, "CannotUse"
	end
	local definition = active.Definition
	local velocity = clampHorizontal(root.AssemblyLinearVelocity)
	local handle = Motion.Begin(root, ctx.GetPlayer(id))
	ctx.AddModifier(id, MODIFIER.Armored, ARMOR_SAFETY, definition.ArmorMultiplier)
	local data: Data = {
		Handle = handle,
		Sim = TidalSlamSim.new(handle.Feet, velocity, definition),
		Steer = Vector3.zero,
		Events = {},
		Finished = false,
	}
	active.Data = data
	ctx.FireEvent(id, active.SpecialId, "Rise", handle.Feet, {
		RiseTime = definition.Rise.Time,
		HangTime = definition.Hang.Time,
	})
	return true, nil
end

local function impact(ctx: Context, active: Active, data: Data)
	local id = active.CombatantId
	local definition = active.Definition
	local center = data.Sim.Feet
	data.Finished = true
	Motion.End(data.Handle, Vector3.zero)
	ctx.RemoveModifier(id, MODIFIER.Armored)
	if ctx.IsAlive(id) then
		ctx.AddModifier(id, MODIFIER.Invulnerable, definition.InvulnerableAfter)
		ctx.SetState(id, if data.Sim.Grounded then STATE.KidGround else STATE.KidAir, "TidalSlamEnd")
		ctx.GrantGrace(id, HAND_BACK_GRACE) -- Chat 24B (S2): was 1 s
	end

	-- Paint first (INKWAVE order), credited to the slammer as special paint (turf, no charge).
	local source = { OwnerId = ctx.GetPaintOwnerId(id), CombatantId = id, Kind = "Special" :: "Special" }
	for _, splat in TidalSlamSim.PaintPattern(center, definition, ctx.Random) do
		ctx.Paint(source, { Position = splat.Position, Radius = splat.Radius })
	end

	local blast = definition.Blast
	local lift = Vector3.new(0, blast.LosHeight, 0)
	for _, target in ctx.HostileTargets(id) do
		local amount = TidalSlamSim.Damage((target.Feet - center).Magnitude, blast)
		if amount ~= nil and not ctx.IsBlocked(center + lift, target.Feet + lift) then
			local request: Combat.DamageRequest = {
				VictimId = target.Id,
				AttackerId = id,
				Amount = amount,
				SourceKind = "Special",
				SpecialId = active.SpecialId,
				SourcePosition = center,
				Tags = { "Slam" },
			}
			ctx.ApplyDamage(request)
		end
	end
	ctx.FireEvent(id, active.SpecialId, "Impact", center, { Radius = blast.Radius, KillRadius = blast.KillRadius })
	ctx.FireEvent(id, active.SpecialId, "End", center, nil)
end

function TidalSlam.Step(ctx: Context, active: Active, dt: number): boolean
	local data = active.Data :: Data
	if data.Finished then
		return false
	end
	if not Motion.IsValid(data.Handle) then
		-- The character went away (despawned): end quietly, the service reports the cancel.
		data.Finished = true
		ctx.RemoveModifier(active.CombatantId, MODIFIER.Armored)
		return false
	end
	local events = data.Events
	table.clear(events)
	local handle = data.Handle
	local running = TidalSlamSim.Step(data.Sim, active.Definition, data.Steer, function(_feet: Vector3, displacement: Vector3)
		return Motion.Move(handle, displacement)
	end, dt, events)
	for _, name in events do
		if name == "Hang" then
			ctx.FireEvent(active.CombatantId, active.SpecialId, "Hang", data.Sim.Feet, nil)
		elseif name == "Fall" then
			ctx.FireEvent(active.CombatantId, active.SpecialId, "Slam", data.Sim.Feet, nil)
		elseif name == "Impact" then
			impact(ctx, active, data)
		end
	end
	return running and not data.Finished
end

-- "Steer": AimDirection = the world move vector (horizontal, magnitude <= 1), used during the rise.
function TidalSlam.Action(_ctx: Context, active: Active, request: NetTypes.SpecialActionRequest): (boolean, string?)
	if request.Action ~= "Steer" then
		return false, "BadAction"
	end
	local data = active.Data :: Data
	local direction = request.AimDirection
	if direction == nil then
		data.Steer = Vector3.zero
		return true, nil
	end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude > 1 then
		flat = flat.Unit
	end
	data.Steer = flat
	return true, nil
end

function TidalSlam.Cancel(ctx: Context, active: Active, _reason: string)
	local data = active.Data :: Data?
	if data == nil or data.Finished then
		return
	end
	data.Finished = true
	Motion.End(data.Handle, Vector3.zero)
	local id = active.CombatantId
	ctx.RemoveModifier(id, MODIFIER.Armored)
	if ctx.IsAlive(id) and ctx.GetState(id) == STATE.SpecialLocked then
		ctx.SetState(id, STATE.KidAir, "TidalSlamCancel")
		ctx.GrantGrace(id, HAND_BACK_GRACE) -- Chat 24B (S2): was 1 s
	end
end

return TidalSlam
