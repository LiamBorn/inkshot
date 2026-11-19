--!strict
--[[
	Slosher archetype (client) — Tidebucket Slosher: a heave, then an 8-glob wave over cover.
	INKWAVE_Weapons.md §B.6 (weapons.js:318-332, 804-846).

	Press or hold: with the cooldown over, InkCost (7.5) is paid and a Windup (0.13 s) heave starts;
	then one RequestWeaponFire leaves (ClientTime = heave start + wind-up) carrying the aim as
	Direction (towards the clamped aim point) + Charge (the normalised horizontal distance) — the
	server rebuilds the same lob from them (Common/SlosherRules). Held, it repeats every FireInterval
	(0.62 s); out of ink it retries after EmptyRetry (0.2 s). Move speed 11.76 during the heave, 16.8
	for FiringLinger after. Busy (squid blocked) during the heave. Rendering: the 8 globs with their
	staggered launch (ProjectileRenderer data Delay).
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local WeaponClient = require(ReplicatedStorage.Shared.Weapons.WeaponClient)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local SlosherRules = require(script.Parent.Common.SlosherRules)

type ShotSpec = Combat.ShotSpec
type Weapon = WeaponClient.Weapon
type WeaponDefinition = WeaponData.WeaponDefinition

type SlosherState = {
	Cooldown: number,
	HeaveStart: number?,
}

local GLOB_KIND = "Glob"

local Slosher = {
	Archetype = "Slosher" :: Combat.ArchetypeId,
}

local function stateOf(weapon: Weapon): SlosherState
	return weapon.State :: any
end

local function release(weapon: Weapon, out: { ShotSpec })
	local state = stateOf(weapon)
	local definition = weapon.Definition
	local params = SlosherRules.Params(definition)
	local fireTime = (state.HeaveStart :: number) + params.Windup
	state.HeaveStart = nil
	state.Cooldown = definition.FireInterval - params.Windup - (weapon.Context.Now() - fireTime)
	local raw = weapon.Context.GetAimSolution()
	if raw == nil or not weapon:CanUseWeapon() then
		return -- ink was paid at the heave start (INKWAVE): an interrupted heave loses it
	end
	local direction, charge = SlosherRules.EncodeAim(definition, raw.Origin, raw.AimPoint, raw.Direction)
	weapon:MarkFiring()
	table.insert(out, weapon:FireShot({ Origin = raw.Origin, Direction = direction, AimPoint = raw.AimPoint }, fireTime, nil, charge))
end

local function step(weapon: Weapon, dt: number, out: { ShotSpec })
	local state = stateOf(weapon)
	local definition = weapon.Definition
	local params = SlosherRules.Params(definition)
	local now = weapon.Context.Now()
	state.Cooldown -= dt
	if state.HeaveStart ~= nil then
		weapon:MarkFiring()
		if now - (state.HeaveStart :: number) >= params.Windup then
			release(weapon, out)
		end
		return
	end
	if not weapon:IsTriggerActive() or not weapon:CanUseWeapon() then
		if state.Cooldown < 0 then
			state.Cooldown = 0
		end
		return
	end
	if state.Cooldown > 0 then
		return
	end
	weapon:ConsumePress()
	if weapon:TrySpendInk(definition.InkCost) then
		-- Held: the heave starts the moment the cooldown crossed zero, so throws are exactly
		-- FireInterval apart (the spacing the server's rate check expects).
		state.HeaveStart = now + math.max(state.Cooldown, -dt)
		weapon:MarkFiring()
	else
		weapon:EmptyClick()
		state.Cooldown = params.EmptyRetry
	end
end

local function isHeaving(weapon: Weapon): boolean
	return stateOf(weapon).HeaveStart ~= nil
end

local function renderGlobs(
	renderer: WeaponClient.Renderer,
	definition: WeaponDefinition,
	origin: Vector3,
	direction: Vector3,
	charge: number?,
	color: Color3,
	data: { [string]: any },
	playCue: ((cue: string, position: Vector3?) -> ())?
)
	local globParams = SlosherRules.GlobParams(definition)
	for _, glob in SlosherRules.Globs(definition, origin, direction, charge or 0) do
		local options = table.clone(data)
		options.Params = globParams
		options.Radius = glob.HitRadius
		options.Color = color
		options.Delay = glob.Delay
		options.ImpactSize = glob.PaintRadius
		if glob.Head and playCue ~= nil then
			-- The head glob's landing is the heavy splash (INKWAVE slosh_land).
			local onImpact = data.OnImpact
			options.OnImpact = function(impact: Combat.ImpactInfo)
				if onImpact ~= nil then
					onImpact(impact)
				else
					renderer:PlayImpact(impact.Position, impact.Normal, color, glob.PaintRadius)
				end
				playCue("SloshLand", impact.Position)
			end
		end
		renderer:Spawn(GLOB_KIND, origin, glob.Velocity, options)
	end
end

local HOOKS: WeaponClient.Hooks = {
	Step = step,
	Reset = function(weapon: Weapon)
		local state = weapon.State :: any
		state.Cooldown = 0
		state.HeaveStart = nil
	end,
	GetMoveSpeed = function(weapon: Weapon): number?
		if isHeaving(weapon) then
			return SlosherRules.Params(weapon.Definition).MoveSpeedHeave
		end
		return if weapon:IsFiringRecently() then weapon.Definition.MoveSpeedFiring else nil
	end,
	IsBusy = isHeaving,
	IsAimHeld = isHeaving,
	RenderShot = function(weapon: Weapon, shot: ShotSpec)
		local renderer = weapon.Context.Renderer
		if renderer == nil then
			return
		end
		renderGlobs(renderer, weapon.Definition, shot.Origin, shot.Direction, shot.Charge, weapon.Context.GetInkColor(), {
			Predicted = true,
			HitTargets = weapon.Context.GetHitTargets,
			OnImpact = function(impact: Combat.ImpactInfo)
				weapon:RenderImpact(impact)
			end,
		}, function(cue: string, position: Vector3?)
			weapon:PlayCue(cue, position)
		end)
	end,
}

function Slosher.new(definition: WeaponDefinition, context: WeaponClient.Context): Weapon
	if definition.Slosher == nil then
		error(string.format("Slosher.new: weapon %s needs a Slosher block", definition.Id), 2)
	end
	return WeaponClient.new(definition, context, HOOKS)
end

function Slosher.RenderRemoteShot(
	renderer: WeaponClient.Renderer,
	definition: WeaponDefinition,
	shot: Net.ShotFired,
	color: Color3,
	age: number,
	remote: any?
)
	local playCue = if remote ~= nil then remote.PlayCue else nil
	renderGlobs(renderer, definition, shot.Origin, shot.Direction, shot.Charge, color, { Age = age, Predicted = false }, playCue)
end

return table.freeze(Slosher)
