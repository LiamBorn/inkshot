--!strict
--[[
	Shooter archetype (client) — full-auto stream shots with bloom. Used by the Ink AK, and by the Ivory
	arsenal variants (Common/ShooterRules): the Ink Burst Rifle (`Burst`: Shots rounds ShotInterval
	apart, a started burst finishes even if the trigger is released, FireInterval between bursts) and
	the Ink Shotgun (`Pellets`: every shot draws Count rounds from the shot seed) and the Ink Pistol
	(`SemiAuto`: one shot per press; a press during the cooldown waits inside the fire buffer).

	Firing model (INKWAVE weapons.js:81,116-140): a cooldown accumulator; each frame cooldown -= dt;
	while the trigger is active and cooldown <= 0 (at most Framework.MaxShotsPerFrame shots): spend
	ink, fire, cooldown += FireInterval. Released (or unable to fire): cooldown clamps up to 0, so no
	shots are stored. Out of ink: empty click (guarded) and cooldown += FireInterval.
	Each shot's ClientTime is the moment the accumulator crossed zero, never closer than one interval
	to the previous shot — the spacing the server's rate check expects. (audit 2026-11-12, shared#25) The loop is
	Common/AutoFire's (it was a copy here) and each round spawns through Common/Rounds.Spawn.
	Spread: Shared/Weapons/Spread (same bloom function as the server). Rendering: one pooled visual
	projectile per shot through ProjectileRenderer, predicted impact bursts.
	Wave H (Chat 32): magazine weapons spend a round per shot (WeaponClient.TrySpendInk); `SemiAuto`
	weapons send BeginPrimary / EndPrimary actions (the server enforces one shot per click).
	Zoom (2026-10-07, Shared/Weapons/Zoom): a shot's cone is x the zoom's SpreadScale ramp at the shot's
	time and its pellet cone x the PelletScale ramp (the server reads the same ramp); a remote pellet shot's
	zoom factor arrives as ShotFired.Charge (shooters have no charge).
	Owner: Chat 07.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local Spread = require(script.Parent.Parent.Spread)
local WeaponClient = require(script.Parent.Parent.WeaponClient)
local WeaponData = require(script.Parent.Parent.WeaponData)
local Zoom = require(script.Parent.Parent.Zoom)
local ShooterRules = require(script.Parent.Common.ShooterRules)
local AutoFire = require(script.Parent.Common.AutoFire)
local Rounds = require(script.Parent.Common.Rounds)

type ShotSpec = Combat.ShotSpec
type Weapon = WeaponClient.Weapon
type WeaponDefinition = WeaponData.WeaponDefinition

type ShooterState = {
	-- Common/AutoFire's State: the accumulator, the last shot's ClientTime and the spacing it owes
	Cooldown: number,
	LastShotTime: number?, -- ClientTime of the last shot
	NextInterval: number, -- spacing owed after the last shot (ShooterRules.SpacingAfter)
	BloomAfter: number, -- bloom right after the last shot
	BurstCount: number, -- the last shot's place in its burst (0 = none / cut)
	Out: { ShotSpec }?, -- this frame's shot list while step runs
	StepShots: number, -- shots fired this frame (a semi-auto shot ends the frame's firing)
	FireOne: ((shotTime: number) -> (AutoFire.Outcome, number?))?, -- this weapon's AutoFire callback (made once)
}

local Shooter = {
	Archetype = "Shooter" :: Combat.ArchetypeId,
}

local function stateOf(weapon: Weapon): ShooterState
	return weapon.State :: any
end

local function spreadOf(definition: WeaponDefinition): Spread.Params
	local spread = definition.Spread
	if spread == nil then
		error(string.format("Shooter: weapon %s has no Spread block", definition.Id), 3)
	end
	return spread
end

local function reset(weapon: Weapon)
	local state = stateOf(weapon)
	AutoFire.Reset(state :: any, weapon.Definition.FireInterval)
	state.BloomAfter = 0
	state.BurstCount = 0
	state.Out = nil
	state.StepShots = 0
end

-- A burst ends early (out of ink, unable to fire): the next shot waits a full FireInterval, so it
-- starts a new burst on the server too (ShooterRules).
local function cutBurst(state: ShooterState, definition: WeaponDefinition)
	if state.BurstCount > 0 then
		state.BurstCount = 0
		state.NextInterval = definition.FireInterval
	end
end

-- Bloom a shot leaving at `time` would get.
local function bloomAt(weapon: Weapon, time: number): number
	local state = stateOf(weapon)
	local last = state.LastShotTime
	if last == nil then
		return 0
	end
	local definition = weapon.Definition
	return Spread.BloomBeforeShot(state.BloomAfter, time - last, definition.FireInterval, spreadOf(definition).BloomRecoveryTime)
end

-- One shot for Common/AutoFire at `shotTime` (the moment the accumulator crossed zero, never closer than the owed
-- spacing): "Stop" without an aim (or after a semi-auto shot this frame), "Empty" (and the burst cut) on a dry tank,
-- else the shot into this frame's list and the spacing it owes.
local function fire(weapon: Weapon, shotTime: number): (AutoFire.Outcome, number?)
	local state = stateOf(weapon)
	local definition = weapon.Definition
	if state.StepShots > 0 and ShooterRules.SemiAuto(definition) then
		return "Stop" -- the shot used the press (FireShot); the next one needs a new press
	end
	local solution = weapon:GetAimSolution()
	if solution == nil then
		return "Stop"
	end
	if not weapon:TrySpendInk(definition.InkCost) then
		cutBurst(state, definition)
		return "Empty", definition.FireInterval -- AutoFire clicks, uses up the press and waits one FireInterval
	end
	local last = state.LastShotTime
	local spreadParams = spreadOf(definition)
	local bloom = bloomAt(weapon, shotTime)
	local cone = Spread.ConeDegrees(spreadParams, weapon:IsGrounded(), bloom) * weapon:GetZoomSpreadScale(shotTime)
	state.BloomAfter = Spread.BloomAfterShot(bloom, spreadParams.BloomPerShot)
	state.BurstCount = ShooterRules.BurstCount(definition, state.BurstCount, last, shotTime)
	local spacing = ShooterRules.SpacingAfter(definition, state.BurstCount)
	state.NextInterval = spacing
	state.LastShotTime = shotTime
	table.insert(state.Out :: { ShotSpec }, weapon:FireShot(solution, shotTime, cone))
	state.StepShots += 1
	return "Shot", spacing
end

local function step(weapon: Weapon, dt: number, out: { ShotSpec })
	local state = stateOf(weapon)
	local definition = weapon.Definition
	local burst = ShooterRules.Burst(definition)
	-- A started burst finishes on its own (while the weapon stays usable).
	local finishing = burst ~= nil and state.BurstCount > 0 and state.BurstCount < burst.Shots
	local usable = weapon:CanUseWeapon()
	if not usable then
		cutBurst(state, definition)
	end
	local triggered = if ShooterRules.SemiAuto(definition) then weapon:HasPendingPress() else weapon:IsTriggerActive()
	local fireOne = state.FireOne
	if fireOne == nil then
		fireOne = function(shotTime: number): (AutoFire.Outcome, number?)
			return fire(weapon, shotTime)
		end
		state.FireOne = fireOne
	end
	state.Out, state.StepShots = out, 0
	-- AutoFire: cooldown -= dt; inactive clamps it up to 0; at most Framework.MaxShotsPerFrame shots; a long hitch never
	-- turns into an endless catch-up burst
	AutoFire.Step(weapon, state :: any, dt, (triggered or finishing) and usable, fireOne :: any)
	state.Out = nil
end

local function getSpread(weapon: Weapon): number
	local now = weapon.Context.Now()
	return Spread.ConeDegrees(spreadOf(weapon.Definition), weapon:IsGrounded(), bloomAt(weapon, now)) * weapon:GetZoomSpreadScale(now)
end

local function renderShot(weapon: Weapon, shot: ShotSpec)
	local renderer = weapon.Context.Renderer
	local projectile = weapon.Definition.Projectile
	if renderer == nil or projectile == nil then
		return
	end
	local direction = weapon:GetFinalDirection(shot)
	local color = weapon.Context.GetInkColor()
	local function onImpact(impact: Combat.ImpactInfo)
		weapon:RenderImpact(impact)
	end
	local pelletScale = weapon:GetZoomPelletScale(shot.ClientTime)
	local extra = { Predicted = true, HitTargets = weapon.Context.GetHitTargets, OnImpact = onImpact }
	for _, pellet in ShooterRules.PelletDirections(weapon.Definition, direction, shot.Seed, pelletScale) do
		Rounds.Spawn(renderer, "Shot", shot.Origin, pellet * projectile.Speed, projectile, projectile.Radius, color, extra)
	end
end

local HOOKS: WeaponClient.Hooks = {
	Step = step,
	Reset = reset,
	GetSpread = getSpread,
	RenderShot = renderShot,
}

-- Wave H (Chat 32): semi-auto weapons stream their trigger pulls (BeginPrimary / EndPrimary), so the
-- server can hold them to one shot per click (WeaponService/Archetypes/Shooter).
local SEMI_AUTO_HOOKS: WeaponClient.Hooks = table.freeze({
	Step = step,
	Reset = reset,
	GetSpread = getSpread,
	RenderShot = renderShot,
	SendsActions = true,
})

function Shooter.new(definition: WeaponDefinition, context: WeaponClient.Context): Weapon
	if definition.Projectile == nil or definition.Spread == nil then
		error(string.format("Shooter.new: weapon %s needs Projectile and Spread blocks", definition.Id), 2)
	end
	return WeaponClient.new(definition, context, if ShooterRules.SemiAuto(definition) then SEMI_AUTO_HOOKS else HOOKS)
end

--[[
	A remote combatant's confirmed shot (ShotFired): Direction already carries the server's spread; a pellet
	shot fired zoomed carries its zoom factor in Charge (the tighter pattern the server flew).
	`age` = seconds the round has already flown (clamped by the caller).
]]
function Shooter.RenderRemoteShot(
	renderer: WeaponClient.Renderer,
	definition: WeaponDefinition,
	shot: Net.ShotFired,
	color: Color3,
	age: number
)
	local projectile = definition.Projectile
	if projectile == nil then
		return
	end
	local paint = definition.Paint
	local seed = if type(shot.Seed) == "number" then shot.Seed else 0
	local zoom = if type(shot.Charge) == "number" and shot.Charge == shot.Charge then shot.Charge else 0
	local pelletScale = Zoom.PelletScale(Zoom.Params(definition), zoom)
	local extra = { Age = age, Predicted = false, ImpactSize = if paint then paint.ImpactRadius else nil }
	for _, pellet in ShooterRules.PelletDirections(definition, shot.Direction, seed, pelletScale) do
		Rounds.Spawn(renderer, "Shot", shot.Origin, pellet * projectile.Speed, projectile, projectile.Radius, color, extra)
	end
end

return table.freeze(Shooter)
