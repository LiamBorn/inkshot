--!strict
--[[
	WorldQuery — the raycast rules for shots (server projectiles, hitscans, muzzle line of sight, client
	visual projectiles): solid geometry only (RespectCanCollide), water ignored, every character
	excluded (players' characters and Workspace.BotCharacters: combatants are hit through logical
	hurtboxes, never through parts), grates passed through (Keys.CollisionGroups.Grate), plus any extra
	instances the owner excludes (e.g. client-side visuals).
	(2026-10-11, user request: base forcefields "stop bullets always like if you shot to it it wont go through")
	A team base's field panel (Shared/Maps/BaseFields: <map>.TeamForcefields) stops every cast from BOTH sides,
	though the panels are non-colliding parts: Cast returns the panel hit when it is nearer than the world hit, so
	rounds, hitscans, bombs, rockets, specials, blast / splash line of sight and muzzle checks (server) and the
	visual rounds (client) all end on it.

		local query = WorldQuery.new(extraExcluded?)
		query:Refresh()                          -- rebuild the exclusion list (characters come and go)
		query:Watch(): () -> ()                  -- (audit 2026-11-14) keep it current from signals; returns a stop
		query:Cast(origin, displacement): Hit?   -- { Position, Normal, Instance, Fraction }
		query:IsBlocked(from, to): boolean
	Owner: Chat 07.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields)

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

--[[
	(audit 2026-11-14, Round 6, client_gameplay#63) Keeps the exclusion list current from signals instead of a timer:
	a player's Character set or cleared, a player joining, Workspace.BotCharacters coming or going. The list is the one
	Refresh builds. Returns a function that disconnects it.
]]
function WorldQuery.Watch(self: Query): () -> ()
	local connections: { RBXScriptConnection } = {}
	local function refresh()
		self:Refresh()
	end
	local function watchPlayer(player: Player)
		table.insert(connections, player:GetPropertyChangedSignal("Character"):Connect(refresh))
	end
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	table.insert(connections, Players.PlayerAdded:Connect(function(player: Player)
		watchPlayer(player)
		refresh()
	end))
	local function onWorkspaceChild(child: Instance)
		if child.Name == Keys.Instances.BotCharacters then
			refresh()
		end
	end
	table.insert(connections, Workspace.ChildAdded:Connect(onWorkspaceChild))
	table.insert(connections, Workspace.ChildRemoved:Connect(onWorkspaceChild))
	refresh()
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end
end

-- The world part of Cast (solid geometry, grates passed through).
local function castWorld(self: Query, origin: Vector3, displacement: Vector3, total: number): Hit?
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

function WorldQuery.Cast(self: Query, origin: Vector3, displacement: Vector3): Hit?
	local total = displacement.Magnitude
	if total < 1e-9 then
		return nil
	end
	local hit = castWorld(self, origin, displacement, total)
	-- (2026-10-11, base forcefields) a field panel nearer than the world hit stops the cast there
	local field = BaseFields.CastPanels(origin, displacement)
	if field ~= nil and (hit == nil or field.Fraction <= hit.Fraction) then
		return { Position = field.Position, Normal = field.Normal, Instance = field.Instance, Fraction = field.Fraction }
	end
	return hit
end

function WorldQuery.IsBlocked(self: Query, from: Vector3, to: Vector3): boolean
	return self:Cast(from, to - from) ~= nil
end

return WorldQuery
