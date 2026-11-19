--!strict
-- Texture axes (measured Roblox face mapping), face -> texel transforms and page packing.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)

local rendering = StarterPlayer.StarterPlayerScripts.Client.Rendering.PaintRenderer
local AtlasLayout = require(rendering.AtlasLayout)

local function tagged(part: BasePart, faces: string?): BasePart
	CollectionService:AddTag(part, Keys.Tags.PaintSurface)
	if faces then
		part:SetAttribute(Keys.PaintAttributes.PaintFaces, faces)
	end
	return part
end

local function block(size: Vector3, cframe: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.Parent = parent
	tagged(part, nil)
	return part
end

local function placementFor(width: number, height: number, density: number): AtlasLayout.Placement
	return {
		Id = 1,
		Page = 1,
		X = 10,
		Y = 20,
		Width = math.ceil(width * density) + 8,
		Height = math.ceil(height * density) + 8,
		Density = density,
	}
end

return function(t: TestKit.Context)
	t.describe("texture axes", function()
		t.it("uses the measured, right-handed image axes for every block face", function()
			for face, axes in AtlasLayout.BLOCK_AXES do
				local normal = axes.Right:Cross(axes.Up)
				t.expect(normal).toBeCloseTo(Vector3.fromNormalId(face), 1e-9)
			end
		end)

		t.it("maps a rotated block's faces to their world rectangles", function()
			local part = Instance.new("Part")
			part.Size = Vector3.new(8, 6, 4)
			part.CFrame = CFrame.new(3, 5, -7) * CFrame.Angles(0, math.rad(90), 0)
			for _, face in Enum.NormalId:GetEnumItems() do
				local axes = AtlasLayout.textureAxes(part, face)
				t.expect(axes).never.toBeNil()
				if axes then
					local worldNormal = part.CFrame:VectorToWorldSpace(Vector3.fromNormalId(face))
					t.expect(axes.Normal).toBeCloseTo(worldNormal, 1e-6)
					-- the centre lies on the face plane, half the part's depth out
					local depth = (axes.Center - part.Position):Dot(worldNormal)
					local localSize = part.Size * Vector3.fromNormalId(face)
					t.expect(depth).toBeCloseTo(math.abs(localSize.X + localSize.Y + localSize.Z) / 2, 1e-6)
					t.expect(axes.Width * axes.Height).toBeGreaterThan(0)
				end
			end
			part:Destroy()
		end)

		t.it("puts a WedgePart's Top texture on the slope and maps its triangles like block faces", function()
			local wedge = Instance.new("WedgePart")
			wedge.Size = Vector3.new(12, 16, 32)
			local axes = AtlasLayout.textureAxes(wedge, Enum.NormalId.Top)
			t.expect(axes).never.toBeNil()
			if axes then
				t.expect(axes.Normal).toBeCloseTo(Vector3.new(0, 32, -16).Unit, 1e-6)
				t.expect(axes.Height).toBeCloseTo(math.sqrt(16 ^ 2 + 32 ^ 2), 1e-6)
				t.expect(axes.Width).toBeCloseTo(12, 1e-9)
			end
			-- measured in Studio: the Left/Right triangles use the block's Left/Right image axes over the Z x Y rectangle
			for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
				local triangle = AtlasLayout.textureAxes(wedge, face)
				t.expect(triangle).never.toBeNil()
				if triangle then
					t.expect(triangle.Right).toBeCloseTo(AtlasLayout.BLOCK_AXES[face].Right, 1e-9)
					t.expect(triangle.Up).toBeCloseTo(Vector3.yAxis, 1e-9)
					t.expect(triangle.Width).toBeCloseTo(32, 1e-9)
					t.expect(triangle.Height).toBeCloseTo(16, 1e-9)
					t.expect(triangle.Center).toBeCloseTo(Vector3.fromNormalId(face) * 6, 1e-6)
				end
			end
			t.expect(AtlasLayout.textureAxes(wedge, Enum.NormalId.Front)).toBeNil()
			t.expect(AtlasLayout.textureAxes(wedge, Enum.NormalId.Back)).never.toBeNil()
			wedge:Destroy()
		end)
	end)

	t.describe("face transform", function()
		t.it("maps face corners onto the padded rect and inverts exactly, for every face at many rotations", function()
			local folder = Instance.new("Folder")
			local rotations = {
				CFrame.new(),
				CFrame.Angles(0, math.rad(90), 0),
				CFrame.Angles(0, math.rad(180), 0),
				CFrame.Angles(0, math.rad(270), 0),
				CFrame.Angles(math.rad(90), 0, 0),
				CFrame.Angles(0, math.rad(90), math.rad(90)),
			}
			for index, rotation in rotations do
				block(Vector3.new(10, 6, 4), CFrame.new(index * 30, 10, 0) * rotation, folder)
			end
			local wedge = Instance.new("WedgePart")
			wedge.Size = Vector3.new(8, 8, 16)
			wedge.CFrame = CFrame.new(0, 4, 50) * CFrame.Angles(0, math.rad(180), 0)
			wedge.Parent = folder
			tagged(wedge, "Top,Back,Left,Right")

			-- the real face frames: the shared registration code (Shared/Paint/SurfaceMapping via TurfGrid)
			local grid = TurfGrid.new()
			grid:RegisterMap(folder)
			local surfaces = grid:GetSurfaces()
			t.expect(#surfaces).toBeGreaterThan(20)
			local padding = 4
			local density = 5
			for _, surface in surfaces do
				local axes = AtlasLayout.textureAxes(surface.Part, surface.Face)
				t.expect(axes).never.toBeNil()
				if axes == nil then
					continue
				end
				local placement = placementFor(axes.Width, axes.Height, density)
				local transform, why = AtlasLayout.faceTransform(surface.Frame, surface.SizeU, surface.SizeV, axes, placement, padding)
				if transform == nil then
					t.fail("no transform: " .. tostring(why))
					continue
				end
				-- every face corner lands on a corner of the inner (unpadded) rect
				local innerX0, innerY0 = placement.X + padding, placement.Y + padding
				local innerX1, innerY1 = innerX0 + axes.Width * density, innerY0 + axes.Height * density
				for _, corner in { { 0, 0 }, { surface.SizeU, 0 }, { 0, surface.SizeV }, { surface.SizeU, surface.SizeV } } do
					local x = transform.X0 + transform.Xu * corner[1] + transform.Xv * corner[2]
					local y = transform.Y0 + transform.Yu * corner[1] + transform.Yv * corner[2]
					-- (Vector3/CFrame components are float32: allow ~1e-4 texel)
					local onX = math.abs(x - innerX0) < 1e-3 or math.abs(x - innerX1) < 1e-3
					local onY = math.abs(y - innerY0) < 1e-3 or math.abs(y - innerY1) < 1e-3
					t.expect(onX and onY).toBe(true)
					local u = (x - transform.X0) * transform.IUx + (y - transform.Y0) * transform.IUy
					local v = (x - transform.X0) * transform.IVx + (y - transform.Y0) * transform.IVy
					t.expect(u).toBeCloseTo(corner[1], 1e-4)
					t.expect(v).toBeCloseTo(corner[2], 1e-4)
				end
				-- the world point at (u, v) is where the texture shows image texel (x, y):
				-- image s (studs from the face's top-left along Right) = (x - rect inner x0) / density
				local u, v = surface.SizeU * 0.3, surface.SizeV * 0.7
				local world = surface.Frame:PointToWorldSpace(Vector3.new(u, v, 0))
				local topLeft = axes.Center - axes.Right * (axes.Width / 2) + axes.Up * (axes.Height / 2)
				local s = (world - topLeft):Dot(axes.Right)
				local tt = -(world - topLeft):Dot(axes.Up)
				local x = transform.X0 + transform.Xu * u + transform.Xv * v
				local y = transform.Y0 + transform.Yu * u + transform.Yv * v
				t.expect(x).toBeCloseTo(innerX0 + s * density, 1e-3)
				t.expect(y).toBeCloseTo(innerY0 + tt * density, 1e-3)
			end
			folder:Destroy()
		end)

		t.it("derives Texture tiling that puts the rect under the face", function()
			local placement = placementFor(10, 6, 4)
			local tileU, tileV, offsetU, offsetV = AtlasLayout.textureTiling(placement, 512, 256, 4)
			t.expect(tileU).toBeCloseTo(128, 1e-9)
			t.expect(tileV).toBeCloseTo(64, 1e-9)
			-- measured mapping: image x = (s + OffsetStudsU) / StudsPerTileU * width
			local s = 2.5
			t.expect((s + offsetU) / tileU * 512).toBeCloseTo(placement.X + 4 + s * 4, 1e-9)
			t.expect((0 + offsetV) / tileV * 256).toBeCloseTo(placement.Y + 4, 1e-9)
		end)
	end)

	t.describe("packing", function()
		local options = {
			PageMaxSize = 1024,
			MaxPages = 2,
			Padding = 4,
			Shrink = 0.92,
			MaxAttempts = 40,
			MinDensity = 0.75,
		}

		t.it("places every face without overlaps inside its page", function()
			local faces = {}
			local rng = Random.new(11)
			for id = 1, 60 do
				table.insert(faces, { Id = id, TexWidth = rng:NextNumber(2, 60), TexHeight = rng:NextNumber(2, 40), Density = 6 })
			end
			local result = AtlasLayout.pack(faces, options)
			t.expect(result).never.toBeNil()
			if result == nil then
				return
			end
			t.expect(#result.Pages <= 2).toBe(true)
			local placed = {}
			for _, face in faces do
				local placement = result.Placements[face.Id]
				t.expect(placement).never.toBeNil()
				if placement then
					local page = result.Pages[placement.Page]
					t.expect(placement.X >= 0 and placement.Y >= 0).toBe(true)
					t.expect(placement.X + placement.Width <= page.Width).toBe(true)
					t.expect(placement.Y + placement.Height <= page.Height).toBe(true)
					t.expect(placement.Density <= 6 + 1e-9).toBe(true)
					t.expect(placement.Width >= math.ceil(face.TexWidth * placement.Density) + 8).toBe(true)
					table.insert(placed, placement)
				end
			end
			for i = 1, #placed do
				for j = i + 1, #placed do
					local a, b = placed[i], placed[j]
					local overlap = a.Page == b.Page
						and a.X < b.X + b.Width
						and b.X < a.X + a.Width
						and a.Y < b.Y + b.Height
						and b.Y < a.Y + a.Height
					t.expect(overlap).toBe(false)
				end
			end
		end)

		t.it("shrinks the density until the faces fit the page budget", function()
			local faces = {}
			for id = 1, 12 do
				table.insert(faces, { Id = id, TexWidth = 100, TexHeight = 100, Density = 6 })
			end
			local result = AtlasLayout.pack(faces, options)
			t.expect(result).never.toBeNil()
			if result then
				t.expect(result.Scale).toBeLessThan(1)
				t.expect(result.Texels <= 2 * 1024 * 1024).toBe(true)
			end
		end)

		t.it("gives a face longer than a page its own lower density, and drops impossible faces", function()
			local result = AtlasLayout.pack({
				{ Id = 1, TexWidth = 400, TexHeight = 20, Density = 6 },
				{ Id = 2, TexWidth = 10, TexHeight = 10, Density = 6 },
				{ Id = 3, TexWidth = 5000, TexHeight = 10, Density = 6 },
			}, options)
			t.expect(result).never.toBeNil()
			if result then
				t.expect(result.Placements[1].Density).toBeCloseTo((1024 - 8) / 400, 1e-9)
				t.expect(result.Placements[2].Density).toBeCloseTo(6, 1e-9)
				t.expect(result.Placements[3]).toBeNil()
				t.expect(result.Unplaced).toEqual({ 3 })
			end
		end)
	end)
end
