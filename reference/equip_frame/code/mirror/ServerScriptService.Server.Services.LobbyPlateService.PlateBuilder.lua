--!strict
--[[
	PlateBuilder — the lobby plate's parts (LobbyPlateService; config: Shared/Config/LobbyPlateConfig). Builds the
	Model unparented, so a spec can measure it without touching the Workspace.

	Layout (plate space: the origin is the centre of the floor top, +Y up; walkers spawn facing -Z):
	  Base   the round floor, its glowing ink rim, the low curb around the edge (everything a walker stands on or the
	         camera stops at)
	  Walls  invisible, on the curb: nobody walks or gets flung off the plate (they block the walker only)
	  Props  a three-step stair (+X), a ramp up to a ledge (-X) and two pillars framing the view toward the arenas (-Z):
	         things to run up and jump off
	  Decor  no collision, no queries: the stepped underside, the spawn pad and its ring, paint splats in the lobby
	         plates' orange / lime / purple, ink strips on the prop tops
	Every part is anchored. Base, Walls and Props are in the Plate collision group (the walkers' only collider).
	Owner: lobby plate (2026-10-12).
]]

local LobbyPlateConfig = require(game:GetService("ReplicatedStorage").Shared.Config.LobbyPlateConfig)

type Config = LobbyPlateConfig.LobbyPlateConfig

local PlateBuilder = {}

PlateBuilder.Folders = table.freeze({ Base = "Base", Walls = "Walls", Props = "Props", Decor = "Decor" })

local VERTICAL = CFrame.Angles(0, 0, math.rad(90)) -- a Cylinder's axis is its X: turned upright
local SPLAT_SEED = 20261012

local PROP_COLOR = Color3.fromRGB(72, 64, 106)
local PROP_DARK = Color3.fromRGB(56, 50, 84)
local PAD_COLOR = Color3.fromRGB(50, 45, 74)

-- A part of the plate. `solid` parts collide (Plate group) and can be hit by rays; the others are decoration.
local function part(parent: Instance, name: string, shape: Enum.PartType?, size: Vector3, cframe: CFrame, color: Color3, solid: boolean, config: Config): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape ~= nil then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.CastShadow = solid
	p.CollisionGroup = if solid then config.CollisionGroups.Plate else "Default"
	p.Parent = parent
	return p
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- An upright disc (a flat cylinder) whose TOP is at height `top` above the plate origin.
local function disc(parent: Instance, name: string, origin: CFrame, x: number, z: number, top: number, thickness: number, diameter: number, color: Color3, solid: boolean, config: Config): Part
	local cframe = origin * CFrame.new(x, top - thickness / 2, z) * VERTICAL
	return part(parent, name, Enum.PartType.Cylinder, Vector3.new(thickness, diameter, diameter), cframe, color, solid, config)
end

-- The edge pieces: `count` straight pieces of `size` (X along the edge) whose middle sits `radius` from the centre.
local function ring(parent: Instance, name: string, origin: CFrame, count: number, radius: number, size: Vector3, centreY: number, color: Color3, config: Config): { Part }
	local pieces: { Part } = {}
	for index = 1, count do
		local angle = (index - 0.5) * 2 * math.pi / count
		local cframe = origin * CFrame.Angles(0, angle, 0) * CFrame.new(0, centreY, -radius)
		table.insert(pieces, part(parent, name .. index, nil, size, cframe, color, true, config))
	end
	return pieces
end

-- Length of one edge piece so `count` of them close the circle at `radius` (with a little overlap).
function PlateBuilder.pieceLength(radius: number, count: number): number
	return 2 * radius * math.tan(math.pi / count) + 0.3
end

-- The splat clusters' spots (plate space x, z, diameter, ink index): seeded, so every server builds the same plate.
function PlateBuilder.splats(config: Config): { { X: number, Z: number, Size: number, Ink: number } }
	local rng = Random.new(SPLAT_SEED)
	local spots: { { X: number, Z: number, Size: number, Ink: number } } = {}
	local count = 14
	for index = 1, count do
		local angle = (index - 1) / count * 2 * math.pi + rng:NextNumber(-0.18, 0.18)
		local distance = rng:NextNumber(config.SpawnRadius + 6, config.Radius - 9)
		local size = rng:NextNumber(4.5, 9.5)
		table.insert(spots, {
			X = math.cos(angle) * distance,
			Z = math.sin(angle) * distance,
			Size = size,
			Ink = (index - 1) % #config.Colors.Inks + 1,
		})
	end
	return spots
end

function PlateBuilder.build(config: Config): Model
	local model = Instance.new("Model")
	model.Name = config.FolderName
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local origin = CFrame.new(config.Origin)
	local radius = config.Radius
	local colors = config.Colors
	local base = folder(model, PlateBuilder.Folders.Base)
	local walls = folder(model, PlateBuilder.Folders.Walls)
	local props = folder(model, PlateBuilder.Folders.Props)
	local decor = folder(model, PlateBuilder.Folders.Decor)

	-- the floor, its ink rim (a band just under the top, a little wider) and the stepped underside
	local floor = disc(base, "Floor", origin, 0, 0, 0, config.FloorThickness, radius * 2, colors.Floor, true, config)
	model.PrimaryPart = floor
	local rim = disc(decor, "InkRim", origin, 0, 0, -0.9, 1.3, radius * 2 + 1.4, colors.Rim, false, config)
	rim.Material = Enum.Material.Neon
	local tierTop = -config.FloorThickness
	for index, tier in { { 6, radius * 2 - 6 }, { 6, radius * 2 - 24 }, { 5, radius * 2 - 46 }, { 4, radius * 2 - 66 } } do
		disc(decor, "Under" .. index, origin, 0, 0, tierTop, tier[1], tier[2], colors.Under, false, config)
		tierTop -= tier[1]
	end
	local glow = disc(decor, "UnderGlow", origin, 0, 0, tierTop + 0.6, 0.8, radius * 2 - 62, colors.Rim, false, config)
	glow.Material = Enum.Material.Neon

	-- the curb (visible, solid) and the invisible wall on it
	local count = config.Segments
	ring(base, "Curb", origin, count, radius - 0.7, Vector3.new(PlateBuilder.pieceLength(radius, count), config.CurbHeight, 1.4), config.CurbHeight / 2, colors.Curb, config)
	for _, wall in ring(walls, "Wall", origin, count, radius - 0.5, Vector3.new(PlateBuilder.pieceLength(radius, count), config.WallHeight, 1), config.WallHeight / 2, colors.Curb, config) do
		wall.Transparency = 1
		wall.CanQuery = false
		wall.CastShadow = false
	end

	-- the spawn pad and its lime ring (flat: no bumps underfoot)
	disc(decor, "SpawnRing", origin, 0, 0, 0.08, 0.08, config.SpawnRadius * 2 + 2.4, colors.Rim, false, config).Material = Enum.Material.Neon
	disc(decor, "SpawnPad", origin, 0, 0, 0.12, 0.1, config.SpawnRadius * 2 + 1.2, PAD_COLOR, false, config)

	-- paint splats: a blob and a few droplets around it, slightly staggered heights (no z-fighting)
	local rng = Random.new(SPLAT_SEED + 1)
	for index, spot in PlateBuilder.splats(config) do
		local ink = colors.Inks[spot.Ink]
		local top = 0.03 + index * 0.002
		disc(decor, "Splat" .. index, origin, spot.X, spot.Z, top, 0.04, spot.Size, ink, false, config)
		for drop = 1, rng:NextInteger(3, 5) do
			local angle = rng:NextNumber(0, 2 * math.pi)
			local away = spot.Size * rng:NextNumber(0.55, 0.95)
			local size = spot.Size * rng:NextNumber(0.12, 0.28)
			disc(decor, "Splat" .. index .. "Drop" .. drop, origin, spot.X + math.cos(angle) * away, spot.Z + math.sin(angle) * away, top, 0.04, size, ink, false, config)
		end
	end

	-- props: the stair (+X), each step topped with an ink strip
	local inks = colors.Inks
	for step = 1, 3 do
		local height = 2.5 * step
		local z = -10 + (step - 1) * 8
		part(props, "Step" .. step, nil, Vector3.new(8, height, 8), origin * CFrame.new(27, height / 2, z), PROP_COLOR, true, config)
		part(decor, "StepInk" .. step, nil, Vector3.new(8.2, 0.12, 2), origin * CFrame.new(27, height + 0.06, z + 3), inks[step], false, config)
	end
	-- the ramp (-X) up to a ledge. A WedgePart's slope rises toward its own +Z (measured: 9 x 5 x 14, the top is
	-- -2.14 / 0 / +2.14 at z = -6 / 0 / +6); turned half round, it rises toward -Z, where the ledge continues it
	local ramp = Instance.new("WedgePart")
	ramp.Name = "Ramp"
	ramp.Size = Vector3.new(9, 5, 14)
	ramp.CFrame = origin * CFrame.new(-27, 2.5, 7) * CFrame.Angles(0, math.pi, 0)
	ramp.Color = PROP_DARK
	ramp.Material = Enum.Material.SmoothPlastic
	ramp.Anchored = true
	ramp.CanTouch = false
	ramp.CollisionGroup = config.CollisionGroups.Plate
	ramp.Parent = props
	part(props, "Ledge", nil, Vector3.new(9, 5, 10), origin * CFrame.new(-27, 2.5, -5), PROP_COLOR, true, config)
	part(decor, "LedgeInk", nil, Vector3.new(9.2, 0.12, 2.2), origin * CFrame.new(-27, 5.06, -8.5), inks[3], false, config)
	-- the pillars (-Z), each with two ink bands
	for side = -1, 1, 2 do
		local x = side * 13
		local pillar = disc(props, if side < 0 then "PillarL" else "PillarR", origin, x, -35, 12, 12, 4.5, PROP_COLOR, true, config)
		pillar.CastShadow = true
		for band = 1, 2 do
			local bandPart = disc(decor, pillar.Name .. "Band" .. band, origin, x, -35, 3 + band * 4, 0.8, 4.8, inks[if side < 0 then 1 else 2], false, config)
			bandPart.Material = Enum.Material.Neon
		end
		disc(props, pillar.Name .. "Cap", origin, x, -35, 12.6, 0.6, 5.6, PROP_DARK, true, config)
	end

	return model
end

return PlateBuilder
