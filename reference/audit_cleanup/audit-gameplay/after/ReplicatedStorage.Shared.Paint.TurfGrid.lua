--!strict
--[[
	TurfGrid — the gameplay paint grid, one class used by BOTH the server (TurfGridService, the
	authority) and the client replica (PaintController). Same code + same quantised SplatRecords =>
	same grid, bit for bit (Documentation/PAINT_API.md, ARCHITECTURE.md D5).

	Storage: one u8 owner per 1 x 1 stud cell of every registered face, in a single `buffer`
	(surface `Base` + j * CellsU + i), plus a flags buffer (dead / void cells). Owners are 0..255:
	0 = neutral; team modes use the TeamId, free-for-all uses per-match slots.

	Rasterisation (PAINT_API §3): a record is a sphere of radius R; every registered face whose plane
	is within [-0.48, R] of the centre gets a footprint of radius rr = sqrt(R^2 - dn^2) (rr <= 0.08
	claims nothing). Round = INKWAVE organic blob (PaintMath), optionally smeared along Direction;
	Stripe = roller band. Newest wins. Only the cells in the footprint's bounding box are visited.

	Bookkeeping per changed cell: live scoreable counts per owner (coverage), the incremental grid
	hash (sum of PaintMath.CellHash over painted cells, mod 2^32) and the version counter.

	Owner: Chat 04.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local PaintMath = require(script.Parent.PaintMath)
local SpatialHash = require(script.Parent.SpatialHash)
local SurfaceMapping = require(script.Parent.SurfaceMapping)

type SplatRecord = PaintTypes.SplatRecord
type SplatResult = PaintTypes.SplatResult
type PaintSurface = PaintTypes.PaintSurface
type PaintSample = PaintTypes.PaintSample
type TurfCoverage = PaintTypes.TurfCoverage
type SurfaceDef = SurfaceMapping.SurfaceDef
type WobbleParams = PaintMath.WobbleParams
type SpatialHash = SpatialHash.SpatialHash

local sqrt = math.sqrt
local floor = math.floor
local abs = math.abs
local max = math.max
local min = math.min
local readu8 = buffer.readu8
local writeu8 = buffer.writeu8
local cellHash = PaintMath.CellHash
local wobbleCS = PaintMath.WobbleCS

local TWO32 = 4294967296
local FLAG_DEAD = SurfaceMapping.FLAG_DEAD
local FLAG_VOID = SurfaceMapping.FLAG_VOID

local MAX_OWNER = PaintConfig.MaxOwnerId
local BEHIND = PaintConfig.MaxBehindDistance
local MIN_FOOTPRINT = PaintConfig.MinFootprintRadius
local THRESHOLD = PaintConfig.BlobEdgeThreshold
local WOBBLE_CLIP = PaintConfig.WobbleClip
local INNER_FACTOR = PaintConfig.BlobEdgeThreshold * PaintConfig.WobbleLowerBound
local SMEAR_BEHIND = PaintConfig.SmearBehindFactor
local MIN_PROJECTED = PaintConfig.MinProjectedDirection
local STRIPE_HALF_LENGTH = PaintConfig.StripeHalfLength
local STRIPE_HALF_WIDTH = PaintConfig.StripeHalfWidth
local STRIPE_CORNER = PaintConfig.StripeCorner
local STRIPE_EDGE = PaintConfig.StripeEdge
local STRIPE_MARGIN = PaintConfig.StripeExtentMargin
local BACKFACE_DOT = PaintConfig.BackFaceRejectDot

local KIND_CODE = { Floor = 1, Slope = 2, Wall = 3, Ceiling = 4 }

-- One face a record touches (for the visual renderer and debugging): face-space footprint.
export type Footprint = {
	SurfaceId: number,
	U: number, -- footprint centre in face space (studs from the face origin along +U)
	V: number,
	Distance: number, -- signed distance of the record centre from the face plane (dn)
	Radius: number, -- footprint radius rr on this face
	DirU: number, -- unit direction in face space (0, 0 when none)
	DirV: number,
	Smear: number, -- Round: stretch * projected length (0 = no smear)
	HalfLength: number, -- Stripe only
	HalfWidth: number,
	Corner: number,
}

export type RegionStats = {
	Own: number, -- fractions of the sampled live turf cells
	Enemy: number,
	Empty: number,
	Samples: number,
}

type Prepared = {
	PX: number,
	PY: number,
	PZ: number,
	Radius: number,
	Owner: number,
	Stripe: boolean,
	HasNormal: boolean,
	NX: number,
	NY: number,
	NZ: number,
	HasDirection: boolean,
	DX: number,
	DY: number,
	DZ: number,
	Stretch: number,
	Length: number?,
	Reach: number,
}

type Fields = {
	_defs: { SurfaceDef },
	_surfaces: { PaintSurface },
	_partSurfaces: { [BasePart]: { number } },
	_owners: buffer,
	_flags: buffer,
	_totalCells: number,
	_counts: { number }, -- [owner + 1] = live scoreable cells owned
	_totalScoreable: number,
	_hash: number,
	_layoutHash: number,
	_geometryHash: number,
	_version: number,
	_broadphase: SpatialHash,
	_applyScratch: { number },
	_queryScratch: { number },
	_warnings: { string },
	_root: Instance?,
}

local TurfGrid = {}
TurfGrid.__index = TurfGrid

export type TurfGrid = typeof(setmetatable({} :: Fields, TurfGrid))

local function emptySample(): PaintSample
	return { OwnerId = 0, SurfaceId = nil, Kind = nil, WallSwimmable = false }
end

local function newCounts(): { number }
	return table.create(MAX_OWNER + 1, 0)
end

function TurfGrid.new(): TurfGrid
	local self = setmetatable({
		_defs = {},
		_surfaces = {},
		_partSurfaces = {},
		_owners = buffer.create(1),
		_flags = buffer.create(1),
		_totalCells = 0,
		_counts = newCounts(),
		_totalScoreable = 0,
		_hash = 0,
		_layoutHash = 0,
		_geometryHash = 0,
		_version = 0,
		_broadphase = SpatialHash.new(PaintConfig.BroadphaseCellSize),
		_applyScratch = {},
		_queryScratch = {},
		_warnings = {},
		_root = nil,
	} :: Fields, TurfGrid)
	return self
end

------------------------------------------------------------------------------------------------
-- Registration
------------------------------------------------------------------------------------------------

local function publicSurface(def: SurfaceDef): PaintSurface
	return table.freeze({
		Id = def.Id,
		Part = def.Part,
		Face = def.Face,
		Kind = def.Kind,
		Scoreable = def.Scoreable,
		WallSwimmable = def.WallSwimmable,
		Normal = Vector3.new(def.NX, def.NY, def.NZ),
		Frame = SurfaceMapping.FrameOf(def),
		SizeU = def.SizeU,
		SizeV = def.SizeV,
		CellSize = PaintConfig.CellSize,
		CellsU = def.CellsU,
		CellsV = def.CellsV,
	})
end

local function hashString(h: number, text: string): number
	h = PaintMath.HashCombine(h, #text)
	for index = 1, #text do
		h = PaintMath.HashCombine(h, string.byte(text, index))
	end
	return h
end

-- Replaces the surface list with `defs` (in id order) and clears all paint.
function TurfGrid._Install(self: TurfGrid, defs: { SurfaceDef }, warnings: { string }, root: Instance?)
	local total = 0
	local totalScoreable = 0
	local partSurfaces: { [BasePart]: { number } } = {}
	local broadphase = SpatialHash.new(PaintConfig.BroadphaseCellSize)
	local layoutHash = PaintMath.HashCombine(0, #defs)
	local geometryHash = layoutHash
	for id, def in defs do
		def.Id = id
		def.Base = total
		local cells = def.CellsU * def.CellsV
		total += cells
		if def.Scoreable then
			totalScoreable += cells - def.DeadCells - def.VoidCells
		end
		local list = partSurfaces[def.Part]
		if list == nil then
			partSurfaces[def.Part] = { id }
		else
			table.insert(list, id)
		end
		SpatialHash.Insert(broadphase, id, def.MinX, def.MinZ, def.MaxX, def.MaxZ)

		-- structural layout hash (what must match for replicas to share cell indices)
		layoutHash = hashString(layoutHash, def.PartPath)
		layoutHash = hashString(layoutHash, def.FaceName)
		layoutHash = PaintMath.HashCombine(layoutHash, KIND_CODE[def.Kind])
		layoutHash = PaintMath.HashCombine(
			layoutHash,
			(if def.Scoreable then 1 else 0) + (if def.WallSwimmable then 2 else 0) + (if def.Triangle then 4 else 0)
		)
		layoutHash = PaintMath.HashCombine(layoutHash, def.CellsU)
		layoutHash = PaintMath.HashCombine(layoutHash, def.CellsV)
		if def.Triangle then
			for k = 0, cells - 1 do
				if readu8(def.Flags, k) == FLAG_VOID then
					layoutHash = PaintMath.HashCombine(layoutHash, k)
				end
			end
		end
		-- exact geometry hash (diagnostics: are the replica's frames bit-identical?)
		for _, value in { def.OX, def.OY, def.OZ, def.UX, def.UY, def.UZ, def.VX, def.VY, def.VZ, def.NX, def.NY, def.NZ } do
			geometryHash = PaintMath.HashNumber(geometryHash, value)
		end
		geometryHash = PaintMath.HashNumber(geometryHash, def.SizeU)
		geometryHash = PaintMath.HashNumber(geometryHash, def.SizeV)
		geometryHash = PaintMath.HashCombine(geometryHash, def.DeadCells)
	end

	local owners = buffer.create(max(1, total))
	local flags = buffer.create(max(1, total))
	local surfaces: { PaintSurface } = table.create(#defs)
	for id, def in defs do
		buffer.copy(flags, def.Base, def.Flags, 0, def.CellsU * def.CellsV)
		surfaces[id] = publicSurface(def)
	end
	for _, list in partSurfaces do
		table.freeze(list)
	end

	local counts = newCounts()
	counts[1] = totalScoreable

	self._defs = defs
	self._surfaces = table.freeze(surfaces)
	self._partSurfaces = partSurfaces
	self._owners = owners
	self._flags = flags
	self._totalCells = total
	self._counts = counts
	self._totalScoreable = totalScoreable
	self._hash = 0
	self._layoutHash = layoutHash
	self._geometryHash = geometryHash
	self._version += 1
	self._broadphase = broadphase
	self._warnings = warnings
	self._root = root
end

--[[
	Registers every PaintSurface-tagged part below `root` (a map Model or Folder), replacing any
	previous registration. All paint is cleared. Returns the number of registered surfaces.
]]
function TurfGrid.RegisterMap(self: TurfGrid, root: Instance): number
	if typeof(root) ~= "Instance" then
		error("TurfGrid:RegisterMap: root must be an Instance", 2)
	end
	local build = SurfaceMapping.Build(root)
	self:_Install(build.Surfaces, build.Warnings, root)
	return #build.Surfaces
end

-- Removes every surface (empty grid).
function TurfGrid.Clear(self: TurfGrid)
	self:_Install({}, {}, nil)
end

-- All cells neutral; the surface list is kept.
function TurfGrid.ResetOwners(self: TurfGrid)
	buffer.fill(self._owners, 0, 0)
	local counts = newCounts()
	counts[1] = self._totalScoreable
	self._counts = counts
	self._hash = 0
	self._version += 1
end

------------------------------------------------------------------------------------------------
-- Rasterisation
------------------------------------------------------------------------------------------------

--[[
	(audit 2026-11-12, shared#29) How far from its centre a record can claim a cell on a face (the footprint reach):
	the one formula, used by prepare below and by Maps/BaseFields.splatReach. `length` = a Stripe's Length (nil = the
	default), `stretch` = a Round's smear (>= 0; 0 for a Stripe).
]]
function TurfGrid.Reach(radius: number, stripe: boolean, length: number?, stretch: number): number
	local reach
	if stripe then
		local halfLength = if length ~= nil then length * 0.5 else STRIPE_HALF_LENGTH * radius
		local halfWidth = STRIPE_HALF_WIDTH * radius
		reach = sqrt(halfLength * halfLength + halfWidth * halfWidth) + (STRIPE_CORNER + STRIPE_MARGIN) * radius
	else
		reach = radius * (1 + stretch) * WOBBLE_CLIP
	end
	return max(reach, radius) + 0.01
end

local function prepare(record: SplatRecord): Prepared
	local owner = record.OwnerId
	if type(owner) ~= "number" or owner % 1 ~= 0 or owner < 0 or owner > MAX_OWNER then
		error("TurfGrid:ApplyRecord: OwnerId must be an integer 0..255", 3)
	end
	local radius = record.Radius
	if type(radius) ~= "number" or not (radius > 0) or radius == math.huge then
		error("TurfGrid:ApplyRecord: Radius must be a finite number > 0", 3)
	end
	local position = record.Position
	if typeof(position) ~= "Vector3" then
		error("TurfGrid:ApplyRecord: Position must be a Vector3", 3)
	end
	-- (audit 2026-11-13, Round 5, shared#27) and finite, like Radius: NaN or infinity would reach the cell maths
	local px, py, pz = position.X, position.Y, position.Z
	if not (px > -math.huge and px < math.huge and py > -math.huge and py < math.huge and pz > -math.huge and pz < math.huge) then
		error("TurfGrid:ApplyRecord: Position must be a finite Vector3", 3)
	end
	local stripe = record.Shape == "Stripe"

	local hasNormal, nx, ny, nz = false, 0, 0, 0
	local normal = record.Normal
	if normal ~= nil then
		local x, y, z = normal.X, normal.Y, normal.Z
		local length = sqrt(x * x + y * y + z * z)
		if length > 0 then
			hasNormal, nx, ny, nz = true, x / length, y / length, z / length
		end
	end
	local hasDirection, dx, dy, dz = false, 0, 0, 0
	local direction = record.Direction
	if direction ~= nil then
		local x, y, z = direction.X, direction.Y, direction.Z
		local length = sqrt(x * x + y * y + z * z)
		if length > 0 then
			hasDirection, dx, dy, dz = true, x / length, y / length, z / length
		end
	end
	local stretch = if stripe then 0 else max(0, record.Stretch or 0)
	local length = if stripe then record.Length else nil

	local reach = TurfGrid.Reach(radius, stripe, length, stretch)

	return {
		PX = position.X,
		PY = position.Y,
		PZ = position.Z,
		Radius = radius,
		Owner = owner,
		Stripe = stripe,
		HasNormal = hasNormal,
		NX = nx,
		NY = ny,
		NZ = nz,
		HasDirection = hasDirection,
		DX = dx,
		DY = dy,
		DZ = dz,
		Stretch = stretch,
		Length = length,
		Reach = reach,
	}
end

--[[
	The footprint of a prepared record on one face, or nil when the face is not touched.
	Returns lu, lv, dn, rr, du, dv, smear, halfLength (Stripe; 0 for Round).
]]
local function faceFootprint(
	p: Prepared,
	def: SurfaceDef
): (boolean, number, number, number, number, number, number, number, number)
	local ox, oy, oz = p.PX - def.OX, p.PY - def.OY, p.PZ - def.OZ
	local dn = ox * def.NX + oy * def.NY + oz * def.NZ
	local radius = p.Radius
	if dn > radius or dn < -BEHIND then
		return false, 0, 0, 0, 0, 0, 0, 0, 0
	end
	if p.HasNormal and dn < 0 and p.NX * def.NX + p.NY * def.NY + p.NZ * def.NZ < BACKFACE_DOT then
		return false, 0, 0, 0, 0, 0, 0, 0, 0 -- back face of a thin panel behind the impact
	end
	local rr = sqrt(max(0, radius * radius - dn * dn))
	if rr <= MIN_FOOTPRINT then
		return false, 0, 0, 0, 0, 0, 0, 0, 0
	end
	local lu = ox * def.UX + oy * def.UY + oz * def.UZ
	local lv = ox * def.VX + oy * def.VY + oz * def.VZ
	local du, dv, smear = 0, 0, 0
	if p.HasDirection then
		local pu = p.DX * def.UX + p.DY * def.UY + p.DZ * def.UZ
		local pv = p.DX * def.VX + p.DY * def.VY + p.DZ * def.VZ
		local projected = sqrt(pu * pu + pv * pv)
		if projected > MIN_PROJECTED then
			du, dv = pu / projected, pv / projected
			smear = p.Stretch * projected
		elseif p.Stripe then
			du, dv = 1, 0
		end
	elseif p.Stripe then
		du, dv = 1, 0
	end
	local halfLength = 0
	if p.Stripe then
		local length = p.Length
		halfLength = if length ~= nil then length * 0.5 * (rr / radius) else STRIPE_HALF_LENGTH * rr
	end
	return true, lu, lv, dn, rr, du, dv, smear, halfLength
end

-- Cell index range of a footprint box of half-extent `ext` around (lu, lv), clamped to the face.
local function cellRange(def: SurfaceDef, lu: number, lv: number, ext: number): (number, number, number, number)
	local invU, invV = def.InvCellU, def.InvCellV
	return max(0, floor((lu - ext) * invU)),
		min(def.CellsU - 1, floor((lu + ext) * invU)),
		max(0, floor((lv - ext) * invV)),
		min(def.CellsV - 1, floor((lv + ext) * invV))
end

-- Half-extent of the cell box a footprint can claim (INKWAVE _cpuSplat loop bounds).
local function footprintExtent(stripe: boolean, rr: number, smear: number, halfLength: number): number
	if stripe then
		local halfWidth = STRIPE_HALF_WIDTH * rr
		return sqrt(halfLength * halfLength + halfWidth * halfWidth) + STRIPE_CORNER * rr + STRIPE_MARGIN * rr
	end
	return rr * (1 + smear) * WOBBLE_CLIP
end

type Tally = { Changed: number, Scoreable: number, TakenFrom: { [number]: number } }

local function rasterRound(
	self: TurfGrid,
	def: SurfaceDef,
	lu: number,
	lv: number,
	rr: number,
	du: number,
	dv: number,
	smear: number,
	wobble: WobbleParams,
	owner: number,
	tally: Tally
): boolean
	local i0, i1, j0, j1 = cellRange(def, lu, lv, footprintExtent(false, rr, smear, 0))
	if i1 < i0 or j1 < j0 then
		return false
	end
	local owners, flagsBuffer, counts = self._owners, self._flags, self._counts
	local takenFrom = tally.TakenFrom
	local cellU, cellV, cellsU, base = def.CellU, def.CellV, def.CellsU, def.Base
	local scoreableFace = def.Scoreable
	local clip = rr * WOBBLE_CLIP
	local inner = rr * INNER_FACTOR
	local smeared = smear > 0
	local ahead = 1 + smear
	local behind = 1 + SMEAR_BEHIND * smear
	local changed, scoreable, hash = 0, 0, self._hash
	for j = j0, j1 do
		local rowY = (j + 0.5) * cellV - lv
		local row = base + j * cellsU
		for i = i0, i1 do
			local px = (i + 0.5) * cellU - lu
			local py = rowY
			if smeared then
				local along = px * du + py * dv
				local t = along / (if along > 0 then ahead else behind)
				px, py = px - along * du + du * t, py - along * dv + dv * t
			end
			local d = sqrt(px * px + py * py)
			if d > clip then
				continue
			end
			if d > inner and d / (rr * wobbleCS(px / d, py / d, wobble)) > THRESHOLD then
				continue
			end
			local k = row + i
			local prev = readu8(owners, k)
			if prev == owner then
				continue
			end
			local flag = readu8(flagsBuffer, k)
			if flag == FLAG_VOID then
				continue
			end
			writeu8(owners, k, owner)
			changed += 1
			takenFrom[prev] = (takenFrom[prev] or 0) + 1
			if scoreableFace and flag == 0 then
				counts[prev + 1] -= 1
				counts[owner + 1] += 1
				scoreable += 1
			end
			if prev ~= 0 then
				hash = (hash - cellHash(k, prev)) % TWO32
			end
			if owner ~= 0 then
				hash = (hash + cellHash(k, owner)) % TWO32
			end
		end
	end
	self._hash = hash
	tally.Changed += changed
	tally.Scoreable += scoreable
	return true
end

local function rasterStripe(
	self: TurfGrid,
	def: SurfaceDef,
	lu: number,
	lv: number,
	rr: number,
	du: number,
	dv: number,
	halfLength: number,
	owner: number,
	tally: Tally
): boolean
	local halfWidth = STRIPE_HALF_WIDTH * rr
	local corner = STRIPE_CORNER * rr
	local i0, i1, j0, j1 = cellRange(def, lu, lv, footprintExtent(true, rr, 0, halfLength))
	if i1 < i0 or j1 < j0 then
		return false
	end
	local owners, flagsBuffer, counts = self._owners, self._flags, self._counts
	local takenFrom = tally.TakenFrom
	local cellU, cellV, cellsU, base = def.CellU, def.CellV, def.CellsU, def.Base
	local scoreableFace = def.Scoreable
	local edge = -STRIPE_EDGE * rr
	local changed, scoreable, hash = 0, 0, self._hash
	for j = j0, j1 do
		local py = (j + 0.5) * cellV - lv
		local row = base + j * cellsU
		for i = i0, i1 do
			local px = (i + 0.5) * cellU - lu
			local qa = abs(px * du + py * dv) - halfLength
			local qb = abs(-px * dv + py * du) - halfWidth
			local ma, mb = max(qa, 0), max(qb, 0)
			if sqrt(ma * ma + mb * mb) + min(max(qa, qb), 0) - corner > edge then
				continue
			end
			local k = row + i
			local prev = readu8(owners, k)
			if prev == owner then
				continue
			end
			local flag = readu8(flagsBuffer, k)
			if flag == FLAG_VOID then
				continue
			end
			writeu8(owners, k, owner)
			changed += 1
			takenFrom[prev] = (takenFrom[prev] or 0) + 1
			if scoreableFace and flag == 0 then
				counts[prev + 1] -= 1
				counts[owner + 1] += 1
				scoreable += 1
			end
			if prev ~= 0 then
				hash = (hash - cellHash(k, prev)) % TWO32
			end
			if owner ~= 0 then
				hash = (hash + cellHash(k, owner)) % TWO32
			end
		end
	end
	self._hash = hash
	tally.Changed += changed
	tally.Scoreable += scoreable
	return true
end

--[[
	Rasterises a (quantised) record into the grid. Newest wins: every claimed cell takes the record's
	owner. Result.Record is nil when the record touched no registered surface.
]]
function TurfGrid.ApplyRecord(self: TurfGrid, record: SplatRecord): SplatResult
	local p = prepare(record)
	local reach = p.Reach
	local defs = self._defs
	local candidates = self._applyScratch
	local count = SpatialHash.Query(self._broadphase, p.PX - reach, p.PZ - reach, p.PX + reach, p.PZ + reach, candidates)
	local tally: Tally = { Changed = 0, Scoreable = 0, TakenFrom = {} }
	local touched = false
	local wobble: WobbleParams? = nil
	for index = 1, count do
		local def = defs[candidates[index]]
		if p.PY + reach < def.MinY or p.PY - reach > def.MaxY then
			continue
		end
		local accepted, lu, lv, _, rr, du, dv, smear, halfLength = faceFootprint(p, def)
		if not accepted then
			continue
		end
		local visited
		if p.Stripe then
			visited = rasterStripe(self, def, lu, lv, rr, du, dv, halfLength, p.Owner, tally)
		else
			if wobble == nil then
				wobble = PaintMath.MakeWobble(record.Seed)
			end
			visited = rasterRound(self, def, lu, lv, rr, du, dv, smear, wobble :: WobbleParams, p.Owner, tally)
		end
		touched = touched or visited
	end
	if tally.Changed > 0 then
		self._version += 1
	end
	return {
		Record = if touched then record else nil,
		CellsChanged = tally.Changed,
		CellsClaimed = tally.Changed,
		ScoreableCellsClaimed = tally.Scoreable,
		CellsTakenFrom = tally.TakenFrom,
	}
end

--[[
	The per-face footprints of a record, in surface-id order: exactly the faces ApplyRecord visits
	(same acceptance rules, non-empty cell box). For the visual renderer and debugging.
]]
function TurfGrid.GetFootprints(self: TurfGrid, record: SplatRecord): { Footprint }
	local p = prepare(record)
	local reach = p.Reach
	local defs = self._defs
	local candidates = self._queryScratch
	local count = SpatialHash.Query(self._broadphase, p.PX - reach, p.PZ - reach, p.PX + reach, p.PZ + reach, candidates)
	local ids = table.create(count)
	for index = 1, count do
		ids[index] = candidates[index]
	end
	table.sort(ids)
	local out: { Footprint } = {}
	for _, id in ids do
		local def = defs[id]
		if p.PY + reach < def.MinY or p.PY - reach > def.MaxY then
			continue
		end
		local accepted, lu, lv, dn, rr, du, dv, smear, halfLength = faceFootprint(p, def)
		if not accepted then
			continue
		end
		local i0, i1, j0, j1 = cellRange(def, lu, lv, footprintExtent(p.Stripe, rr, smear, halfLength))
		if i1 >= i0 and j1 >= j0 then
			table.insert(out, {
				SurfaceId = id,
				U = lu,
				V = lv,
				Distance = dn,
				Radius = rr,
				DirU = du,
				DirV = dv,
				Smear = smear,
				HalfLength = halfLength,
				HalfWidth = if p.Stripe then STRIPE_HALF_WIDTH * rr else 0,
				Corner = if p.Stripe then STRIPE_CORNER * rr else 0,
			})
		end
	end
	return out
end

------------------------------------------------------------------------------------------------
-- Queries
------------------------------------------------------------------------------------------------

local function sampleOf(def: SurfaceDef, owner: number): PaintSample
	return { OwnerId = owner, SurfaceId = def.Id, Kind = def.Kind, WallSwimmable = def.WallSwimmable }
end

--[[
	Exact query for raycast hits: the face of `part` whose normal best matches `normal`
	(dot >= SurfaceNormalMinDot) and the cell containing `position` (clamped to the face grid).
]]
function TurfGrid.GetOwnerOnSurface(self: TurfGrid, part: BasePart, position: Vector3, normal: Vector3): PaintSample
	if typeof(position) ~= "Vector3" or typeof(normal) ~= "Vector3" then
		error("TurfGrid:GetOwnerOnSurface: position and normal must be Vector3s", 2)
	end
	local ids = self._partSurfaces[part]
	if ids == nil then
		return emptySample()
	end
	local defs = self._defs
	local best: SurfaceDef? = nil
	local bestDot = PaintConfig.SurfaceNormalMinDot
	local nx, ny, nz = normal.X, normal.Y, normal.Z
	local length = sqrt(nx * nx + ny * ny + nz * nz)
	if length == 0 then
		return emptySample()
	end
	for _, id in ids do
		local def = defs[id]
		local dot = (nx * def.NX + ny * def.NY + nz * def.NZ) / length
		if dot > bestDot then
			best, bestDot = def, dot
		end
	end
	if best == nil then
		return emptySample()
	end
	local u, v = SurfaceMapping.WorldToFace(best, position)
	local i, j = SurfaceMapping.FaceToCell(best, u, v)
	return sampleOf(best, readu8(self._owners, best.Base + j * best.CellsU + i))
end

--[[
	Nearest registered face within `maxDistance` (default PaintConfig.DefaultQueryDistance) of
	`position`, optionally restricted to faces whose normal . `normal` >= QueryNormalMinDot.
	Ties go to the lower surface id.
]]
function TurfGrid.GetOwnerAt(self: TurfGrid, position: Vector3, normal: Vector3?, maxDistance: number?): PaintSample
	if typeof(position) ~= "Vector3" then
		error("TurfGrid:GetOwnerAt: position must be a Vector3", 2)
	end
	local reach = maxDistance or PaintConfig.DefaultQueryDistance
	if type(reach) ~= "number" or not (reach >= 0) then
		error("TurfGrid:GetOwnerAt: maxDistance must be a number >= 0", 2)
	end
	local hasNormal, fx, fy, fz = false, 0, 0, 0
	if normal ~= nil then
		local length = normal.Magnitude
		if length > 0 then
			hasNormal, fx, fy, fz = true, normal.X / length, normal.Y / length, normal.Z / length
		end
	end
	local px, py, pz = position.X, position.Y, position.Z
	local defs = self._defs
	local candidates = self._queryScratch
	local count = SpatialHash.Query(self._broadphase, px - reach, pz - reach, px + reach, pz + reach, candidates)
	local best: SurfaceDef? = nil
	local bestOwner = 0
	local bestDistance = reach * reach
	for index = 1, count do
		local def = defs[candidates[index]]
		if py + reach < def.MinY or py - reach > def.MaxY then
			continue
		end
		if hasNormal and fx * def.NX + fy * def.NY + fz * def.NZ < PaintConfig.QueryNormalMinDot then
			continue
		end
		local u, v, n = SurfaceMapping.WorldToFace(def, position)
		local ou = if u < 0 then -u elseif u > def.SizeU then u - def.SizeU else 0
		local ov = if v < 0 then -v elseif v > def.SizeV then v - def.SizeV else 0
		local distance = n * n + ou * ou + ov * ov
		if distance > bestDistance or (distance == bestDistance and best ~= nil and def.Id > best.Id) then
			continue
		end
		local i, j = SurfaceMapping.FaceToCell(def, u, v)
		local k = def.Base + j * def.CellsU + i
		if readu8(self._flags, k) == FLAG_VOID then
			continue -- outside a triangular face
		end
		best, bestDistance, bestOwner = def, distance, readu8(self._owners, k)
	end
	if best == nil then
		return emptySample()
	end
	return sampleOf(best, bestOwner)
end

-- Scoreable, non-dead cells per owner (owner 0 = still neutral) and their total.
function TurfGrid.GetCoverage(self: TurfGrid): TurfCoverage
	local byOwner: { [number]: number } = {}
	local counts = self._counts
	for owner = 0, MAX_OWNER do
		local cells = counts[owner + 1]
		if cells > 0 or owner == 0 then
			byOwner[owner] = cells
		end
	end
	return { TotalScoreableCells = self._totalScoreable, ByOwner = byOwner }
end

-- Live scoreable cells currently owned by `owner` (O(1)).
function TurfGrid.GetOwnerCells(self: TurfGrid, owner: number): number
	return self._counts[owner + 1] or 0
end

--[[
	Bot/AI helper (INKWAVE regionStats): fractions of live turf cells within `radius` of `position`
	that are owned by `ownerId` (Own), by anyone else (Enemy) or nobody (Empty). Samples every 2nd
	cell on scoreable faces within RegionStatsMaxPlaneDistance of the point.
]]
function TurfGrid.GetRegionStats(self: TurfGrid, position: Vector3, radius: number, ownerId: number): RegionStats
	local px, pz = position.X, position.Z
	local defs = self._defs
	local owners, flagsBuffer = self._owners, self._flags
	local candidates = self._queryScratch
	local count = SpatialHash.Query(self._broadphase, px - radius, pz - radius, px + radius, pz + radius, candidates)
	local own, enemy, empty = 0, 0, 0
	local stride = PaintConfig.RegionStatsStride
	local radius2 = radius * radius
	for index = 1, count do
		local def = defs[candidates[index]]
		if not def.Scoreable then
			continue
		end
		local u, v, n = SurfaceMapping.WorldToFace(def, position)
		if abs(n) > PaintConfig.RegionStatsMaxPlaneDistance then
			continue
		end
		local i0, i1, j0, j1 = cellRange(def, u, v, radius)
		for j = j0, j1, stride do
			local ov = (j + 0.5) * def.CellV - v
			for i = i0, i1, stride do
				local ou = (i + 0.5) * def.CellU - u
				if ou * ou + ov * ov > radius2 then
					continue
				end
				local k = def.Base + j * def.CellsU + i
				if readu8(flagsBuffer, k) ~= 0 then
					continue
				end
				local owner = readu8(owners, k)
				if owner == 0 then
					empty += 1
				elseif owner == ownerId then
					own += 1
				else
					enemy += 1
				end
			end
		end
	end
	local samples = own + enemy + empty
	if samples == 0 then
		return { Own = 0, Enemy = 0, Empty = 0, Samples = 0 }
	end
	return { Own = own / samples, Enemy = enemy / samples, Empty = empty / samples, Samples = samples }
end

function TurfGrid.GetSurfaces(self: TurfGrid): { PaintSurface }
	return self._surfaces
end

function TurfGrid.GetSurface(self: TurfGrid, id: number): PaintSurface?
	return self._surfaces[id]
end

function TurfGrid.GetSurfaceCount(self: TurfGrid): number
	return #self._defs
end

-- Surface ids registered for a part (read-only list), or nil.
function TurfGrid.GetPartSurfaces(self: TurfGrid, part: BasePart): { number }?
	return self._partSurfaces[part]
end

local function checkedDef(self: TurfGrid, surfaceId: number, i: number, j: number, caller: string): SurfaceDef
	local def = self._defs[surfaceId]
	if def == nil then
		error(string.format("TurfGrid:%s: unknown surface id %s", caller, tostring(surfaceId)), 3)
	end
	if i % 1 ~= 0 or j % 1 ~= 0 or i < 0 or j < 0 or i >= def.CellsU or j >= def.CellsV then
		error(string.format("TurfGrid:%s: cell (%s, %s) outside surface %d", caller, tostring(i), tostring(j), surfaceId), 3)
	end
	return def
end

-- Owner of cell (i, j) of a surface.
function TurfGrid.GetCellOwner(self: TurfGrid, surfaceId: number, i: number, j: number): number
	local def = checkedDef(self, surfaceId, i, j, "GetCellOwner")
	return readu8(self._owners, def.Base + j * def.CellsU + i)
end

-- Owner, dead flag and void flag of cell (i, j).
function TurfGrid.GetCellState(self: TurfGrid, surfaceId: number, i: number, j: number): (number, boolean, boolean)
	local def = checkedDef(self, surfaceId, i, j, "GetCellState")
	local k = def.Base + j * def.CellsU + i
	local flag = readu8(self._flags, k)
	return readu8(self._owners, k), flag == FLAG_DEAD, flag == FLAG_VOID
end

-- World position of the centre of cell (i, j), lifted `lift` studs along the face normal.
function TurfGrid.GetCellCenter(self: TurfGrid, surfaceId: number, i: number, j: number, lift: number?): Vector3
	local def = checkedDef(self, surfaceId, i, j, "GetCellCenter")
	return SurfaceMapping.CellCenter(def, i, j, lift)
end

-- Surface id and cell (i, j) containing a world point on a known surface (clamped).
function TurfGrid.WorldToCell(self: TurfGrid, surfaceId: number, position: Vector3): (number, number)
	local def = self._defs[surfaceId]
	if def == nil then
		error("TurfGrid:WorldToCell: unknown surface id " .. tostring(surfaceId), 2)
	end
	local u, v = SurfaceMapping.WorldToFace(def, position)
	return SurfaceMapping.FaceToCell(def, u, v)
end

-- Counts for diagnostics and tests.
function TurfGrid.GetSurfaceCellCounts(self: TurfGrid, surfaceId: number): (number, number, number)
	local def = self._defs[surfaceId]
	if def == nil then
		error("TurfGrid:GetSurfaceCellCounts: unknown surface id " .. tostring(surfaceId), 2)
	end
	return def.CellsU * def.CellsV, def.DeadCells, def.VoidCells
end

function TurfGrid.GetTotalCells(self: TurfGrid): number
	return self._totalCells
end

function TurfGrid.GetTotalScoreableCells(self: TurfGrid): number
	return self._totalScoreable
end

-- Incremental grid hash (mod 2^32): equal hashes <=> (with overwhelming probability) equal grids.
function TurfGrid.GetHash(self: TurfGrid): number
	return self._hash
end

-- Structural layout hash: surface order, faces, kinds, flags, cell counts, void cells.
function TurfGrid.GetLayoutHash(self: TurfGrid): number
	return self._layoutHash
end

-- Bit-exact geometry hash of every frame (diagnostics).
function TurfGrid.GetGeometryHash(self: TurfGrid): number
	return self._geometryHash
end

-- Bumps whenever any cell changes (minimap polling).
function TurfGrid.GetVersion(self: TurfGrid): number
	return self._version
end

function TurfGrid.GetWarnings(self: TurfGrid): { string }
	return self._warnings
end

function TurfGrid.GetRoot(self: TurfGrid): Instance?
	return self._root
end

------------------------------------------------------------------------------------------------
-- Bulk owner data (snapshots)
------------------------------------------------------------------------------------------------

-- The live owner buffer (length GetTotalCells(), at least 1). READ ONLY for callers.
function TurfGrid.GetOwnersBuffer(self: TurfGrid): buffer
	return self._owners
end

-- Full recomputation of the grid hash from the owner data (tests / verification).
function TurfGrid.ComputeHash(self: TurfGrid): number
	local owners = self._owners
	local hash = 0
	for k = 0, self._totalCells - 1 do
		local owner = readu8(owners, k)
		if owner ~= 0 then
			hash = (hash + cellHash(k, owner)) % TWO32
		end
	end
	return hash
end

--[[
	Replaces every owner with the bytes of `source` (length >= GetTotalCells()). Void cells are
	forced neutral. Coverage counts and the hash are rebuilt.
]]
function TurfGrid.LoadOwners(self: TurfGrid, source: buffer)
	local total = self._totalCells
	if buffer.len(source) < total then
		error("TurfGrid:LoadOwners: source buffer is shorter than the grid", 2)
	end
	local owners, flagsBuffer = self._owners, self._flags
	if total > 0 then
		buffer.copy(owners, 0, source, 0, total)
	end
	local counts = newCounts()
	local hash = 0
	for _, def in self._defs do
		local scoreableFace = def.Scoreable
		for k = def.Base, def.Base + def.CellsU * def.CellsV - 1 do
			local flag = readu8(flagsBuffer, k)
			local owner = readu8(owners, k)
			if flag == FLAG_VOID then
				if owner ~= 0 then
					writeu8(owners, k, 0)
				end
				continue
			end
			if owner ~= 0 then
				hash = (hash + cellHash(k, owner)) % TWO32
			end
			if scoreableFace and flag == 0 then
				counts[owner + 1] += 1
			end
		end
	end
	self._counts = counts
	self._hash = hash
	self._version += 1
end

return TurfGrid
