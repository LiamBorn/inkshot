--!strict
--[[
	MapBuilders/BaseForcefields — installs the team base forcefields (Shared/Maps/BaseFields, BaseFieldConfig) into
	the rotation maps' templates (2026-10-11, user request: "make forcefields for each base to actually do protect
	the players and also to stop bullets always ... other team members cannot go inside your base through it").

		local Build = require(ServerStorage.DevTools.MapBuilders.BaseForcefields)
		Build.Run("TidewaterPlaza")                 -- creates its TeamForcefields.1 / .2 (panels + zone)
		Build.Run("TestArena", { Replace = true })  -- rebuilds what this builder made (never the user's parts)
		Build.Run("TestingMap")                     -- the user's own panels: tags them, adds the two zones

	Every plan lists team 1's boxes as world AABBs ({ Min, Max }); team 2 gets the same boxes turned 180 degrees about
	the map's centre (the maps are Rotate180-symmetric). A panel's thinnest axis is its normal. New panels copy the
	look of TestingMap's authored panel (ForceField material, the two striped beams, scaled to the new size), or
	BaseFieldConfig.Build when that panel is missing. Built parts carry the attribute BuiltBy = "BaseForcefields"; the
	user's parts never do, and Replace only removes built ones.
	Owner: base forcefields helper (2026-10-11; reference/base_forcefields/CHANGES.md).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local BaseFieldConfig = require(ReplicatedStorage.Shared.Config.BaseFieldConfig)

local CONFIG = BaseFieldConfig
local BUILD = CONFIG.Build
local BUILT_BY = "BuiltBy"
local BUILDER = "BaseForcefields"
local T = 0.75 -- panel thickness (TestingMap's authored panels are 0.748 thick)

export type Box = { Min: Vector3, Max: Vector3, Name: string }
export type Plan = {
	Center: Vector3, -- the Rotate180 centre (y ignored)
	Panels: { Box }, -- team 1 (team 2 is mirrored)
	Zones: { Box },
	TagExisting: boolean?, -- tag the user's untagged panels in the team folders (TestingMap)
}

local Build = {}

local function box(name: string, minV: Vector3, maxV: Vector3): Box
	return { Name = name, Min = minV, Max = maxV }
end

-- Team 1's boxes per map (studs, world). See CHANGES.md for how each base was measured.
Build.Plans = {
	-- Tidewater Plaza: team 1's base is the raised spawn deck (x -36..36, z -173.6..-140, top y 8.8) in front of the
	-- 14.4-stud back wall. The field closes the deck's three open sides, the gap above the back wall and the top.
	TidewaterPlaza = {
		Center = Vector3.zero,
		Panels = {
			box("Forcefield_Front", Vector3.new(-36 - T, 8.8, -140 - T), Vector3.new(36 + T, 34.8, -140)),
			box("Forcefield_West", Vector3.new(-36, 8.8, -173.6), Vector3.new(-36 + T, 34.8, -140)),
			box("Forcefield_East", Vector3.new(36 - T, 8.8, -173.6), Vector3.new(36, 34.8, -140)),
			box("Forcefield_Back", Vector3.new(-36, 14.4, -173.6), Vector3.new(36, 34.8, -173.6 + T)),
			box("Forcefield_Top", Vector3.new(-36, 34.8 - T, -173.6), Vector3.new(36, 34.8, -140)),
		},
		Zones = { box("BaseZone", Vector3.new(-36, 7.8, -173.6), Vector3.new(36, 34.8, -140)) },
	} :: Plan,
	-- Test Arena: team 1's base is the floor in front of the south end wall (24 tall) around its pad
	-- (x -8..8, z -92..-76). The field boxes x -16..16, z -96..-68 up to y 36 (12 above the walls: never reachable).
	TestArena = {
		Center = Vector3.zero,
		Panels = {
			box("Forcefield_Front", Vector3.new(-16 - T, 0, -68 - T), Vector3.new(16 + T, 36, -68)),
			box("Forcefield_West", Vector3.new(-16, 0, -96), Vector3.new(-16 + T, 36, -68)),
			box("Forcefield_East", Vector3.new(16 - T, 0, -96), Vector3.new(16, 36, -68)),
			box("Forcefield_Back", Vector3.new(-16, 24, -96), Vector3.new(16, 36, -96 + T)),
			box("Forcefield_Top", Vector3.new(-16, 36 - T, -96), Vector3.new(16, 36, -68)),
		},
		Zones = { box("BaseZone", Vector3.new(-16, -1, -96), Vector3.new(16, 36, -68)) },
	} :: Plan,
	-- TestingMap: the user's bases are closed rooms (walls, roof) with two gates each, already closed by the user's
	-- authored panels (TeamForcefields.1 / .2). Only the zones are added: the room inside, from the gates' panels
	-- (their face toward the enemy) to the back wall, floor to roof. Team 1 is at +Z here.
	TestingMap = {
		Center = Vector3.new(-473.11835, 0, 58.59649),
		Panels = {},
		Zones = {
			box("BaseZone", Vector3.new(-606.2444, 119.437, 257.1637), Vector3.new(-339.9923, 152.3446, 294.9326)),
		},
		TagExisting = true,
	} :: Plan,
}

-- A part's frame and size from an axis-aligned world box: the thinnest axis becomes the part's local X (the
-- authored panels' normal), the height its local Y, the length its local Z.
function Build.panelFrame(minV: Vector3, maxV: Vector3): (CFrame, Vector3)
	local size = maxV - minV
	local center = (minV + maxV) / 2
	if size.X <= size.Y and size.X <= size.Z then
		return CFrame.new(center), Vector3.new(size.X, size.Y, size.Z)
	elseif size.Z <= size.X and size.Z <= size.Y then
		return CFrame.new(center) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(size.Z, size.Y, size.X)
	end
	return CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(size.Y, size.X, size.Z)
end

-- `frame` turned 180 degrees about the vertical axis through `center`.
function Build.rotate180(frame: CFrame, center: Vector3): CFrame
	local pivot = Vector3.new(center.X, 0, center.Z)
	return CFrame.new(pivot) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-pivot) * frame
end

local function markBuilt(part: BasePart, teamId: number)
	part:SetAttribute(BUILT_BY, BUILDER)
	part:SetAttribute(CONFIG.Attributes.TeamId, teamId)
end

local function configureInvisible(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
end

-- TestingMap's authored panel (the look new panels copy), or nil.
function Build.template(): BasePart?
	local maps = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	local map = if maps ~= nil then maps:FindFirstChild("TestingMap") else nil
	local folder = if map ~= nil then map:FindFirstChild(CONFIG.FolderName) else nil
	if folder == nil then
		return nil
	end
	for _, descendant in folder:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:GetAttribute(BUILT_BY) == nil and descendant.Name == "Forcefield" then
			return descendant
		end
	end
	return nil
end

-- Scales a copied panel's beams and their attachments from the template's size to `size`.
local function rescaleLook(part: BasePart, from: Vector3, size: Vector3)
	local sy = if from.Y > 0 then size.Y / from.Y else 1
	local sz = if from.Z > 0 then size.Z / from.Z else 1
	for _, child in part:GetChildren() do
		if child:IsA("Attachment") then
			child.Position = Vector3.new(0, child.Position.Y * sy, child.Position.Z * sz)
		elseif child:IsA("Beam") then
			child.Width0 *= sy
			child.Width1 *= sy
		end
	end
end

-- The default look without a template: two striped beams along the panel's length.
local function addLook(part: BasePart, size: Vector3)
	part.Material = BUILD.Material
	part.Color = BUILD.Color
	part.Transparency = BUILD.Transparency
	local function attachment(name: string, position: Vector3): Attachment
		local created = Instance.new("Attachment")
		created.Name = name
		created.Position = position
		created.Parent = part
		return created
	end
	local h, l = size.Y / 4, size.Z / 2
	local pairsOf = { { attachment("0", Vector3.new(0, h, -l)), attachment("1", Vector3.new(0, h, l)) }, { attachment("3", Vector3.new(0, -h, -l)), attachment("2", Vector3.new(0, -h, l)) } }
	for _, ends in pairsOf do
		local beam = Instance.new("Beam")
		beam.Attachment0 = ends[1]
		beam.Attachment1 = ends[2]
		beam.Width0 = size.Y * 0.398
		beam.Width1 = size.Y * 0.398
		beam.FaceCamera = false
		beam.Segments = 25
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Texture = BUILD.StripeTexture
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 7
		beam.TextureSpeed = BUILD.StripeSpeed
		beam.Transparency = NumberSequence.new(BUILD.StripeTransparency)
		beam.Parent = part
	end
end

function Build.newPanel(name: string, frame: CFrame, size: Vector3, teamId: number, template: BasePart?): BasePart
	local part: BasePart
	if template ~= nil then
		part = template:Clone()
		for _, tag in part:GetTags() do
			part:RemoveTag(tag)
		end
		for attribute in part:GetAttributes() do
			part:SetAttribute(attribute, nil)
		end
		rescaleLook(part, template.Size, size)
	else
		local created = Instance.new("Part")
		addLook(created, size)
		part = created
	end
	part.Name = name
	part.Size = size
	part.CFrame = frame
	configureInvisible(part)
	part.Massless = false
	CollectionService:AddTag(part, CONFIG.Tags.Panel)
	markBuilt(part, teamId)
	return part
end

function Build.newZone(name: string, frame: CFrame, size: Vector3, teamId: number): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Transparency = 1
	configureInvisible(part)
	CollectionService:AddTag(part, CONFIG.Tags.Zone)
	markBuilt(part, teamId)
	return part
end

local function teamFolder(root: Instance, teamId: number): Folder
	local name = tostring(teamId)
	local existing = root:FindFirstChild(name)
	if existing ~= nil and existing:IsA("Folder") then
		existing:SetAttribute(CONFIG.Attributes.TeamId, teamId)
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = name
	created:SetAttribute(CONFIG.Attributes.TeamId, teamId)
	created.Parent = root
	return created
end

export type Options = { Replace: boolean? }
export type Result = { MapId: string, Panels: number, Zones: number, Tagged: number, Removed: number }

--[[
	Installs `plan` (default Build.Plans[map.Name]) into `map`: its TeamForcefields.<team> folders, the panels and
	zones of both teams. A team folder that already holds built parts is left alone unless options.Replace. The
	user's own parts are never removed; with plan.TagExisting they get the panel tag and their TeamId.
]]
function Build.Install(map: Model, plan: Plan?, options: Options?): Result
	local chosen = plan or (Build.Plans :: any)[map.Name]
	if chosen == nil then
		error("BaseForcefields.Install: no plan for " .. map.Name, 2)
	end
	local opts: Options = options or {}
	local result: Result = { MapId = map.Name, Panels = 0, Zones = 0, Tagged = 0, Removed = 0 }
	local root = map:FindFirstChild(CONFIG.FolderName)
	if root == nil then
		local created = Instance.new("Folder")
		created.Name = CONFIG.FolderName
		created.Parent = map
		root = created
	end
	local fields = root :: Instance
	local template = Build.template()
	for _, teamId in { 1, 2 } do
		local folder = teamFolder(fields, teamId)
		local built: { BasePart } = {}
		for _, descendant in folder:GetDescendants() do
			if descendant:IsA("BasePart") and descendant:GetAttribute(BUILT_BY) == BUILDER then
				table.insert(built, descendant)
			end
		end
		if #built > 0 and not opts.Replace then
			continue
		end
		for _, part in built do
			part:Destroy()
			result.Removed += 1
		end
		if chosen.TagExisting then
			for _, descendant in folder:GetDescendants() do
				if descendant:IsA("BasePart") and descendant:GetAttribute(BUILT_BY) == nil then
					if not descendant:HasTag(CONFIG.Tags.Zone) and not descendant:HasTag(CONFIG.Tags.Panel) then
						CollectionService:AddTag(descendant, CONFIG.Tags.Panel)
						result.Tagged += 1
					end
					if descendant:GetAttribute(CONFIG.Attributes.TeamId) == nil then
						descendant:SetAttribute(CONFIG.Attributes.TeamId, teamId)
					end
				end
			end
		end
		local function place(entry: Box, isZone: boolean)
			local frame, size = Build.panelFrame(entry.Min, entry.Max)
			if isZone then
				frame = CFrame.new((entry.Min + entry.Max) / 2)
				size = entry.Max - entry.Min
			end
			if teamId == 2 then
				frame = Build.rotate180(frame, chosen.Center)
			end
			local part = if isZone
				then Build.newZone(entry.Name, frame, size, teamId)
				else Build.newPanel(entry.Name, frame, size, teamId, template)
			part.Parent = folder
			if isZone then
				result.Zones += 1
			else
				result.Panels += 1
			end
		end
		for _, entry in chosen.Panels do
			place(entry, false)
		end
		for _, entry in chosen.Zones do
			place(entry, true)
		end
	end
	return result
end

-- Install into ServerStorage.Maps.<mapId>.
function Build.Run(mapId: string, options: Options?): Result
	local maps = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	local map = if maps ~= nil then maps:FindFirstChild(mapId) else nil
	if map == nil or not map:IsA("Model") then
		error("BaseForcefields.Run: no map " .. mapId, 2)
	end
	return Build.Install(map, nil, options)
end

return Build
