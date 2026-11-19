--!strict
--[[
	Roller archetype (client) — Swell Roller: flicks and rolling. INKWAVE_Weapons.md §B.2
	(weapons.js:179-245).

	Flick: a press (fire buffer honoured) with the flick cooldown over pays FlickInk (9) at once and
	winds up FlickWindup (0.22 s), then one RequestWeaponFire leaves (ClientTime = press + wind-up,
	Origin = the drop launch point, Direction = the aim, Variant "Flick" grounded / "FlickVertical"
	airborne); the 9 drops are generated from the shot seed (Common/RollerRules, identical on the
	server and for remote players). The next flick may be pressed FireInterval - FlickWindup after it.
	Rolling: primary held, grounded, ink > RollMinInk and the flick cooldown <= RollStartFlickCooldown
	(0.37 s after the press). Speed ramps 8.8 -> 17.6 studs/s; the server paints the band, charges ink
	per distance and deals the contact damage — the client predicts the ink per distance moved.
	Move speed: rolling ramp, wind-up 17.6 -> 7.9, a 0.18 s recovery 10.6 -> 24, 17.6 for 0.25 s after
	a flick. Busy (squid blocked) during the wind-up only (INKWAVE: rolling may be interrupted by squid).
	Actions stream (Begin/EndPrimary): the server needs the press for the wind-up and the held trigger
	for rolling.
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WeaponClient = require(ReplicatedStorage.Shared.Weapons.WeaponClient)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local RollerRules = require(script.Parent.Common.RollerRules)

type ShotSpec = Combat.ShotSpec
type Weapon = WeaponClient.Weapon
type WeaponDefinition = WeaponData.WeaponDefinition

type RollerState = {
	Cooldown: number, -- INKWAVE cooldown: the next flick may be pressed at <= 0
	FlickStart: number?, -- wind-up start (nil = none)
	FlickFiredAt: number, -- last flick release (recovery / firing linger)
	Rolling: boolean,
	RollTime: number,
	LastRollFeet: Vector3?,
}

local RUN_SPEED = PlayerConfig.Movement.Run.TopSpeed
local DROP_KIND = "Drop"

local Roller = {
	Archetype = "Roller" :: Combat.ArchetypeId,
}

local function stateOf(weapon: Weapon): RollerState
	return weapon.State :: any
end

local function reset(weapon: Weapon)
	local state = weapon.State :: any
	state.Cooldown = 0
	state.FlickStart = nil
	state.FlickFiredAt = -math.huge
	state.Rolling = false
	state.RollTime = 0
	state.LastRollFeet = nil
end

local function releaseFlick(weapon: Weapon, out: { ShotSpec })
	local state = stateOf(weapon)
	local definition = weapon.Definition
	local params = RollerRules.Params(definition)
	local fireTime = (state.FlickStart :: number) + params.FlickWindup
	state.FlickStart = nil
	state.FlickFiredAt = fireTime
	state.Cooldown = definition.FireInterval - params.FlickWindup - (weapon.Context.Now() - fireTime)
	local raw = weapon.Context.GetAimSolution()
	if raw == nil or not weapon:CanUseWeapon() then
		return -- ink already spent at the press (INKWAVE): a cancelled flick just loses it
	end
	local feet = if weapon.Context.GetFeet then weapon.Context.GetFeet() else nil
	local origin = if feet ~= nil then RollerRules.LaunchOrigin(definition, feet, raw.Direction) else raw.Origin
	local variant = if weapon:IsGrounded() then "Flick" else "FlickVertical"
	weapon:MarkFiring()
	table.insert(out, weapon:FireShot({ Origin = origin, Direction = raw.Direction, AimPoint = raw.AimPoint }, fireTime, nil, nil, variant))
end

-- INKWAVE drains 1.1 ink per metre rolled on the server; predict it from the local feet.
local function predictRollInk(weapon: Weapon)
	local state = stateOf(weapon)
	local getFeet = weapon.Context.GetFeet
	local feet = if getFeet ~= nil then getFeet() else nil
	if feet == nil then
		return
	end
	local last = state.LastRollFeet
	if last == nil then
		state.LastRollFeet = feet
		return
	end
	local params = RollerRules.Params(weapon.Definition)
	local moved = (feet - last).Magnitude
	if moved >= params.RollInkStep then
		state.LastRollFeet = feet
		weapon.Context.SpendInk(math.min(weapon.Context.GetInk(), params.RollInkPerStud * moved))
	end
end

local function step(weapon: Weapon, dt: number, out: { ShotSpec })
	local state = stateOf(weapon)
	local definition = weapon.Definition
	local params = RollerRules.Params(definition)
	local now = weapon.Context.Now()
	state.Cooldown -= dt
	if state.FlickStart ~= nil then
		state.Rolling = false
		state.RollTime = 0
		if now - (state.FlickStart :: number) >= params.FlickWindup then
			releaseFlick(weapon, out)
		end
		return
	end
	if weapon:HasPendingPress() and state.Cooldown <= 0 and weapon:CanUseWeapon() then
		weapon:ConsumePress()
		if weapon:TrySpendInk(definition.InkCost) then
			state.FlickStart = now
			state.Rolling = false
			state.RollTime = 0
			weapon:MarkFiring()
			return
		end
		weapon:EmptyClick()
	end
	local ink = weapon.Context.GetInk()
	local canRoll = weapon:IsPrimaryDown()
		and weapon:IsGrounded()
		and weapon:CanUseWeapon()
		and ink > params.RollMinInk
		and state.Cooldown <= params.RollStartFlickCooldown
	if weapon:IsPrimaryDown() and weapon:CanUseWeapon() and ink <= params.RollMinInk then
		weapon:EmptyClick()
	end
	if canRoll then
		if not state.Rolling then
			state.LastRollFeet = nil
		end
		state.Rolling = true
		state.RollTime += dt
		predictRollInk(weapon)
	else
		state.Rolling = false
		state.RollTime = 0
	end
end

local function getMoveSpeed(weapon: Weapon): number?
	local state = stateOf(weapon)
	local definition = weapon.Definition
	local params = RollerRules.Params(definition)
	local now = weapon.Context.Now()
	local firing = definition.MoveSpeedFiring
	local flickStart = state.FlickStart
	if state.Rolling then
		return RollerRules.RollSpeed(definition, state.RollTime)
	end
	if flickStart ~= nil then
		local t = math.clamp((now - flickStart) / params.FlickWindup, 0, 1)
		return firing + (firing * params.MoveSpeedWindupScale - firing) * t
	end
	local sinceFlick = now - state.FlickFiredAt
	if sinceFlick < params.FlickRecoveryTime then
		local remaining = (params.FlickRecoveryTime - sinceFlick) / params.FlickRecoveryTime
		return RUN_SPEED + (firing * params.FlickRecoveryScale - RUN_SPEED) * remaining
	end
	if sinceFlick < params.FlickFiringLinger then
		return firing
	end
	return nil
end

local function isWindingUp(weapon: Weapon): boolean
	return stateOf(weapon).FlickStart ~= nil
end

local function renderDrops(
	renderer: WeaponClient.Renderer,
	definition: WeaponDefinition,
	origin: Vector3,
	direction: Vector3,
	variant: string?,
	seed: number,
	color: Color3,
	data: { [string]: any }
)
	local params = RollerRules.Params(definition)
	local dropParams = RollerRules.DropParams(definition)
	for _, drop in RollerRules.Drops(definition, origin, direction, variant, seed) do
		local options = table.clone(data)
		options.Params = dropParams
		options.Radius = params.DropRadius
		options.Color = color
		options.ImpactSize = drop.PaintRadius
		renderer:Spawn(DROP_KIND, drop.Origin, drop.Velocity, options)
	end
end

local HOOKS: WeaponClient.Hooks = {
	Step = step,
	Reset = reset,
	GetMoveSpeed = getMoveSpeed,
	IsBusy = isWindingUp,
	IsAimHeld = function(weapon: Weapon): boolean
		return isWindingUp(weapon) or stateOf(weapon).Rolling
	end,
	GetLoop = function(weapon: Weapon): (string?, number?, number?)
		local state = stateOf(weapon)
		if not state.Rolling then
			return nil, nil, nil
		end
		-- INKWAVE: the drum's loop follows the roll speed.
		local ratio = RollerRules.RollSpeed(weapon.Definition, state.RollTime) / RollerRules.Params(weapon.Definition).RollSpeed
		return "RollLoop", 1 + ratio * 0.3, 0.7 * ratio
	end,
	RenderShot = function(weapon: Weapon, shot: ShotSpec)
		local renderer = weapon.Context.Renderer
		if renderer == nil then
			return
		end
		renderDrops(renderer, weapon.Definition, shot.Origin, shot.Direction, shot.Variant, shot.Seed, weapon.Context.GetInkColor(), {
			Predicted = true,
			HitTargets = weapon.Context.GetHitTargets,
			OnImpact = function(impact: Combat.ImpactInfo)
				weapon:RenderImpact(impact)
			end,
		})
	end,
	SendsActions = true,
}

function Roller.new(definition: WeaponDefinition, context: WeaponClient.Context): Weapon
	if definition.Roller == nil then
		error(string.format("Roller.new: weapon %s needs a Roller block", definition.Id), 2)
	end
	return WeaponClient.new(definition, context, HOOKS)
end

function Roller.Inspect(weapon: Weapon): { [string]: any }
	local state = stateOf(weapon)
	return {
		Cooldown = state.Cooldown,
		WindingUp = state.FlickStart ~= nil,
		Rolling = state.Rolling,
		RollTime = state.RollTime,
	}
end

function Roller.RenderRemoteShot(
	renderer: WeaponClient.Renderer,
	definition: WeaponDefinition,
	shot: Net.ShotFired,
	color: Color3,
	age: number
)
	renderDrops(renderer, definition, shot.Origin, shot.Direction, shot.Variant, shot.Seed, color, { Age = age, Predicted = false })
end

-- (Chat 28) Remote puppets swing the roller on a flick (CharacterVisualController "Flick").
function Roller.GetRemoteActions(shot: Net.ShotFired): { string }?
	if shot.Variant == "Flick" or shot.Variant == "FlickVertical" then
		return { "Fire", "Flick" }
	end
	return nil
end

return table.freeze(Roller)
