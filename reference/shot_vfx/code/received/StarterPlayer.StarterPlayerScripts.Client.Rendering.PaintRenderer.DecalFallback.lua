--!strict
--[[
	DecalFallback — visual paint without EditableImage.

	Published experiences can only create EditableImages when the owner has enabled the mesh/image APIs (and the
	device memory budget allows it). When that fails, ink is drawn with a fixed pool of thin, invisible,
	non-colliding, non-queryable plates lying on the painted face, each showing a tinted disc Decal
	(rbxasset://textures/whiteCircle.png ships with every client). A splat becomes a body disc plus a couple of
	seeded lobes; each plate is clipped to its face rectangle by shrinking the plate and cropping the image with
	Decal.UVScale / UVOffset, so ink never overhangs an edge. The pool is recycled oldest-first and newer plates
	sit marginally higher, so the newest ink is on top. Nothing is created per splat once the pool is full.

	Owner: Chat 05 (private helper of PaintRenderer).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)
local SplatShape = require(script.Parent.SplatShape)

local FALLBACK = PaintVisualConfig.Fallback

export type StampInfo = {
	Frame: CFrame, -- face frame (RightVector = +U, UpVector = +V, -LookVector = normal)
	SizeU: number,
	SizeV: number,
	Lu: number, -- footprint centre in face space (studs)
	Lv: number,
	Footprint: number, -- r (studs)
	Seed: number, -- s in [0, 1)
	StretchU: number,
	StretchV: number,
	Stretch: number,
	Color: Color3,
}

type Plate = {
	Part: Part,
	Decal: Decal,
}

export type DecalFallback = {
	ApplyStamp: (self: DecalFallback, info: StampInfo) -> number,
	Reset: (self: DecalFallback) -> (),
	Destroy: (self: DecalFallback) -> (),
	PlateCount: (self: DecalFallback) -> number,
	StampsDrawn: number,
	_folder: Folder?,
	_parent: Instance,
	_plates: { Plate },
	_next: number,
	_layer: number,
}

local DecalFallback = {}
DecalFallback.__index = DecalFallback

function DecalFallback.new(parent: Instance?): DecalFallback
	local self = setmetatable({
		StampsDrawn = 0,
		_folder = nil,
		_parent = parent or Workspace,
		_plates = {},
		_next = 1,
		_layer = 0,
	}, DecalFallback)
	return (self :: any) :: DecalFallback
end

local function folderOf(self: DecalFallback): Folder
	local folder = self._folder
	if folder == nil or folder.Parent == nil then
		local created = Instance.new("Folder")
		created.Name = "InkPaintFallback"
		created.Parent = self._parent
		self._folder = created
		return created
	end
	return folder
end

local function newPlate(folder: Folder): Plate
	local part = Instance.new("Part")
	part.Name = "InkPlate"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Material = Enum.Material.SmoothPlastic
	part.Size = Vector3.new(1, 1, FALLBACK.PlateThickness)
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Back -- the plate's +Z side faces away from the surface
	decal.ColorMapContent = Content.fromUri(FALLBACK.Image)
	decal.Parent = part
	part.Parent = folder
	return { Part = part, Decal = decal }
end

local function nextPlate(self: DecalFallback): Plate
	local folder = folderOf(self)
	local plates = self._plates
	if #plates < FALLBACK.PoolSize then
		local plate = newPlate(folder)
		table.insert(plates, plate)
		return plate
	end
	local index = self._next
	local plate = plates[index]
	self._next = index % #plates + 1
	if plate.Part.Parent == nil then
		-- the plate was destroyed from outside (e.g. the map was unloaded); replace it
		plate = newPlate(folder)
		plates[index] = plate
	end
	return plate
end

-- One clipped disc of radius `radius` at face point (cu, cv). Returns true if a plate was placed.
local function placeDisc(self: DecalFallback, info: StampInfo, cu: number, cv: number, radius: number): boolean
	if radius <= 0.05 then
		return false
	end
	local half = radius / FALLBACK.ImageFill
	local u0 = math.max(0, cu - half)
	local u1 = math.min(info.SizeU, cu + half)
	local v0 = math.max(0, cv - half)
	local v1 = math.min(info.SizeV, cv + half)
	if u1 - u0 < 0.02 or v1 - v0 < 0.02 then
		return false
	end
	local plate = nextPlate(self)
	self._layer = (self._layer + 1) % FALLBACK.PlateLiftLayers
	local lift = FALLBACK.PlateLift + self._layer * FALLBACK.PlateLiftStep + FALLBACK.PlateThickness / 2
	local part = plate.Part
	part.Size = Vector3.new(u1 - u0, v1 - v0, FALLBACK.PlateThickness)
	part.CFrame = info.Frame * CFrame.new((u0 + u1) / 2, (v0 + v1) / 2, lift)
	local decal = plate.Decal
	decal.Color3 = info.Color
	decal.UVScale = Vector2.new((u1 - u0) / (2 * half), (v1 - v0) / (2 * half))
	decal.UVOffset = Vector2.new((u0 - (cu - half)) / (2 * half), ((cv + half) - v1) / (2 * half))
	return true
end

--[[
	Draws one splat on one face: a body disc (shifted forward when stretched) and seeded lobes on the wobble's
	"finger" directions. Returns the number of plates used.
]]
function DecalFallback.ApplyStamp(self: DecalFallback, info: StampInfo): number
	local r = info.Footprint
	local s = info.Seed
	local used = 0
	local forward = r * info.Stretch * 0.35
	local cu = info.Lu + info.StretchU * forward
	local cv = info.Lv + info.StretchV * forward
	if placeDisc(self, info, cu, cv, r * 0.92) then
		used += 1
	end
	for k = 1, FALLBACK.Lobes do
		local angle = if k == 1 then s * 37.7 else s * 53.3 + 2.1
		if info.Stretch > 0 and k == 1 then
			angle = math.atan2(info.StretchV, info.StretchU)
		end
		local distance = r * (0.55 + 0.25 * info.Stretch)
		local lobe = r * (0.42 + 0.1 * SplatShape.hash(s * 9.1 + k))
		if placeDisc(self, info, info.Lu + math.cos(angle) * distance, info.Lv + math.sin(angle) * distance, lobe) then
			used += 1
		end
	end
	self.StampsDrawn += 1
	return used
end

function DecalFallback.PlateCount(self: DecalFallback): number
	return #self._plates
end

-- Removes all ink (the pool is rebuilt lazily).
function DecalFallback.Reset(self: DecalFallback)
	local folder = self._folder
	if folder then
		folder:Destroy()
	end
	self._folder = nil
	table.clear(self._plates)
	self._next = 1
	self._layer = 0
end

function DecalFallback.Destroy(self: DecalFallback)
	self:Reset()
end

return DecalFallback
