--!strict
-- MapGeometry / MapPaint / MapSpatialIndex: exact shape maths behind the map tools.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry)
local MapPaint = require(ReplicatedStorage.Shared.Maps.MapPaint)
local MapSpatialIndex = require(ReplicatedStorage.Shared.Maps.MapSpatialIndex)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local TAGS = Keys.Tags
local PAINT = Keys.PaintAttributes

local function faceByName(faces: { MapGeometry.Face }, name: string): MapGeometry.Face
	for _, face in faces do
		if face.Name == name then
			return face
		end
	end
	error("no face " .. name)
end

return function(t: TestKit.Context)
	t.describe("blocks", function()
		local box = MapGeometry.fromBox(CFrame.new(0, 2, 0) * CFrame.Angles(0, math.rad(30), 0), Vector3.new(8, 4, 6))

		t.it("has 8 vertices, 6 planes and a correct AABB", function()
			t.expect(#box.Vertices).toBe(8)
			t.expect(#box.Planes).toBe(6)
			t.expect(box.Min.Y).toBeCloseTo(0, 1e-4)
			t.expect(box.Max.Y).toBeCloseTo(4, 1e-4)
			t.expect(box.Center).toBeCloseTo(Vector3.new(0, 2, 0), 1e-4)
		end)

		t.it("contains points with pad semantics", function()
			t.expect(MapGeometry.contains(box, Vector3.new(0, 2, 0))).toBe(true)
			t.expect(MapGeometry.contains(box, Vector3.new(0, 4.05, 0))).toBe(false)
			t.expect(MapGeometry.contains(box, Vector3.new(0, 4.05, 0), 0.1)).toBe(true)
			t.expect(MapGeometry.contains(box, Vector3.new(0, 3.99, 0), -0.05)).toBe(false)
		end)

		t.it("raycasts onto the top face", function()
			local distance, normal, face = MapGeometry.raycast(box, Vector3.new(0.5, 10, 0.5), Vector3.new(0, -1, 0), 100)
			t.expect(distance).toBeCloseTo(6, 1e-4)
			t.expect(normal).toBeCloseTo(Vector3.yAxis, 1e-4)
			t.expect(face).toBe("Top")
			local height = MapGeometry.topAt(box, 0.5, 0.5, 10)
			t.expect(height).toBeCloseTo(4, 1e-4)
			t.expect((MapGeometry.topAt(box, 20, 0, 10))).toBeNil()
		end)

		t.it("gives six outward faces with right-handed frames", function()
			local faces = MapGeometry.getFaces(box)
			t.expect(#faces).toBe(6)
			for _, face in faces do
				t.expect(face.AxisU:Cross(face.AxisV)).toBeCloseTo(face.Normal, 1e-4)
				t.expect((face.Center - box.Center):Dot(face.Normal)).toBeGreaterThan(0)
			end
			t.expect(faceByName(faces, "Top").Normal).toBeCloseTo(Vector3.yAxis, 1e-4)
		end)

		t.it("knows upright and axis-aligned blocks", function()
			t.expect(MapGeometry.isUpright(box)).toBe(true)
			t.expect(MapGeometry.isAxisAligned(box)).toBe(false)
			t.expect(MapGeometry.isAxisAligned(MapGeometry.fromBox(CFrame.new(), Vector3.one))).toBe(true)
			local tilted = MapGeometry.fromBox(CFrame.Angles(math.rad(20), 0, 0), Vector3.one)
			t.expect(MapGeometry.isUpright(tilted)).toBe(false)
		end)
	end)

	t.describe("wedges", function()
		-- 8 wide, 4 high, 16 deep: slope rises toward +Z at atan(4 / 16)
		local wedge = MapGeometry.fromWedge(CFrame.new(0, 2, 0), Vector3.new(8, 4, 16))

		t.it("contains points under the slope only", function()
			t.expect(#wedge.Vertices).toBe(6)
			t.expect(MapGeometry.contains(wedge, Vector3.new(0, 0.5, 7))).toBe(true)
			t.expect(MapGeometry.contains(wedge, Vector3.new(0, 3.5, -7))).toBe(false)
			t.expect(MapGeometry.contains(wedge, Vector3.new(0, 1.9, 0))).toBe(true)
			t.expect(MapGeometry.contains(wedge, Vector3.new(0, 2.1, 0))).toBe(false)
		end)

		t.it("exposes the slope as the Top face with the right angle", function()
			local height, normal = MapGeometry.topAt(wedge, 0, 0, 10)
			t.expect(height).toBeCloseTo(2, 1e-4)
			t.expect(normal).never.toBeNil()
			t.expect(MapGeometry.slopeAngle(normal :: Vector3)).toBeCloseTo(math.deg(math.atan(4 / 16)), 1e-4)
			local faces = MapGeometry.getFaces(wedge)
			t.expect(#faces).toBe(5)
			local triangles = 0
			for _, face in faces do
				t.expect(face.AxisU:Cross(face.AxisV)).toBeCloseTo(face.Normal, 1e-4)
				if face.Triangle then
					triangles += 1
				end
			end
			t.expect(triangles).toBe(2)
		end)

		t.it("knows which side-face points are on the real triangle", function()
			local right = faceByName(MapGeometry.getFaces(wedge), "Right")
			t.expect(MapGeometry.faceContains(wedge, right, Vector3.new(4, 0.5, 7))).toBe(true)
			t.expect(MapGeometry.faceContains(wedge, right, Vector3.new(4, 3.5, -7))).toBe(false)
		end)
	end)

	t.describe("overlap, symmetry and ramps", function()
		t.it("measures separating-axis penetration", function()
			local a = MapGeometry.fromBox(CFrame.new(0, 0, 0), Vector3.new(4, 4, 4))
			local touching = MapGeometry.fromBox(CFrame.new(4, 0, 0), Vector3.new(4, 4, 4))
			local apart = MapGeometry.fromBox(CFrame.new(7, 0, 0), Vector3.new(4, 4, 4))
			local inside = MapGeometry.fromBox(CFrame.new(1, 0, 0), Vector3.new(4, 4, 4))
			t.expect(MapGeometry.overlapDepth(a, touching)).toBeCloseTo(0, 1e-4)
			t.expect(MapGeometry.overlapDepth(a, apart)).toBeCloseTo(-3, 1e-4)
			t.expect(MapGeometry.overlapDepth(a, inside)).toBeCloseTo(3, 1e-4)
			local turned = MapGeometry.fromBox(CFrame.new(4.5, 0, 0) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(4, 4, 4))
			t.expect(MapGeometry.overlapDepth(a, turned)).toBeGreaterThan(0)
		end)

		t.it("matches 180-degree counterparts by vertex set", function()
			local a = MapGeometry.fromBox(CFrame.new(10, 2, -20), Vector3.new(4, 4, 8))
			local rotated: { Vector3 } = {}
			for _, v in a.Vertices do
				table.insert(rotated, MapGeometry.rotate180(v, Vector3.zero))
			end
			local b = MapGeometry.fromBox(CFrame.new(-10, 2, 20) * CFrame.Angles(0, math.pi, 0), Vector3.new(4, 4, 8))
			local c = MapGeometry.fromBox(CFrame.new(-10, 2, 20), Vector3.new(8, 4, 4))
			t.expect(MapGeometry.sameVertices(rotated, b.Vertices, 0.01)).toBe(true)
			t.expect(MapGeometry.sameVertices(rotated, c.Vertices, 0.01)).toBe(false)
		end)

		t.it("builds INKWAVE ramp slabs whose top runs from low to high", function()
			local low, high = Vector3.new(-64, 0, -156.8), Vector3.new(-36, 8.8, -156.8)
			local cframe, size = MapGeometry.rampSlab(low, high, 16.8, 2.4, 2.4, 1.4, false)
			local slab = MapGeometry.fromBox(cframe, size)
			local top = faceByName(MapGeometry.getFaces(slab), "Top")
			t.expect(MapGeometry.slopeAngle(top.Normal)).toBeCloseTo(math.deg(math.atan(8.8 / 28)), 1e-4)
			-- the walking surface passes through both edge centres
			t.expect(top.Normal:Dot(low - top.Center)).toBeCloseTo(0, 1e-4)
			t.expect(top.Normal:Dot(high - top.Center)).toBeCloseTo(0, 1e-4)
			-- the underside reaches below the floor right under the high edge
			local _, normal = MapGeometry.raycast(slab, high + Vector3.new(0, 1, 0), Vector3.new(0, -1, 0), 10)
			t.expect(normal).never.toBeNil()
			t.expect(MapGeometry.contains(slab, Vector3.new(high.X - 0.05, -0.1, high.Z))).toBe(true)
			t.expect(function()
				MapGeometry.rampSlab(low, low, 4, 1, 1, 1, false)
			end).toThrow("must differ")
		end)
	end)

	t.describe("paint registration mirror (PAINT_API §2)", function()
		local function taggedPart(size: Vector3, cframe: CFrame): Part
			local part = Instance.new("Part")
			part.Size = size
			part.CFrame = cframe
			part:AddTag(TAGS.PaintSurface)
			return part
		end

		t.it("parses PaintFaces lists", function()
			local set = MapPaint.parseFaceList(" Top, Front ,Back")
			t.expect(set).toEqual({ Top = true, Front = true, Back = true })
			-- (audit 2026-11-12, shared#15) an unknown name is skipped and reported; the known faces stay, as the
			-- runtime (Paint.SurfaceMapping) reads PaintFaces
			local kept, token = MapPaint.parseFaceList("Top,Roof")
			t.expect(kept).toEqual({ Top = true })
			t.expect(token).toBe("Roof")
			t.expect((MapPaint.parseFaceList(""))).toEqual({})
		end)

		t.it("classifies face kinds by normal Y", function()
			t.expect(MapPaint.classify(Vector3.yAxis)).toBe("Floor")
			t.expect(MapPaint.classify(Vector3.new(0, 0.9, 0.436))).toBe("Slope")
			t.expect(MapPaint.classify(Vector3.xAxis)).toBe("Wall")
			t.expect(MapPaint.classify(-Vector3.yAxis)).toBe("Ceiling")
		end)

		t.it("registers every non-ceiling face by default, with scoreable floors and swimmable walls", function()
			local part = taggedPart(Vector3.new(4, 4, 4), CFrame.new())
			local faces = MapPaint.getPaintFaces(part)
			t.expect(#faces).toBe(5)
			for _, paintFace in faces do
				if paintFace.Face.Name == "Top" then
					t.expect(paintFace.Scoreable).toBe(true)
					t.expect(paintFace.WallSwimmable).toBe(false)
				else
					t.expect(paintFace.Kind).toBe("Wall")
					t.expect(paintFace.Scoreable).toBe(false)
					t.expect(paintFace.WallSwimmable).toBe(true)
				end
				t.expect(paintFace.CellsU).toBe(4)
				t.expect(paintFace.CellsV).toBe(4)
			end
			part:Destroy()
		end)

		t.it("honours PaintFaces, NoPaint, Paintable and overrides", function()
			local part = taggedPart(Vector3.new(4, 4, 4), CFrame.new())
			part:SetAttribute(PAINT.PaintFaces, "Top")
			part:SetAttribute(PAINT.Scoreable, false)
			local faces = MapPaint.getPaintFaces(part)
			t.expect(#faces).toBe(1)
			t.expect(faces[1].Scoreable).toBe(false)
			part:SetAttribute(PAINT.Paintable, false)
			t.expect(#MapPaint.getPaintFaces(part)).toBe(0)
			part:SetAttribute(PAINT.Paintable, nil)
			part:AddTag(TAGS.NoPaint)
			t.expect(#MapPaint.getPaintFaces(part)).toBe(0)
			part:RemoveTag(TAGS.NoPaint)
			part:SetAttribute(PAINT.PaintFaces, "Top,Lid")
			local _, bad = MapPaint.getPaintFaces(part)
			t.expect(bad).toBe("Lid")
			part:Destroy()
		end)

		t.it("walks every cell of a face and detects buried faces", function()
			local shape = MapGeometry.fromBox(CFrame.new(0, 2, 0), Vector3.new(6, 4, 2))
			local part = taggedPart(Vector3.new(6, 4, 2), CFrame.new(0, 2, 0))
			local count = 0
			for _, paintFace in MapPaint.getPaintFaces(part, shape) do
				if paintFace.Face.Name == "Top" then
					MapPaint.forEachCell(shape, paintFace, function()
						count += 1
					end)
				end
			end
			t.expect(count).toBe(12)
			-- a neighbour flush against the +X face buries it completely
			local neighbour = MapGeometry.fromBox(CFrame.new(5, 2, 0), Vector3.new(4, 6, 6))
			local right = faceByName(MapGeometry.getFaces(shape), "Right")
			local left = faceByName(MapGeometry.getFaces(shape), "Left")
			local isSolid = function(point: Vector3): boolean
				return MapGeometry.contains(neighbour, point, -0.001)
			end
			t.expect(MapPaint.isFaceBuried(shape, right, isSolid)).toBe(true)
			t.expect(MapPaint.isFaceBuried(shape, left, isSolid)).toBe(false)
			part:Destroy()
		end)
	end)

	t.describe("spatial index", function()
		t.it("returns unique nearby shapes and finds containing shapes", function()
			local shapes = {
				MapGeometry.fromBox(CFrame.new(0, 0, 0), Vector3.new(40, 2, 40)),
				MapGeometry.fromBox(CFrame.new(100, 0, 100), Vector3.new(4, 4, 4)),
			}
			local index = MapSpatialIndex.new(shapes)
			local near = MapSpatialIndex.query(index, -5, -5, 5, 5, {})
			t.expect(near).toEqual({ 1 })
			t.expect(MapSpatialIndex.findContaining(index, Vector3.new(100, 0, 100))).toBe(2)
			t.expect(MapSpatialIndex.findContaining(index, Vector3.new(100, 0, 100), nil, 2)).toBe(0)
			t.expect(MapSpatialIndex.findContaining(index, Vector3.new(50, 0, 50))).toBe(0)
		end)
	end)
end
