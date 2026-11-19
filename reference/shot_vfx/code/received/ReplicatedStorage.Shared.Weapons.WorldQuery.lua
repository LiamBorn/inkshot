--!strict
--[[
	WorldQuery — the raycast rules for shots (server projectiles, hitscans, muzzle line of sight, client
	visual projectiles): solid geometry only (RespectCanCollide), water ignored, every character
	excluded (players' characters and Workspace.BotCharacters: combatants are hit through logical
	hurtboxes, never through parts), grates passed through (Keys.CollisionGroups.Grate), plus any extra
	instances the owner excludes (e.g. client-side visuals).

		local query = WorldQuery.new(extraExcluded?)
		query:Refresh()                          -- rebuild the exclusion list (characters come and go)
		query:Cast(origin, displacement): Hit?   -- { Position, Normal, Instance, Fraction }
		query:IsBlocked(from, to): boolean
	Owner: Chat 07.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

export type Hit = {
	Position: Vector3,
	Normal: Vector3,
	Instance: Instance?,
	Fraction: number,
}

local MAX_PASS_THROUGH = 4
local PASS_EPSILON = 0.02
local GRATE_GROUP = Keys.CollisionGroups.Grate

local WorldQuery = {}
WorldQuery.__index = WorldQuery

type Fields = {
	_params: RaycastParams,
	_extra: { Instance },
}

export type Query = typeof(setmetatable({} :: Fields, WorldQuery))

function WorldQuery.new(extraExcluded: { Instance }?): Query
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local self = setmetatable({ _params = params, _extra = extraExcluded or {} } :: Fields, WorldQuery)
	self:Refresh()
	return self
end

function WorldQuery.Refresh(self: Query)
	local list: { Instance } = table.clone(self._extra)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character ~= nil then
			table.insert(list, character)
		end
	end
	local bots = Workspace:FindFirstChild(Keys.Instances.BotCharacters)
	if bots ~= nil then
		table.insert(list, bots)
	end
	self._params.FilterDescendantsInstances = list
end

function WorldQuery.SetExtraExcluded(self: Query, extra: { Instance })
	self._extra = extra
	self:Refresh()
end

function WorldQuery.Cast(self: Query, origin: Vector3, displacement: Vector3): Hit?
	local total = displacement.Magnitude
	if total < 1e-9 then
		return nil
	end
	local direction = displacement / total
	local start = origin
	local travelled = 0
	for _ = 0, MAX_PASS_THROUGH do
		local remaining = total - travelled
		if remaining <= 1e-6 then
			return nil
		end
		local result = Workspace:Raycast(start, direction * remaining, self._params)
		if result == nil then
			return nil
		end
		local instance = result.Instance
		local hitDistance = travelled + result.Distance
		if instance ~= nil and instance:IsA("BasePart") and instance.CollisionGroup == GRATE_GROUP then
			-- Shots, drips and sight lines pass through grates.
			travelled = hitDistance + PASS_EPSILON
			start = origin + direction * travelled
		else
			return {
				Position = result.Position,
				Normal = result.Normal,
				Instance = instance,
				Fraction = hitDistance / total,
			}
		end
	end
	return nil
end

function WorldQuery.IsBlocked(self: Query, from: Vector3, to: Vector3): boolean
	return self:Cast(from, to - from) ~= nil
end

return WorldQuery
