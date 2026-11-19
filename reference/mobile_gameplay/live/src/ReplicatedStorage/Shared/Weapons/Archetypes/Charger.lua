--!strict
--[[
	Charger archetype (client) — Ink Sniper: charge, then a hitscan beam on release.
	INKWAVE_Weapons.md §B.3 (weapons.js:142-174, 915-960, 1344-1372; cameraRig.js:367-370).

	Hold (cooldown over, able to fire): charging starts when the tank holds StartInkFraction of a full
	shot (3.6), then follows the S-curve (Common/ChargerRules: 1.25 t for the first 20 %, then linear to
	full at 1.0 s), capped by ink / 18; a full charge can be held forever. Release: one RequestWeaponFire
	with Charge = max(0.12, c) (the server caps it by its own charge clock), 18 x c ink, then a 0.28 s
	cooldown. While charging: move speed lerp(16.8, 7.2, min(1, 3c)), camera zoom (FOV -6c degrees, -14 at
	full) and boom pull-in, the aim pose held, squid blocked, and a laser sight (the renderer's SetLaser;
	other players see it through the server's telegraphs). Reticle Charge = the live charge.
	Remote: "ChargeBegin"/"ChargeHold" telegraphs draw the shooter's laser from their live aim
	(RemoteHelpers), "ChargeEnd" or the shot clear it; the shot draws the beam.
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponClient = require(ReplicatedStorage.Shared.Weapons.WeaponClient)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local ChargerRules = require(script.Parent.Common.ChargerRules)

type ShotSpec = Combat.ShotSpec
type Weapon = WeaponClient.Weapon
type WeaponDefinition = WeaponData.WeaponDefinition

type ChargerState = {
	Cooldown: number,
	Charging: boolean,
	HoldTime: number, -- seconds charged so far
	Charge: number,
	LaserOn: boolean,
	FullCued: boolean, -- the "ChargerFull" cue played for this charge
}

local LOCAL_LASER = "LocalCharger"
local VARIANT_BEGIN = "ChargeBegin"
local VARIANT_HOLD = "ChargeHold"
local VARIANT_END = "ChargeEnd"

local Charger = {
	Archetype = "Charger" :: Combat.ArchetypeId,
	Telegraphs = table.freeze({ Begin = VARIANT_BEGIN, Hold = VARIANT_HOLD, End = VARIANT_END }),
}

local function stateOf(weapon: Weapon): ChargerState
	return weapon.State :: any
end

local function setLaser(weapon: Weapon, on: boolean)
	local state = stateOf(weapon)
	if state.LaserOn == on then
		return
	end
	state.LaserOn = on
	local renderer = weapon.Context.Renderer
	local setter = if renderer ~= nil then renderer.SetLaser else nil
	if renderer == nil or setter == nil then
		return
	end
	if not on then
		setter(renderer, LOCAL_LASER, nil)
		return
	end
	local definition = weapon.Definition
	setter(renderer, LOCAL_LASER, function(): (Vector3?, Vector3?, number?, number?)
		local solution = weapon.Context.GetAimSolution()
		if solution == nil or not stateOf(weapon).Charging then
			return nil, nil, nil, nil
		end
		local charge = stateOf(weapon).Charge
		return solution.Origin, solution.Direction, ChargerRules.Range(definition, charge), ChargerRules.LaserWidth(definition, charge)
	end, weapon.Context.GetInkColor())
end

local function reset(weapon: Weapon)
	local state = weapon.State :: any
	state.Cooldown = 0
	state.Charging = false
	state.HoldTime = 0
	state.Charge = 0
	state.LaserOn = state.LaserOn == true
	state.FullCued = false
	setLaser(weapon, false)
end

local function step(weapon: Weapon, dt: number, out: { ShotSpec })
	local state = stateOf(weapon)
	local definition = weapon.Definition
	local params = ChargerRules.Params(definition)
	state.Cooldown -= dt
	local canUse = weapon:CanUseWeapon()
	-- Wave H (Chat 32): a magazine weapon charges with a round in the magazine (the tank is not used).
	local magazine = weapon:UsesMagazine()
	if weapon:IsPrimaryDown() and state.Cooldown <= 0 and canUse then
		local ink = weapon.Context.GetInk()
		if not state.Charging then
			local empty = if magazine then not weapon:HasRound() else ink < definition.InkCost * params.StartInkFraction
			if empty then
				weapon:EmptyClick()
				return
			end
			state.Charging = true
			state.FullCued = false
			state.HoldTime = 0
			state.Charge = 0
		end
		state.HoldTime += dt
		local cap = if magazine then 1 else ink / definition.InkCost
		state.Charge = math.min(cap, ChargerRules.ChargeAt(definition, state.HoldTime))
		if state.Charge >= 1 and not state.FullCued then
			state.FullCued = true
			weapon:PlayCue("ChargerFull")
		end
		setLaser(weapon, true)
		return
	end
	if not state.Charging then
		return
	end
	-- Released (or no longer able to fire): the shot leaves now, or the charge is lost.
	state.Charging = false
	setLaser(weapon, false)
	local charge = math.max(params.MinCharge, state.Charge)
	state.Charge = 0
	state.HoldTime = 0
	local solution = weapon.Context.GetAimSolution()
	if not canUse or solution == nil then
		return
	end
	if magazine then
		if not weapon:TrySpendInk(0) then -- one round
			weapon:EmptyClick()
			return
		end
	else
		weapon.Context.SpendInk(math.min(weapon.Context.GetInk(), ChargerRules.InkCost(definition, charge)))
	end
	weapon:MarkFiring()
	weapon:ConsumePress()
	state.Cooldown = definition.FireInterval
	table.insert(out, weapon:FireShot(solution, weapon.Context.Now(), nil, charge))
end

local function isCharging(weapon: Weapon): boolean
	return stateOf(weapon).Charging
end

-- The beam end for a predicted shot: the nearest predicted hostile hurtbox, else the range (walls are
-- clipped by the renderer).
local function predictedEnd(weapon: Weapon, shot: ShotSpec, length: number): Vector3
	local direction = shot.Direction.Unit
	local finish = shot.Origin + direction * length
	local targets = weapon.Context.GetHitTargets
	if targets == nil then
		return finish
	end
	local radius = ChargerRules.HitRadius(weapon.Definition)
	local best = math.huge
	for _, target in targets() do
		local fraction = Hurtbox.TestSegment(shot.Origin, finish, target.Feet, target.Height, radius)
		if fraction ~= nil and fraction < best then
			best = fraction
		end
	end
	return if best <= 1 then shot.Origin + direction * (length * best) else finish
end

local function beamWidth(definition: WeaponDefinition, charge: number): number
	local params = ChargerRules.Params(definition)
	return params.BeamWidth * (0.5 + 0.5 * math.clamp(charge, 0, 1))
end

local HOOKS: WeaponClient.Hooks = {
	Step = step,
	Reset = reset,
	OnUnequip = function(weapon: Weapon)
		stateOf(weapon).Charging = false
		setLaser(weapon, false)
	end,
	GetCharge = function(weapon: Weapon): number?
		local state = stateOf(weapon)
		return if state.Charging then state.Charge else 0
	end,
	GetMoveSpeed = function(weapon: Weapon): number?
		local state = stateOf(weapon)
		if state.Charging then
			return ChargerRules.MoveSpeed(weapon.Definition, state.Charge)
		end
		return if weapon:IsFiringRecently() then weapon.Definition.MoveSpeedFiring else nil
	end,
	GetCameraEffects = function(weapon: Weapon): (number?, number?)
		local state = stateOf(weapon)
		if not state.Charging then
			return nil, nil
		end
		return ChargerRules.CameraEffects(weapon.Definition, state.Charge)
	end,
	IsBusy = isCharging,
	GetLoop = function(weapon: Weapon): (string?, number?, number?)
		local state = stateOf(weapon)
		if not state.Charging then
			return nil, nil, nil
		end
		return "ChargerCharge", 1 + state.Charge * 0.3, 0.55
	end,
	IsAimHeld = isCharging,
	MinInk = function(weapon: Weapon): number
		return weapon.Definition.InkCost * ChargerRules.Params(weapon.Definition).StartInkFraction
	end,
	RenderShot = function(weapon: Weapon, shot: ShotSpec)
		local renderer = weapon.Context.Renderer
		if renderer == nil then
			return
		end
		local definition = weapon.Definition
		local charge = shot.Charge or 0
		local finish = predictedEnd(weapon, shot, ChargerRules.Range(definition, charge))
		local playBeam = renderer.PlayBeam
		if playBeam ~= nil then
			playBeam(renderer, shot.Origin, finish, weapon.Context.GetInkColor(), beamWidth(definition, charge))
		end
	end,
	SendsActions = true,
}

function Charger.new(definition: WeaponDefinition, context: WeaponClient.Context): Weapon
	if definition.Charger == nil then
		error(string.format("Charger.new: weapon %s needs a Charger block", definition.Id), 2)
	end
	return WeaponClient.new(definition, context, HOOKS)
end

function Charger.Inspect(weapon: Weapon): { [string]: any }
	local state = stateOf(weapon)
	return { Charging = state.Charging, Charge = state.Charge, HoldTime = state.HoldTime, Cooldown = state.Cooldown, Laser = state.LaserOn }
end

local function laserKey(shooterId: number): string
	return "Charger:" .. tostring(shooterId)
end

function Charger.RenderRemoteShot(
	renderer: WeaponClient.Renderer,
	definition: WeaponDefinition,
	shot: Net.ShotFired,
	color: Color3,
	_age: number,
	remote: any?
)
	local params = ChargerRules.Params(definition)
	local key = laserKey(shot.ShooterId)
	local setter = renderer.SetLaser
	local variant = shot.Variant
	if variant == VARIANT_BEGIN or variant == VARIANT_HOLD then
		if setter == nil then
			return
		end
		local startCharge = math.clamp(shot.Charge or 0, 0, 1)
		local startTime = shot.ServerTime
		setter(renderer, key, function(): (Vector3?, Vector3?, number?, number?)
			local origin, direction = shot.Origin, shot.Direction.Unit
			local now = startTime
			if remote ~= nil then
				now = remote.Now()
				local root = remote.GetRootPart(shot.ShooterId)
				local yaw, pitch = remote.GetAim(shot.ShooterId)
				if yaw ~= nil and pitch ~= nil then
					direction = Spread.FromYawPitch(yaw, pitch)
				end
				if root ~= nil then
					origin = ShotMath.GetMuzzle(ShotMath.GetChest(ShotMath.GetFeet(root.Position)), direction)
				end
			end
			local charge = math.min(1, startCharge + math.max(0, now - startTime) / params.ChargeTime)
			return origin, direction, ChargerRules.Range(definition, charge), ChargerRules.LaserWidth(definition, charge)
		end, color, params.TelegraphTtl)
		return
	end
	if setter ~= nil then
		setter(renderer, key, nil)
	end
	if variant == VARIANT_END then
		return
	end
	local charge = shot.Charge or 0
	local playBeam = renderer.PlayBeam
	if playBeam ~= nil then
		playBeam(renderer, shot.Origin, shot.Origin + shot.Direction.Unit * ChargerRules.Range(definition, charge), color, beamWidth(definition, charge))
	end
end

function Charger.GetRemoteActions(shot: Net.ShotFired): { string }?
	local variant = shot.Variant
	if variant == VARIANT_BEGIN then
		return { "AimStart" }
	elseif variant == VARIANT_HOLD then
		return {}
	elseif variant == VARIANT_END then
		return { "AimEnd" }
	end
	return { "AimEnd", "Fire" }
end

return table.freeze(Charger)
