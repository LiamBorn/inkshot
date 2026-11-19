--!strict
--[[
	MapFixtures — small in-memory map models for the Maps specs. `valid()` builds a minimal map that
	passes MapValidator with no errors and no warnings; each spec then breaks exactly one thing.
	Models are never parented to the DataModel. Studs throughout.
	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local TAGS = Keys.Tags
local PAINT = Keys.PaintAttributes
local MARKER = Keys.MarkerAttributes
local MAP = Keys.MapAttributes

local MapFixtures = {}

export type PartSpec = {
	Name: string,
	Size: Vector3,
	Position: Vector3,
	Yaw: number?, -- degrees
	Class: ("Part" | "WedgePart")?,
	Shape: Enum.PartType?,
	PaintFaces: string?,
	Paint: boolean?, -- default true
}

local function folder(model: Model, name: string): Instance
	local found = model:FindFirstChild(name)
	if found then
		return found
	end
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = model
	return created
end

--[[
	Adds one geometry part (PaintSurface unless Paint = false, then NoPaint).
]]
function MapFixtures.addPart(model: Model, spec: PartSpec): BasePart
	local part: BasePart = if spec.Class == "WedgePart" then Instance.new("WedgePart") else Instance.new("Part")
	if spec.Shape and part:IsA("Part") then
		part.Shape = spec.Shape
	end
	part.Name = spec.Name
	part.Size = spec.Size
	part.CFrame = CFrame.new(spec.Position) * CFrame.Angles(0, math.rad(spec.Yaw or 0), 0)
	part.Anchored = true
	if spec.Paint == false then
		part:AddTag(TAGS.NoPaint)
	else
		part:AddTag(TAGS.PaintSurface)
		if spec.PaintFaces then
			part:SetAttribute(PAINT.PaintFaces, spec.PaintFaces)
		end
	end
	part.Parent = folder(model, "Geometry")
	return part
end

--[[
	Adds a part and its 180-degree counterpart (about the origin).
]]
function MapFixtures.addPair(model: Model, spec: PartSpec): (BasePart, BasePart)
	local a = MapFixtures.addPart(model, spec)
	local mirrored: PartSpec = {
		Name = spec.Name .. "_B",
		Size = spec.Size,
		Position = Vector3.new(-spec.Position.X, spec.Position.Y, -spec.Position.Z),
		Yaw = (spec.Yaw or 0) + 180,
		Class = spec.Class,
		Shape = spec.Shape,
		PaintFaces = spec.PaintFaces,
		Paint = spec.Paint,
	}
	return a, MapFixtures.addPart(model, mirrored)
end

local function marker(name: string, size: Vector3, position: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = CFrame.new(position)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Parent = parent
	return part
end

--[[
	A spawn pad for `teamId` centred at (x, z), resting on y = 0, facing `look`.
]]
function MapFixtures.addPad(model: Model, teamId: number, x: number, z: number, look: Vector3): Part
	local pad = Instance.new("Part")
	pad.Name = "SpawnPad_Team" .. teamId
	pad.Size = Vector3.new(16, 0.4, 16)
	local center = Vector3.new(x, 0.2, z)
	pad.CFrame = CFrame.lookAt(center, center + look)
	pad.Anchored = true
	pad:SetAttribute(MARKER.TeamId, teamId)
	pad:AddTag(TAGS.SpawnPoint)
	pad:AddTag(TAGS.NoPaint)
	pad.Parent = folder(model, "Spawns")
	return pad
end

--[[
	A minimal production map (strict rules) that validates with no errors and no warnings:
	a 64 x 128 floor, a centre block, a mirrored pair of cover blocks, a mirrored platform with a
	wedge ramp, two spawn pads, a kill volume and bounds.
]]
function MapFixtures.valid(): Model
	local model = Instance.new("Model")
	model.Name = "FixtureMap"
	model:SetAttribute(MAP.DisplayName, "Fixture Map")
	model:SetAttribute(MAP.SupportedModes, "*")
	model:SetAttribute(MAP.MaxPlayers, 8)
	model:SetAttribute(MAP.IsTestMap, false)
	for _, name in { "Geometry", "Spawns", "Volumes", "Objectives", "BotNodes", "Decor" } do
		folder(model, name)
	end

	MapFixtures.addPart(model, { Name = "Floor", Size = Vector3.new(64, 4, 128), Position = Vector3.new(0, -2, 0), PaintFaces = "Top" })
	MapFixtures.addPart(model, { Name = "Centre", Size = Vector3.new(8, 8, 8), Position = Vector3.new(0, 4, 0) })
	MapFixtures.addPair(model, { Name = "Cover", Size = Vector3.new(8, 6, 8), Position = Vector3.new(-14, 3, -20) })
	MapFixtures.addPair(model, { Name = "Platform", Size = Vector3.new(12, 4, 8), Position = Vector3.new(16, 2, -40) })
	-- Wedge ramp rising toward -Z onto the platform's +Z face (slope atan(4 / 16) = 14 degrees).
	MapFixtures.addPair(model, {
		Name = "Ramp",
		Class = "WedgePart",
		Size = Vector3.new(8, 4, 16),
		Position = Vector3.new(16, 2, -28),
		Yaw = 180,
		PaintFaces = "Top",
	})

	MapFixtures.addPad(model, 1, 0, -48, Vector3.zAxis)
	MapFixtures.addPad(model, 2, 0, 48, -Vector3.zAxis)

	local volumes = folder(model, "Volumes")
	marker("KillVolume", Vector3.new(512, 8, 512), Vector3.new(0, -40, 0), volumes):AddTag(TAGS.KillVolume)
	marker("MapBounds", Vector3.new(64, 64, 128), Vector3.new(0, 28, 0), volumes):AddTag(TAGS.MapBounds)
	return model
end

--[[
	Adds a BotNode marker part at `position`.
]]
function MapFixtures.addBotNode(model: Model, name: string, position: Vector3, teamId: number): Part
	local node = marker(name, Vector3.one, position, folder(model, "BotNodes"))
	node:SetAttribute(MARKER.TeamId, teamId)
	node:AddTag(TAGS.BotNode)
	return node
end

--[[
	Adds an ObjectiveMarker part at `position`.
]]
function MapFixtures.addObjective(model: Model, objectiveId: string, position: Vector3, teamId: number): Part
	local part = marker(objectiveId, Vector3.new(4, 1, 4), position, folder(model, "Objectives"))
	part:SetAttribute(MARKER.ObjectiveId, objectiveId)
	part:SetAttribute(MARKER.ObjectiveKind, "FlagBase")
	part:SetAttribute(MARKER.TeamId, teamId)
	part:AddTag(TAGS.ObjectiveMarker)
	return part
end

--[[
	Finds a named descendant BasePart (errors when missing, so a fixture typo fails loudly).
]]
function MapFixtures.part(model: Model, name: string): BasePart
	local found = model:FindFirstChild(name, true)
	if found == nil or not found:IsA("BasePart") then
		error("MapFixtures.part: no part named " .. name, 2)
	end
	return found
end

return MapFixtures
