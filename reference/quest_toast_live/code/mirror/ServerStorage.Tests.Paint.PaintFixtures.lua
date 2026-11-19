--!strict
--[[
	PaintFixtures — shared helpers for the Paint specs (not a spec itself).

	* Hand-built maps (in-memory Models, never parented to the DataModel) with coverage numbers that
	  are computed by hand in the comments.
	* A brute-force REFERENCE rasteriser written straight from PAINT_API.md §3 / INKWAVE _cpuSplat:
	  every cell of every face, INKWAVE's blobWobble with math.atan2/sin/cos/^, no fast paths. The
	  optimised TurfGrid must claim exactly the same cells.
	* Random record generators (seeded) that aim at registered surfaces.
	Owner: Chat 04.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local PaintMath = require(ReplicatedStorage.Shared.Paint.PaintMath)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)

type SplatSpec = PaintTypes.SplatSpec
type SplatRecord = PaintTypes.SplatRecord
type TurfGrid = TurfGrid.TurfGrid

export type PartSpec = {
	Name: string,
	Class: ("Part" | "WedgePart")?,
	Size: Vector3,
	CFrame: CFrame,
	PaintFaces: string?,
	Tagged: boolean?, -- default true (PaintSurface)
	NoPaint: boolean?,
	CanCollide: boolean?,
	Shape: Enum.PartType?,
	Attributes: { [string]: any }?,
}

local PaintFixtures = {}

function PaintFixtures.part(parent: Instance, spec: PartSpec): BasePart
	local part: BasePart = if spec.Class == "WedgePart" then Instance.new("WedgePart") else Instance.new("Part")
	part.Name = spec.Name
	if spec.Shape ~= nil and part:IsA("Part") then
		(part :: Part).Shape = spec.Shape
	end
	part.Size = spec.Size
	part.CFrame = spec.CFrame
	part.Anchored = true
	part.CanCollide = spec.CanCollide ~= false
	if spec.PaintFaces ~= nil then
		part:SetAttribute(Keys.PaintAttributes.PaintFaces, spec.PaintFaces)
	end
	local attributes: { [string]: any } = spec.Attributes or {}
	for name, value in attributes do
		part:SetAttribute(name, value)
	end
	if spec.Tagged ~= false then
		CollectionService:AddTag(part, Keys.Tags.PaintSurface)
	end
	if spec.NoPaint then
		CollectionService:AddTag(part, Keys.Tags.NoPaint)
	end
	part.Parent = parent
	return part
end

--[[
	The coverage fixture (all numbers by hand):
	  Floor  Part 10x2x10 at (0,-1,0), PaintFaces "Top": top face y = 0, x,z in [-5,5] -> 10 x 10 = 100 cells.
	         Frame: U = +X, V = N x U = -Z, origin (-5, 0, 5); cell (i, j) centre (-4.5 + i, 0, 4.5 - j).
	  Crate  Part 2x2x2 at (-3,1,-3), NOT tagged, solid -> floor cells x in {-3.5,-2.5}, z in {-3.5,-2.5}
	         are dead: 4 dead cells. Scoreable floor cells = 96.
	  Wall   Part 10x5x1 at (0,2.5,5.5), PaintFaces "Front": face z = 5 facing -Z, 10 x 5 = 50 cells, Wall,
	         not scoreable. Frame: V = +Y, U = V x N = -X, origin (5, 0, 5); cell (i, j) centre (4.5 - i, 0.5 + j, 5).
	  Ramp   WedgePart 4x3x4 at (20,1.5,0), PaintFaces "Top": slope length 5, normal (0,0.8,-0.6) -> Slope,
	         scoreable, 4 x 5 = 20 cells. Frame: U = +X, V = N x U = (0,-0.6,-0.8) (downhill), origin (18,3,2).
	  Total scoreable = 96 + 20 = 116.
]]
function PaintFixtures.coverageMap(): Model
	local model = Instance.new("Model")
	model.Name = "CoverageFixture"
	PaintFixtures.part(model, {
		Name = "Floor",
		Size = Vector3.new(10, 2, 10),
		CFrame = CFrame.new(0, -1, 0),
		PaintFaces = "Top",
	})
	PaintFixtures.part(model, {
		Name = "Crate",
		Size = Vector3.new(2, 2, 2),
		CFrame = CFrame.new(-3, 1, -3),
		Tagged = false,
	})
	PaintFixtures.part(model, {
		Name = "Wall",
		Size = Vector3.new(10, 5, 1),
		CFrame = CFrame.new(0, 2.5, 5.5),
		PaintFaces = "Front",
	})
	PaintFixtures.part(model, {
		Name = "Ramp",
		Class = "WedgePart",
		Size = Vector3.new(4, 3, 4),
		CFrame = CFrame.new(20, 1.5, 0),
		PaintFaces = "Top",
	})
	return model
end

-- Private surface definitions of a grid (tests only).
function PaintFixtures.defs(grid: TurfGrid): { any }
	return (grid :: any)._defs
end

-- Surface id of `partName`.`faceName` in a grid.
function PaintFixtures.surfaceId(grid: TurfGrid, partName: string, faceName: string): number
	for _, surface in grid:GetSurfaces() do
		if surface.Part.Name == partName and surface.Face.Name == faceName then
			return surface.Id
		end
	end
	error(string.format("no surface %s.%s", partName, faceName), 2)
end

------------------------------------------------------------------------------------------------
-- Reference rasteriser
------------------------------------------------------------------------------------------------

-- Owner array (1-based, index k + 1) mirroring a grid's owner buffer.
function PaintFixtures.ownerArray(grid: TurfGrid): { number }
	local total = grid:GetTotalCells()
	local owners = grid:GetOwnersBuffer()
	local out = table.create(total, 0)
	for k = 0, total - 1 do
		out[k + 1] = buffer.readu8(owners, k)
	end
	return out
end

--[[
	Applies `record` to `owners` (an owner array for `grid`'s layout) using the literal spec, visiting
	every cell of every surface. Returns the number of changed cells.
]]
function PaintFixtures.referenceApply(grid: TurfGrid, owners: { number }, record: SplatRecord): number
	local R = record.Radius
	local P = record.Position
	local stripe = record.Shape == "Stripe"
	local seed01 = record.Seed / 65536
	local normal = record.Normal
	local direction = record.Direction
	local changed = 0
	for _, def in PaintFixtures.defs(grid) do
		-- component-wise with the surface's double-precision axes (not float32 Vector3 maths)
		local dn = (P.X - def.OX) * def.NX + (P.Y - def.OY) * def.NY + (P.Z - def.OZ) * def.NZ
		if dn > R or dn < -0.48 then
			continue
		end
		if normal ~= nil and dn < 0 then
			local nx, ny, nz = normal.X, normal.Y, normal.Z
			local length = math.sqrt(nx * nx + ny * ny + nz * nz)
			if (nx * def.NX + ny * def.NY + nz * def.NZ) / length < -0.5 then
				continue
			end
		end
		local rr = math.sqrt(math.max(0, R * R - dn * dn))
		if rr <= 0.08 then
			continue
		end
		local lu = (P.X - def.OX) * def.UX + (P.Y - def.OY) * def.UY + (P.Z - def.OZ) * def.UZ
		local lv = (P.X - def.OX) * def.VX + (P.Y - def.OY) * def.VY + (P.Z - def.OZ) * def.VZ
		local du, dv, sa = 0, 0, 0
		if direction ~= nil then
			local dx, dy, dz = direction.X, direction.Y, direction.Z
			local dl = math.sqrt(dx * dx + dy * dy + dz * dz)
			dx, dy, dz = dx / dl, dy / dl, dz / dl
			local pu = dx * def.UX + dy * def.UY + dz * def.UZ
			local pv = dx * def.VX + dy * def.VY + dz * def.VZ
			local l = math.sqrt(pu * pu + pv * pv)
			if l > 0.2 then
				du, dv = pu / l, pv / l
				sa = if stripe then 0 else record.Stretch * l
			elseif stripe then
				du, dv = 1, 0
			end
		elseif stripe then
			du, dv = 1, 0
		end
		local halfLength = if record.Length ~= nil then record.Length * 0.5 * (rr / R) else 0.55 * rr
		-- generous early-out, independent of TurfGrid's tight cell box
		local far = if stripe then halfLength + 0.62 * rr + 0.1 * rr + 2 else rr * (1 + sa) * 2 + 2
		for j = 0, def.CellsV - 1 do
			for i = 0, def.CellsU - 1 do
				local k = def.Base + j * def.CellsU + i
				if buffer.readu8(def.Flags, j * def.CellsU + i) == 2 then
					continue -- void
				end
				local px = (i + 0.5) * def.CellU - lu
				local py = (j + 0.5) * def.CellV - lv
				if math.abs(px) > far or math.abs(py) > far then
					continue
				end
				local claimed
				if stripe then
					local qa = math.abs(px * du + py * dv) - halfLength
					local qb = math.abs(-px * dv + py * du) - 0.62 * rr
					local sd = math.sqrt(math.max(qa, 0) ^ 2 + math.max(qb, 0) ^ 2)
						+ math.min(math.max(qa, qb), 0)
						- 0.1 * rr
					claimed = sd <= -0.03 * rr
				else
					if sa > 0 then
						local a = px * du + py * dv
						local qx, qy = px - a * du, py - a * dv
						local s = if a > 0 then 1 + sa else 1 + 0.25 * sa
						px, py = qx + du * (a / s), qy + dv * (a / s)
					end
					local dist = math.sqrt(px * px + py * py)
					if dist > rr * 1.5 then
						claimed = false
					elseif dist == 0 then
						claimed = true
					else
						local wob = PaintMath.WobbleAngle(math.atan2(py, px), seed01)
						claimed = dist / (rr * wob) <= 0.97
					end
				end
				if claimed and owners[k + 1] ~= record.OwnerId then
					owners[k + 1] = record.OwnerId
					changed += 1
				end
			end
		end
	end
	return changed
end

------------------------------------------------------------------------------------------------
-- Random records
------------------------------------------------------------------------------------------------

local TYPICAL_RADII = { 1.76, 2.2, 2.48, 3.4, 4.8, 5.6, 6, 6.8, 10.8, 15 }

-- A random unit vector.
function PaintFixtures.randomUnit(rng: Random): Vector3
	while true do
		local v = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
		local m = v.Magnitude
		if m > 0.05 and m <= 1 then
			return v / m
		end
	end
end

-- A random spec aimed at a random registered surface of `grid` (or anywhere when it has none).
function PaintFixtures.randomSpec(rng: Random, grid: TurfGrid): SplatSpec
	local surfaces = grid:GetSurfaces()
	local position
	local surfaceNormal = Vector3.yAxis
	if #surfaces > 0 and rng:NextNumber() < 0.95 then
		local surface = surfaces[rng:NextInteger(1, #surfaces)]
		local frame = surface.Frame
		local u = rng:NextNumber(-0.5, surface.SizeU + 0.5)
		local v = rng:NextNumber(-0.5, surface.SizeV + 0.5)
		surfaceNormal = surface.Normal
		position = frame.Position + frame.RightVector * u + frame.UpVector * v + surfaceNormal * rng:NextNumber(-0.4, 1.2)
	else
		position = Vector3.new(rng:NextNumber(-70, 70), rng:NextNumber(-2, 24), rng:NextNumber(-100, 100))
	end
	local radius = TYPICAL_RADII[rng:NextInteger(1, #TYPICAL_RADII)] * rng:NextNumber(0.85, 1.15)
	if rng:NextNumber() < 0.1 then
		radius = rng:NextNumber(0.05, 1.2) -- tiny splats (footprint cut-off)
	end
	local stripe = rng:NextNumber() < 0.2
	local spec: SplatSpec = {
		Position = position,
		Radius = radius,
		Shape = if stripe then "Stripe" else "Round",
	}
	if rng:NextNumber() < 0.7 then
		spec.Direction = PaintFixtures.randomUnit(rng)
	end
	if not stripe and rng:NextNumber() < 0.6 then
		spec.Stretch = rng:NextNumber(0, 1.6)
	end
	if stripe and rng:NextNumber() < 0.4 then
		spec.Length = rng:NextNumber(0, 8)
	end
	if rng:NextNumber() < 0.6 then
		spec.Normal = if rng:NextNumber() < 0.7 then surfaceNormal else PaintFixtures.randomUnit(rng)
	end
	return spec
end

-- A random quantised record (owner 1..owners) for sequence `sequence`.
function PaintFixtures.randomRecord(rng: Random, grid: TurfGrid, owners: number, sequence: number): SplatRecord
	return PaintCodec.QuantizeSpec(
		PaintFixtures.randomSpec(rng, grid),
		rng:NextInteger(1, owners),
		rng:NextInteger(0, 65535),
		sequence,
		1700000000 + sequence * 0.01
	)
end

-- Sum of owner cells (all faces) in an owner buffer, for sanity checks.
function PaintFixtures.countOwned(grid: TurfGrid, owner: number): number
	local owners = grid:GetOwnersBuffer()
	local count = 0
	for k = 0, grid:GetTotalCells() - 1 do
		if buffer.readu8(owners, k) == owner then
			count += 1
		end
	end
	return count
end

return PaintFixtures
