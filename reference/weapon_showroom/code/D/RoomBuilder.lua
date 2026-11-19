--!strict
--[[
	D_RoomBuilder — builds the weapon showroom's room model (weapon showroom, 2026-10-08; PLAN.md §4, stream D).
	Run from Studio's command bar / execute_luau (Edit mode):
		local Builder = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8831/D_RoomBuilder.lua", true))()
		Builder.install()                       -- (re)builds ReplicatedStorage.Showroom { Room, Splats }
		Builder.buildRoom(parent) -> Model      -- just the Room model, under `parent` (previews)

	Room space: the floor's top at y = 0, the room looks down -Z (the back wall), studs; grid cell = 4 studs.
	The client (LobbyController.Showroom.Scene) clones Room far away on open and destroys it on close.
	  * Walls / floor / ceiling: dark slate, a white grid Texture on every inner face (one 256 px tile, 4 studs);
	    a front wall closes the box behind the camera (the Front view looks back that way).
	  * BackWall: the light grey lightbox. SurfaceGui "Logo" (the INKWAVE word in FredokaOne, no logo image exists in
	    the place, over a white radial glow) and SurfaceGui "Splats" (test-fire ink splats, filled at run time), plus
	    a weak SurfaceLight. Its Front face (local -Z) faces the room: the part is turned 180 degrees about Y.
	  * Every wall is CanCollide + CanQuery (test-fire rounds stop on them: ProjectileRenderer's WorldQuery respects
	    CanCollide), never CanTouch. Nothing casts shadows.
	  * Anchor (invisible, the PrimaryPart at the room origin) holds the attachments CharacterPoint, ShoulderCam,
	    FrontCam, ItemPoint (LookAt attributes in room space).
	  * KeyLight: an invisible part with a SpotLight on the character (the preset switches the sun off).
	  * StudioSky: a uniform grey Sky that Scene puts in Lighting while the room is open (the lobby's sky parked):
	    floors and metals reflect a neutral studio grey instead of the lobby's blue sky (EnvironmentSpecularScale
	    stays as it is, so metal skins still shine).
	  * Room attributes hold the lighting preset (Scene reads them; tune them in Studio without code).
	Splats: ImageLabel templates Splat1-5 (the InkSplatterScreen's white splat art, tinted at run time).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Builder = {}

Builder.GridTexture = "rbxassetid://124838445700230" -- 256 px, transparent, a 10 px white line on its top and left edges
Builder.GlowImage = "rbxassetid://105424714755655" -- 256 px white radial glow
Builder.SkyImage = "rbxassetid://103790697582013" -- 64 px uniform studio grey (128, 130, 136), every sky face
Builder.SplatImages = {
	"rbxassetid://100490368720940",
	"rbxassetid://99892032649095",
	"rbxassetid://89322531316842",
	"rbxassetid://109015510302567",
	"rbxassetid://86700261523352",
}

local CELL = 4
local WIDTH = 40 -- x: -20 .. 20 (inner)
local HEIGHT = 24 -- y: 0 .. 24 (inner)
local BACK_Z = -46 -- the back wall's front face
local FRONT_Z = 14 -- the front wall's inner face (14 studs behind the shoulder camera)
local LENGTH = FRONT_Z - BACK_Z -- 60 studs: 15 cells, so the grid meets both end walls on a line
local MID_Z = (FRONT_Z + BACK_Z) / 2

-- Albedo colours, tuned by eye in an Edit-mode capture under the preset below (ambient-only light: the plan's
-- on-screen colours need brighter albedos): near walls render ~(41, 42, 55), the back wall ~60 % grey.
local SLATE = Color3.fromRGB(68, 70, 90)
local FLOOR = Color3.fromRGB(66, 69, 80)
local CEILING = Color3.fromRGB(42, 45, 58)
local LIGHTBOX = Color3.fromRGB(196, 202, 210)
local LOGO = Color3.fromRGB(90, 95, 105) -- SurfaceGui, LightInfluence 0: shown as authored (fog still applies)
local PIXELS_PER_STUD = 20

Builder.Layout = table.freeze({
	CharacterPoint = Vector3.new(0, 0, -8),
	-- (lead, 2026-10-08, after the first playtest) the match camera's place: boom 18, pivot 7.4 + lift 0.6,
	-- pitch -5.7 deg -> 18 back and 9.8 up from the feet; a little right so the gun shows. It looks at the
	-- character's chest so the character clears the HUD's bottom row. The default aim is AimAt, not this look.
	ShoulderCam = Vector3.new(1.6, 9.8, 9.9),
	ShoulderLook = Vector3.new(0, 4, -8),
	AimAt = Vector3.new(0, 5, -46),
	FrontCam = Vector3.new(-5, 5, -16),
	FrontLook = Vector3.new(0, 3.2, -8),
	ItemPoint = Vector3.new(0, 6, -22),
	KeyLight = Vector3.new(7, 13, 3), -- a studio key light on the character (the preset turns the sun off)
	KeyLook = Vector3.new(0, 3, -8),
})

-- The lighting preset (PLAN §4, tuned by eye 2026-10-08: FogStart 8 / FogEnd 120 washed the whole room out, the
-- sun lit the walls unevenly): Scene applies these under the dark cover and restores the lobby's on close.
Builder.Lighting = table.freeze({
	FogColor = Color3.fromRGB(170, 175, 182),
	FogStart = 20,
	FogEnd = 200,
	Ambient = Color3.fromRGB(135, 135, 145),
	OutdoorAmbient = Color3.fromRGB(135, 135, 145),
	Brightness = 0, -- no sun: the room is lit by the ambient, the key light and the back wall's glow
	GlobalShadows = false,
	EnvironmentDiffuseScale = 0,
	ExposureCompensation = 0,
})

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, solid: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function grid(target: BasePart, face: Enum.NormalId)
	local texture = Instance.new("Texture")
	texture.Name = "Grid"
	texture.Texture = Builder.GridTexture
	texture.Face = face
	texture.StudsPerTileU = CELL
	texture.StudsPerTileV = CELL
	texture.Color3 = Color3.new(1, 1, 1)
	texture.Transparency = 0.1
	texture.ZIndex = 1
	texture.Parent = target
end

local function attachment(anchor: BasePart, name: string, position: Vector3, look: Vector3?): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	if look ~= nil then
		a.CFrame = CFrame.lookAt(position, look)
		a:SetAttribute("LookAt", look)
	else
		a.CFrame = CFrame.new(position)
	end
	a.Parent = anchor
	return a
end

local function backWallGuis(wall: BasePart)
	local logoGui = Instance.new("SurfaceGui")
	logoGui.Name = "Logo"
	logoGui.Face = Enum.NormalId.Front
	logoGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	logoGui.PixelsPerStud = PIXELS_PER_STUD
	logoGui.LightInfluence = 0
	logoGui.ZOffset = 0
	logoGui.ResetOnSpawn = false
	logoGui.ClipsDescendants = true
	logoGui.Parent = wall

	local glow = Instance.new("ImageLabel")
	glow.Name = "Glow"
	glow.Image = Builder.GlowImage
	glow.ImageColor3 = Color3.new(1, 1, 1)
	glow.ImageTransparency = 0.7
	glow.BackgroundTransparency = 1
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(1.05, 1.5)
	glow.ZIndex = 1
	glow.Parent = logoGui

	local logo = Instance.new("TextLabel")
	logo.Name = "Logo"
	logo.Text = "INKWAVE"
	logo.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	logo.TextColor3 = LOGO
	logo.TextSize = 100
	logo.TextScaled = false
	logo.BackgroundTransparency = 1
	logo.AnchorPoint = Vector2.new(0.5, 0.5)
	logo.Position = UDim2.fromScale(0.5, 0.5)
	logo.Size = UDim2.fromScale(0.55, 0.3)
	logo.ZIndex = 2
	logo.Parent = logoGui
	-- 55 % of the wall's width: FredokaOne at 100 px is ~400 px wide for "INKWAVE"; the UIScale makes up the rest
	local scale = Instance.new("UIScale")
	scale.Name = "Fit"
	scale.Scale = 1.14 -- 386 px of text at TextSize 100 -> 440 px (55 % of the 800 px wall)
	scale.Parent = logo

	local splats = Instance.new("SurfaceGui")
	splats.Name = "Splats"
	splats.Face = Enum.NormalId.Front
	splats.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	splats.PixelsPerStud = PIXELS_PER_STUD
	splats.LightInfluence = 0.35
	splats.ZOffset = 1
	splats.ResetOnSpawn = false
	splats.ClipsDescendants = true
	splats.Parent = wall

	local light = Instance.new("SurfaceLight")
	light.Name = "Glow"
	light.Face = Enum.NormalId.Front
	light.Brightness = 0.6
	light.Range = 40
	light.Angle = 120
	light.Color = Color3.new(1, 1, 1)
	light.Shadows = false
	light.Parent = wall
end

-- Builds the Room model under `parent` (not parented to it until complete).
function Builder.buildRoom(parent: Instance): Model
	local room = Instance.new("Model")
	room.Name = "Room"

	local anchor = part(room, "Anchor", Vector3.new(1, 1, 1), CFrame.identity, Color3.new(1, 1, 1), false)
	anchor.Transparency = 1
	room.PrimaryPart = anchor
	local layout = Builder.Layout
	attachment(anchor, "CharacterPoint", layout.CharacterPoint, nil)
	;(anchor:FindFirstChild("CharacterPoint") :: Attachment):SetAttribute("AimAt", layout.AimAt)
	attachment(anchor, "ShoulderCam", layout.ShoulderCam, layout.ShoulderLook)
	attachment(anchor, "FrontCam", layout.FrontCam, layout.FrontLook)
	attachment(anchor, "ItemPoint", layout.ItemPoint, nil)

	local back = part(
		room,
		"BackWall",
		Vector3.new(WIDTH, HEIGHT, 1),
		CFrame.new(0, HEIGHT / 2, BACK_Z - 0.5) * CFrame.Angles(0, math.pi, 0),
		LIGHTBOX,
		true
	)
	grid(back, Enum.NormalId.Front)
	backWallGuis(back)

	local left = part(room, "LeftWall", Vector3.new(1, HEIGHT, LENGTH), CFrame.new(-WIDTH / 2 - 0.5, HEIGHT / 2, MID_Z), SLATE, true)
	grid(left, Enum.NormalId.Right)
	local right = part(room, "RightWall", Vector3.new(1, HEIGHT, LENGTH), CFrame.new(WIDTH / 2 + 0.5, HEIGHT / 2, MID_Z), SLATE, true)
	grid(right, Enum.NormalId.Left)
	local floor = part(room, "Floor", Vector3.new(WIDTH, 1, LENGTH), CFrame.new(0, -0.5, MID_Z), FLOOR, true)
	grid(floor, Enum.NormalId.Top)
	local ceiling = part(room, "Ceiling", Vector3.new(WIDTH, 1, LENGTH), CFrame.new(0, HEIGHT + 0.5, MID_Z), CEILING, true)
	grid(ceiling, Enum.NormalId.Bottom)
	local front = part(room, "FrontWall", Vector3.new(WIDTH, HEIGHT, 1), CFrame.new(0, HEIGHT / 2, FRONT_Z + 0.5), SLATE, true)
	grid(front, Enum.NormalId.Front)

	local key = part(room, "KeyLight", Vector3.new(0.2, 0.2, 0.2), CFrame.lookAt(layout.KeyLight, layout.KeyLook), Color3.new(1, 1, 1), false)
	key.Transparency = 1
	local spot = Instance.new("SpotLight")
	spot.Name = "Spot"
	spot.Face = Enum.NormalId.Front
	spot.Brightness = 1.3
	spot.Range = 32
	spot.Angle = 50
	spot.Shadows = false
	spot.Parent = key

	local sky = Instance.new("Sky")
	sky.Name = "StudioSky"
	sky.SkyboxBk = Builder.SkyImage
	sky.SkyboxDn = Builder.SkyImage
	sky.SkyboxFt = Builder.SkyImage
	sky.SkyboxLf = Builder.SkyImage
	sky.SkyboxRt = Builder.SkyImage
	sky.SkyboxUp = Builder.SkyImage
	sky.CelestialBodiesShown = false
	sky.StarCount = 0
	sky.Parent = room

	room.WorldPivot = CFrame.identity
	for key, value in Builder.Lighting do
		room:SetAttribute(key, value)
	end
	room:SetAttribute("CellSize", CELL)
	room:SetAttribute("PixelsPerStud", PIXELS_PER_STUD)
	room.Parent = parent
	return room
end

function Builder.buildSplats(parent: Instance): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Splats"
	for index, image in Builder.SplatImages do
		local label = Instance.new("ImageLabel")
		label.Name = "Splat" .. index
		label.Image = image
		label.ImageColor3 = Color3.new(1, 1, 1)
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Size = UDim2.fromOffset(80, 80)
		label.ScaleType = Enum.ScaleType.Stretch
		label.Parent = folder
	end
	folder.Parent = parent
	return folder
end

-- (Re)builds ReplicatedStorage.Showroom { Room, Splats }. Returns the folder.
function Builder.install(): Folder
	local old = ReplicatedStorage:FindFirstChild("Showroom")
	local folder = Instance.new("Folder")
	folder.Name = "Showroom"
	folder:SetAttribute("Owner", "weapon showroom stream D (2026-10-08): reference/weapon_showroom/code/D/RoomBuilder.lua")
	Builder.buildRoom(folder)
	Builder.buildSplats(folder)
	if old ~= nil then
		old:Destroy()
	end
	folder.Parent = ReplicatedStorage
	return folder
end

return Builder
