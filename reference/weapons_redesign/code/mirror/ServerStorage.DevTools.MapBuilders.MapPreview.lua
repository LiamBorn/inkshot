--!strict
--[[
	MapPreview — temporary Workspace copies of ServerStorage.Maps templates for screenshots and
	visual checks (DevTools only). Copies are named "_MapPreview_<MapId>" and lifted by an offset
	(default 300 studs up) so they clear the place's template Baseplate. Always call Clear() when
	done: previews are not maps and must never be saved into the place.

		local MapPreview = FreshRequire.new():Require(DevTools.MapBuilders.MapPreview)
		MapPreview.Show("TidewaterPlaza")      -- then screen_capture from MapPreview.Shots(...)
		MapPreview.Clear()
	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)

local PREFIX = "_MapPreview_"
local DEFAULT_OFFSET = Vector3.new(0, 300, 0)

local MapPreview = {}

export type Shot = { Name: string, Position: Vector3, LookAt: Vector3 }

--[[
	Clones ServerStorage.Maps[mapId] into Workspace, moved by `offset`. Replaces an older preview of
	the same map. Returns the copy.
]]
function MapPreview.Show(mapId: string, offset: Vector3?): Model
	local maps = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	local template = maps and maps:FindFirstChild(mapId)
	if template == nil or not template:IsA("Model") then
		error("MapPreview.Show: ServerStorage.Maps has no model named " .. mapId, 2)
	end
	local existing = Workspace:FindFirstChild(PREFIX .. mapId)
	if existing then
		existing:Destroy()
	end
	local copy = template:Clone()
	copy.Name = PREFIX .. mapId
	copy:PivotTo(copy:GetPivot() + (offset or DEFAULT_OFFSET))
	copy.Parent = Workspace
	return copy
end

--[[
	Destroys every preview copy in Workspace. Returns how many were removed.
]]
function MapPreview.Clear(): number
	local removed = 0
	for _, child in Workspace:GetChildren() do
		if string.sub(child.Name, 1, #PREFIX) == PREFIX then
			child:Destroy()
			removed += 1
		end
	end
	return removed
end

--[[
	Suggested screenshot cameras for a preview copy (overview, both spawns, mid, flank).
]]
function MapPreview.Shots(preview: Model): { Shot }
	local bounds = MapQuery.getBounds(preview)
	if bounds == nil then
		error("MapPreview.Shots: the preview has no MapBounds", 2)
	end
	local c = bounds.Center
	local floorY = bounds.MinY + 16 -- MapBounds of production maps start 16 studs under the floor
	local halfX, halfZ = bounds.Size.X / 2, bounds.Size.Z / 2
	local shots: { Shot } = {
		{
			Name = "Overview",
			Position = Vector3.new(c.X + halfX * 1.6, floorY + halfZ * 1.1, c.Z - halfZ * 0.9),
			LookAt = Vector3.new(c.X, floorY, c.Z),
		},
		{
			Name = "TopDown",
			Position = Vector3.new(c.X + 0.5, floorY + halfZ * 1.35, c.Z),
			LookAt = Vector3.new(c.X, floorY, c.Z),
		},
	}
	local pad1 = MapQuery.getSpawnPad(preview, 1)
	if pad1 then
		local top = MapQuery.getPadTop(pad1)
		table.insert(shots, {
			Name = "FromAlphaSpawn",
			Position = top + Vector3.new(0, 7, -6),
			LookAt = Vector3.new(c.X, floorY + 4, c.Z),
		})
	end
	local pad2 = MapQuery.getSpawnPad(preview, 2)
	if pad2 then
		local top = MapQuery.getPadTop(pad2)
		table.insert(shots, {
			Name = "FromBravoSpawn",
			Position = top + Vector3.new(0, 7, 6),
			LookAt = Vector3.new(c.X, floorY + 4, c.Z),
		})
	end
	table.insert(shots, {
		Name = "MidFlank",
		Position = Vector3.new(c.X - halfX * 0.85, floorY + 10, c.Z - halfZ * 0.25),
		LookAt = Vector3.new(c.X, floorY + 4, c.Z),
	})
	return shots
end

return MapPreview
