--!strict
--[[
	Blaster archetype (client) — a slow exploding shell: the Ink RPG since 2026-10-03 (written for
	INKWAVE's Popper Blaster; the numbers below are the Popper's, the RPG's live in WeaponConfig). INKWAVE_Weapons.md §B.4
	(weapons.js:123-140, 874-891).

	Firing: Common/AutoFire at FireInterval (0.78 s), 9 ink per shell, no ballistic correction (the shell
	flies straight: no gravity or drag), cone 1.2 degrees grounded / 4 airborne (no bloom). The shell
	lives Range / Speed (0.457 s, ~43 studs) and bursts on a body, on geometry or mid-air: the local
	prediction plays the explosion (ProjectileRenderer:PlayBurst, ExplosionFxRadius) at the predicted
	burst point; the server decides direct and splash damage and paints. Firing move speed 16 studs/s.
	Owner: Chat 12.
	Ink RPG (2026-10-03): a Blaster entry with `Blaster.Rocket = true` is drawn as a rocket with a
	smoke trail (renderer kind "Rocket") and ends in a fireball (ProjectileRenderer:PlayExplosion) with
	the "RocketBoom" cue instead of the ink burst.
	Zoom (2026-10-07, Shared/Weapons/Zoom): the cone is x the zoom's SpreadScale ramp at the shot's time.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponClient = require(ReplicatedStorage.Shared.Weapons.WeaponClient)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local AutoFire = require(script.Parent.Common.AutoFire)
local Rounds = require(script.Parent.Common.Rounds)

type ShotSpec = Combat.ShotSpec
type Weapon = WeaponClient.Weapon
type WeaponDefinition = WeaponData.WeaponDefinition

type BlasterState = {
	Fire: AutoFire.State,
}

local SHELL_KIND = "Blast"
local ROCKET_KIND = "Rocket"

local Blaster = {
	Archetype = "Blaster" :: Combat.ArchetypeId,
}

local function explosionRadius(definition: WeaponDefinition): number
	local block = definition.Blaster
	return if block ~= nil and type(block.ExplosionFxRadius) == "number" then block.ExplosionFxRadius else 7.6
end

local function isRocket(definition: WeaponDefinition): boolean
	local block = definition.Blaster
	return block ~= nil and block.Rocket == true
end

local function shellKind(definition: WeaponDefinition): string
	return if isRocket(definition) then ROCKET_KIND else SHELL_KIND
end

-- The cone of a shell leaving at `time` (default now): grounded / airborne, x the zoom's spread ramp.
local function cone(weapon: Weapon, time: number?): number
	local base = Spread.ConeDegrees(assert(weapon.Definition.Spread, "Blaster: Spread block required"), weapon:IsGrounded(), 0)
	return base * weapon:GetZoomSpreadScale(time)
end

-- Renderer callbacks that end a shell in an explosion (impact or mid-air expiry).
local function burstCallbacks(
	renderer: WeaponClient.Renderer,
	definition: WeaponDefinition,
	color: Color3,
	onImpact: ((Combat.ImpactInfo) -> ())?,
	playCue: ((cue: string, position: Vector3?) -> ())?
): { [string]: any }
	local radius = explosionRadius(definition)
	local rocket = isRocket(definition)
	local function explode(position: Vector3)
		local playExplosion = renderer.PlayExplosion
		if rocket and playExplosion ~= nil then
			playExplosion(renderer, position, color, radius)
		else
			local playBurst = renderer.PlayBurst
			if playBurst ~= nil then
				playBurst(renderer, position, color, radius)
			end
		end
		if playCue ~= nil then
			playCue(if rocket then "RocketBoom" else "BlasterBoom", position)
		end
	end
	return {
		OnImpact = function(impact: Combat.ImpactInfo)
			if onImpact ~= nil then
				onImpact(impact)
			else
				renderer:PlayImpact(impact.Position, impact.Normal, color, radius)
			end
			explode(impact.Position)
		end,
		OnExpire = explode,
	}
end

local function step(weapon: Weapon, dt: number, out: { ShotSpec })
	local state = weapon.State :: BlasterState
	local definition = weapon.Definition
	local active = weapon:IsTriggerActive() and weapon:CanUseWeapon()
	AutoFire.Step(weapon, state.Fire, dt, active, function(shotTime: number)
		local solution = weapon:GetAimSolution()
		if solution == nil then
			return "Stop"
		end
		if not weapon:TrySpendInk(definition.InkCost) then
			return "Empty", definition.FireInterval
		end
		table.insert(out, weapon:FireShot(solution, shotTime, cone(weapon, shotTime)))
		return "Shot", definition.FireInterval
	end)
end

local HOOKS: WeaponClient.Hooks = {
	Step = step,
	Reset = function(weapon: Weapon)
		(weapon.State :: any).Fire = AutoFire.newState(weapon.Definition.FireInterval)
	end,
	GetSpread = cone,
	RenderShot = function(weapon: Weapon, shot: ShotSpec)
		local renderer = weapon.Context.Renderer
		if renderer == nil then
			return
		end
		Rounds.RenderPredicted(
			weapon,
			shot,
			shellKind(weapon.Definition),
			burstCallbacks(renderer, weapon.Definition, weapon.Context.GetInkColor(), function(impact: Combat.ImpactInfo)
				weapon:RenderImpact(impact)
			end, function(cue: string, position: Vector3?)
				weapon:PlayCue(cue, position)
			end)
		)
	end,
}

function Blaster.new(definition: WeaponDefinition, context: WeaponClient.Context): Weapon
	if definition.Projectile == nil or definition.Spread == nil or definition.Blaster == nil then
		error(string.format("Blaster.new: weapon %s needs Projectile, Spread and Blaster blocks", definition.Id), 2)
	end
	return WeaponClient.new(definition, context, HOOKS)
end

function Blaster.RenderRemoteShot(
	renderer: WeaponClient.Renderer,
	definition: WeaponDefinition,
	shot: Net.ShotFired,
	color: Color3,
	age: number,
	remote: any?
)
	local playCue = if remote ~= nil then remote.PlayCue else nil
	Rounds.RenderRemote(renderer, definition, shot, color, age, shellKind(definition), burstCallbacks(renderer, definition, color, nil, playCue))
end

return table.freeze(Blaster)
