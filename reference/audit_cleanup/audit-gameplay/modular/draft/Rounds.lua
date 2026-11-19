--!strict
--[[
	Rounds — client visuals for ballistic rounds shared by the Chat 12 archetypes and (audit 2026-11-12, shared#25)
	the Shooter's pellets (Rounds.Spawn). Local predictions fly along the direction the server will resolve
	(WeaponClient:GetFinalDirection: the request direction deviated by the shot seed); remote copies fly
	along ShotFired.Direction, fast-forwarded by their age. Both stop at walls and (predictions) at
	hostile hurtboxes, then burst in the shooter's ink colour.

		Rounds.RenderPredicted(weapon, shot, kind?, extra?)            -- the weapon's Projectile block
		Rounds.RenderRemote(renderer, definition, shot, color, age, kind?, extra?)
		Rounds.Spawn(renderer, kind, origin, velocity, params, radius, color, data)   -- any round
	`extra` is merged into the renderer data (e.g. OnExpire for blaster mid-air bursts).
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local WeaponClient = require(ReplicatedStorage.Shared.Weapons.WeaponClient)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

type Weapon = WeaponClient.Weapon
type WeaponDefinition = WeaponData.WeaponDefinition

local Rounds = {}

local function merge(base: { [string]: any }, extra: { [string]: any }?): { [string]: any }
	if extra ~= nil then
		for key, value in extra do
			base[key] = value
		end
	end
	return base
end

function Rounds.Spawn(
	renderer: WeaponClient.Renderer,
	kind: string,
	origin: Vector3,
	velocity: Vector3,
	params: Ballistics.Params,
	radius: number,
	color: Color3,
	data: { [string]: any }?
): number
	return renderer:Spawn(kind, origin, velocity, merge({ Params = params, Radius = radius, Color = color }, data))
end

function Rounds.RenderPredicted(weapon: Weapon, shot: Combat.ShotSpec, kind: string?, extra: { [string]: any }?)
	local renderer = weapon.Context.Renderer
	local projectile = weapon.Definition.Projectile
	if renderer == nil or projectile == nil then
		return
	end
	local direction = weapon:GetFinalDirection(shot)
	Rounds.Spawn(
		renderer,
		kind or "Shot",
		shot.Origin,
		direction * projectile.Speed,
		projectile,
		projectile.Radius,
		weapon.Context.GetInkColor(),
		merge({
			Predicted = true,
			HitTargets = weapon.Context.GetHitTargets,
			OnImpact = function(impact: Combat.ImpactInfo)
				weapon:RenderImpact(impact)
			end,
		}, extra)
	)
end

function Rounds.RenderRemote(
	renderer: WeaponClient.Renderer,
	definition: WeaponDefinition,
	shot: Net.ShotFired,
	color: Color3,
	age: number,
	kind: string?,
	extra: { [string]: any }?
)
	local projectile = definition.Projectile
	if projectile == nil then
		return
	end
	local paint = definition.Paint
	Rounds.Spawn(
		renderer,
		kind or "Shot",
		shot.Origin,
		shot.Direction.Unit * projectile.Speed,
		projectile,
		projectile.Radius,
		color,
		merge({
			Age = age,
			Predicted = false,
			ImpactSize = if paint then paint.ImpactRadius else nil,
		}, extra)
	)
end

return table.freeze(Rounds)
