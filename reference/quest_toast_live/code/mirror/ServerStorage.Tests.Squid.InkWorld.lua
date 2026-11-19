--!strict
--[[
	InkWorld — Tests/Movement/FakeWorld plus painted zones for the squid specs. Ink is looked up at the
	probe HIT position (like the TurfGrid cell under a raycast hit): a zone is a box (padded by 0.01 so
	hits on a face are inside); the LAST zone containing the hit wins (overpainting). WallRelation
	answers Friendly only for zones marked swimmable (like MovementEnvironment.BindInk).
	Owner: Chat 06 (test helper, not a spec).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local FakeWorld = require(script.Parent.Parent.Movement.FakeWorld)

type InkRelation = MovementTypes.InkRelation

export type Zone = { Min: Vector3, Max: Vector3, Relation: InkRelation, Swimmable: boolean }

export type InkWorld = {
	World: FakeWorld.World,
	Zones: { Zone },
	GroundQueries: number,
	WallQueries: number,
	Paint: (self: InkWorld, min: Vector3, max: Vector3, relation: InkRelation, swimmable: boolean?) -> Zone,
	Remove: (self: InkWorld, zone: Zone) -> (),
	RelationAt: (self: InkWorld, position: Vector3) -> (InkRelation, boolean),
	Environment: (self: InkWorld) -> MovementTypes.Environment,
}

local PAD = 0.01

local InkWorld = {}

function InkWorld.new(world: FakeWorld.World?): InkWorld
	local self = {
		World = world or FakeWorld.new(),
		Zones = {},
		GroundQueries = 0,
		WallQueries = 0,
	} :: any

	function self.Paint(this: InkWorld, min: Vector3, max: Vector3, relation: InkRelation, swimmable: boolean?): Zone
		local zone: Zone = {
			Min = min - Vector3.one * PAD,
			Max = max + Vector3.one * PAD,
			Relation = relation,
			Swimmable = swimmable ~= false,
		}
		table.insert(this.Zones, zone)
		return zone
	end

	function self.Remove(this: InkWorld, zone: Zone)
		local index = table.find(this.Zones, zone)
		if index ~= nil then
			table.remove(this.Zones, index)
		end
	end

	function self.RelationAt(this: InkWorld, position: Vector3): (InkRelation, boolean)
		for index = #this.Zones, 1, -1 do
			local zone = this.Zones[index]
			local min, max = zone.Min, zone.Max
			if
				position.X >= min.X
				and position.X <= max.X
				and position.Y >= min.Y
				and position.Y <= max.Y
				and position.Z >= min.Z
				and position.Z <= max.Z
			then
				return zone.Relation, zone.Swimmable
			end
		end
		return "Neutral", true
	end

	function self.Environment(this: InkWorld): MovementTypes.Environment
		local world = this.World
		return {
			Raycast = function(origin: Vector3, direction: Vector3): (Vector3?, Vector3?, Instance?)
				return world:Raycast(origin, direction)
			end,
			GroundRelation = function(_instance: Instance?, position: Vector3, _normal: Vector3): InkRelation
				this.GroundQueries += 1
				local relation = this:RelationAt(position)
				return relation :: InkRelation
			end,
			WallRelation = function(_instance: Instance?, position: Vector3, _normal: Vector3): InkRelation
				this.WallQueries += 1
				local relation, swimmable = this:RelationAt(position)
				if not swimmable then
					return (if relation == "Hostile" then "Hostile" else "Neutral") :: InkRelation
				end
				return relation :: InkRelation
			end,
		}
	end

	return self :: InkWorld
end

return InkWorld
