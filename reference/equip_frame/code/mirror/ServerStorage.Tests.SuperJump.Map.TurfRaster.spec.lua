--!strict
--[[
	SuperJump/Map/TurfRaster — the tactical map's turf image built from a real TurfGrid (the same
	shared class as the client replica) over an in-memory map (never parented to the DataModel):
	floor cells map to their owner-buffer index, painted cells show the owner's colour and unpainted
	ones the base, geometry tops without paint surfaces show as blocks, the map edge is a darker rim,
	raised floors are lighter, no geometry is translucent sea, and the run views cover the image.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Folder = StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController
local MapProjection = require(Folder.MapProjection) :: any
local TurfRaster = require(Folder.TurfRaster) :: any

local RED = Color3.fromRGB(230, 40, 60)
local BLUE = Color3.fromRGB(40, 90, 230)

local function part(parent: Instance, name: string, size: Vector3, position: Vector3, faces: string?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = CFrame.new(position)
	p.Anchored = true
	p.Color = Color3.fromRGB(206, 209, 216)
	if faces ~= nil then
		p:SetAttribute(Keys.PaintAttributes.PaintFaces, faces)
		CollectionService:AddTag(p, Keys.Tags.PaintSurface)
	end
	p.Parent = parent
	return p
end

local function luminance(value: number): number
	local color, _ = TurfRaster.unpack(value)
	return color.R + color.G + color.B
end

return function(t: TestKit.Context)
	-- 40 x 60 floor (top y = 0), a raised 12 x 12 platform (top y = 4), an unpainted pillar block
	local model = Instance.new("Model")
	model.Name = "RasterFixture"
	local floor = part(model, "Floor", Vector3.new(40, 4, 60), Vector3.new(0, -2, 0), "Top")
	local platform = part(model, "Platform", Vector3.new(12, 4, 12), Vector3.new(-10, 2, -15), "Top")
	local pillar = part(model, "Pillar", Vector3.new(6, 10, 6), Vector3.new(10, 5, 15), nil)
	local grid = TurfGrid.new()
	grid:RegisterMap(model)
	local bounds = { MinX = -24, MaxX = 24, MinZ = -32, MaxZ = 32 }
	local projection = MapProjection.new(bounds, Vector3.zAxis, 1)

	local function newRaster(): any
		local raster = TurfRaster.new({
			Grid = grid,
			Projection = projection,
			GeometryParts = { floor, platform, pillar },
			OwnerColor = function(owner: number): Color3?
				return if owner == 1 then RED elseif owner == 2 then BLUE else nil
			end,
			UseEditableImage = false,
		})
		TurfRaster.buildNow(raster)
		return raster
	end

	local function pixelOf(world: Vector3): (number, number)
		local px, py = MapProjection.worldToPixel(projection, world)
		return math.floor(px), math.floor(py)
	end

	t.afterEach(function()
		grid:ResetOwners()
	end)

	t.it("builds the layout: floor pixels carry the owner-buffer index of the cell under them", function()
		local raster = newRaster()
		t.expect(raster.Stats.Built).toBe(true)
		t.expect(raster.Stats.Mode).toBe("Runs")
		t.expect(raster.Stats.Width).toBe(48)
		t.expect(raster.Stats.Height).toBe(64)
		t.expect(raster.Stats.FloorPixels).toBeGreaterThan(40 * 60 - 100)
		t.expect(raster.Stats.GeometryPixels).toBeGreaterThan(30) -- the pillar top (6 x 6)
		-- a floor pixel maps to the same cell as TurfGrid's own lookup
		local world = Vector3.new(3.5, 0, -7.5)
		local px, py = pixelOf(world)
		local index = raster:GetCellIndex(px, py)
		t.expect(index >= 0).toBe(true)
		local surfaceId = (grid:GetPartSurfaces(floor) :: { number })[1]
		local i, j = grid:WorldToCell(surfaceId, world)
		local base = 0
		for id = 1, surfaceId - 1 do
			local cells = grid:GetSurfaceCellCounts(id)
			base += cells
		end
		local surface = grid:GetSurface(surfaceId)
		t.expect(surface).never.toBeNil()
		t.expect(index).toBe(base + j * (surface :: any).CellsU + i)
		-- the pillar has no paint surface: a geometry block, no cell
		local qx, qy = pixelOf(Vector3.new(10, 0, 15))
		t.expect(raster:GetCellIndex(qx, qy)).toBe(-1)
		local _, pillarAlpha = TurfRaster.unpack(raster:GetPixel(qx, qy))
		t.expect(pillarAlpha).toBe(255)
		-- outside every part: translucent sea
		local _, seaAlpha = TurfRaster.unpack(raster:GetPixel(0, 0))
		t.expect(seaAlpha).toBeLessThan(255)
		raster:Destroy()
	end)

	t.it("paints owner colours from the grid and keeps the base elsewhere", function()
		local raster = newRaster()
		local center = Vector3.new(-2, 0, 20)
		local record = PaintCodec.QuantizeSpec({ Position = center + Vector3.new(0, 0.5, 0), Radius = 5, Normal = Vector3.yAxis }, 1, 4242, 1, 1700000000)
		grid:ApplyRecord(record)
		local enemy = PaintCodec.QuantizeSpec({ Position = Vector3.new(8, 0.5, -24), Radius = 4, Normal = Vector3.yAxis }, 2, 777, 2, 1700000001)
		grid:ApplyRecord(enemy)
		raster:RequestRefresh()
		local before = raster.Stats.Refreshes
		-- refreshes are at most every InkRefreshInterval (buildNow just did one): let it pass
		local resume = os.clock() + PlayerConfig.SuperJump.Map.InkRefreshInterval + 0.02
		while os.clock() < resume do
			-- spin (Edit-mode specs run synchronously)
		end
		for _ = 1, 20 do
			raster:Step()
			if raster.Stats.Refreshes > before then
				break
			end
		end
		t.expect(raster.Stats.Refreshes).toBe(before + 1)
		t.expect(raster.Stats.PaintedPixels).toBeGreaterThan(40)
		local px, py = pixelOf(center)
		local red, _ = TurfRaster.unpack(raster:GetPixel(px, py))
		t.expect(red.R).toBeGreaterThan(red.B + 0.3)
		local ex, ey = pixelOf(Vector3.new(8, 0, -24))
		local blue, _ = TurfRaster.unpack(raster:GetPixel(ex, ey))
		t.expect(blue.B).toBeGreaterThan(blue.R + 0.3)
		local nx, ny = pixelOf(Vector3.new(-15, 0, 5))
		local plain, _ = TurfRaster.unpack(raster:GetPixel(nx, ny))
		t.expect(math.abs(plain.R - plain.B)).toBeLessThan(0.2) -- unpainted: greyish paper
		raster:Destroy()
	end)

	t.it("shades raised floors lighter and draws a darker rim along drops and the map edge", function()
		local raster = newRaster()
		local fx, fy = pixelOf(Vector3.new(4, 0, -4))
		local tx, ty = pixelOf(Vector3.new(-10, 4, -15))
		t.expect(luminance(raster:GetPixel(tx, ty))).toBeGreaterThan(luminance(raster:GetPixel(fx, fy)))
		-- the floor's west edge (x = -20) sits next to sea
		local ex, ey = pixelOf(Vector3.new(-19.5, 0, 0))
		local ix, iy = pixelOf(Vector3.new(-17.5, 0, 0))
		t.expect(luminance(raster:GetPixel(ex, ey))).toBeLessThan(luminance(raster:GetPixel(ix, iy)))
		raster:Destroy()
	end)

	t.it("covers the image with horizontal runs of equal colour in the fallback views", function()
		local raster = newRaster()
		local view = raster:CreateView("Spec")
		t.expect(view:IsA("Frame")).toBe(true)
		local runs = raster.Stats.Runs.Spec
		t.expect(runs).toBeGreaterThan(0)
		local visible, covered = 0, 0
		for _, child in view:GetChildren() do
			if child:IsA("Frame") and child.Visible then
				visible += 1
				covered += child.Size.X.Scale * child.Size.Y.Scale
			end
		end
		t.expect(visible).toBe(runs)
		t.expect(covered).toBeCloseTo(1, 1e-3) -- every sample row is fully covered once
		raster:SetViewActive("Spec", false)
		raster:Destroy()
		t.expect(view.Parent).toBeNil()
	end)
end
