--!strict
--[[
	GridRebuild — redraws one face's paint from the gameplay grid (1 x 1 stud cells) instead of from splats.

	Used when the splat history is unknown or no longer matches the canvas: a late join / resync
	(PaintController.SnapshotApplied) and quality changes (new texel density). Each texel bilinearly
	interpolates the four nearest cell centres per owner and keeps the strongest owner where it crosses 0.5,
	with a little seeded value noise on the threshold, so the 1-stud grid comes back as rounded, organic ink
	blobs rather than squares. Rebuilt ink is dry (it is not fresh).

	Resumable: cells are sampled in slices and texel rows rasterised until the deadline.
	Owner: Chat 05 (private helper of PaintRenderer).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)
local AtlasLayout = require(script.Parent.AtlasLayout)
local SplatShape = require(script.Parent.SplatShape)
local SurfaceCanvas = require(script.Parent.SurfaceCanvas)

local REBUILD = PaintVisualConfig.Rebuild
local SOFT = PaintVisualConfig.EdgeSoftnessTexels

local floor = math.floor
local readu8 = buffer.readu8
local writeu8 = buffer.writeu8
local writeu32 = buffer.writeu32

export type CellSampler = (surfaceId: number, cellU: number, cellV: number) -> number
export type BulkSampler = (surfaceId: number) -> buffer?

export type RebuildOptions = {
	SurfaceId: number,
	SizeU: number,
	SizeV: number,
	CellsU: number,
	CellsV: number,
	Transform: AtlasLayout.FaceTransform,
	PageIndex: number,
	PageWidth: number,
	ClipX0: number,
	ClipY0: number,
	ClipX1: number,
	ClipY1: number,
	Canvas: SurfaceCanvas.SurfaceCanvas,
	Sampler: CellSampler?,
	BulkSampler: BulkSampler?,
	ColorFor: (ownerId: number) -> SurfaceCanvas.InkColor,
	DryFactor: number,
	OnPainted: (() -> ())?, -- called once, when the first ink texel is written (texture creation)
	-- (Chat 37) repaint: texels of the clip rect without ink are CLEARED (a rect repaint over existing art, e.g.
	-- where a predicted splat of the local player was never confirmed); default false (a fresh, empty face)
	Clear: boolean?,
}

export type RebuildJob = {
	Options: RebuildOptions,
	Phase: number, -- 1 sample cells, 2 rasterise, 3 done
	Cells: buffer,
	NextCell: number,
	RowHasInk: buffer, -- u8 per cell row: 1 if that row or a neighbour row has ink
	Painted: boolean,
	Row: number,
	TexelsWritten: number,
	MinX: number,
	MinY: number,
	MaxX: number,
	MaxY: number,
	_colors: { [number]: { number } },
}

local GridRebuild = {}

local function noise(u: number, v: number, seed: number): number
	local cell = REBUILD.NoiseCellStuds
	local fu, fv = u / cell, v / cell
	local iu, iv = floor(fu), floor(fv)
	local tu, tv = fu - iu, fv - iv
	tu = tu * tu * (3 - 2 * tu)
	tv = tv * tv * (3 - 2 * tv)
	local hash = SplatShape.hash
	local n00 = hash(iu * 12.9898 + iv * 78.233 + seed)
	local n10 = hash((iu + 1) * 12.9898 + iv * 78.233 + seed)
	local n01 = hash(iu * 12.9898 + (iv + 1) * 78.233 + seed)
	local n11 = hash((iu + 1) * 12.9898 + (iv + 1) * 78.233 + seed)
	local a = n00 + (n10 - n00) * tu
	local b = n01 + (n11 - n01) * tu
	return (a + (b - a) * tv) * 2 - 1
end

function GridRebuild.newJob(options: RebuildOptions): RebuildJob
	return {
		Options = options,
		Phase = 1,
		Cells = buffer.create(options.CellsU * options.CellsV),
		NextCell = 0,
		RowHasInk = buffer.create(options.CellsV),
		Painted = false,
		Row = options.ClipY0,
		TexelsWritten = 0,
		MinX = math.huge,
		MinY = math.huge,
		MaxX = -math.huge,
		MaxY = -math.huge,
		_colors = {},
	}
end

local function sampleCells(job: RebuildJob, deadline: number): boolean
	local options = job.Options
	local total = options.CellsU * options.CellsV
	if job.NextCell == 0 and options.BulkSampler then
		local bulk = options.BulkSampler(options.SurfaceId)
		if bulk and buffer.len(bulk) >= total then
			buffer.copy(job.Cells, 0, bulk, 0, total)
			job.NextCell = total
		end
	end
	local sampler = options.Sampler
	while job.NextCell < total do
		if sampler == nil then
			job.NextCell = total
			break
		end
		local stop = math.min(total, job.NextCell + REBUILD.CellsPerSlice)
		for index = job.NextCell, stop - 1 do
			local i = index % options.CellsU
			local j = (index - i) / options.CellsU
			local owner = sampler(options.SurfaceId, i, j)
			writeu8(job.Cells, index, math.clamp(floor(owner), 0, 255))
		end
		job.NextCell = stop
		if os.clock() >= deadline then
			return false
		end
	end
	-- rows with ink (or next to ink), so empty stretches of texel rows are skipped
	local anyInk = false
	for j = 0, options.CellsV - 1 do
		local base = j * options.CellsU
		for i = 0, options.CellsU - 1 do
			if readu8(job.Cells, base + i) ~= 0 then
				anyInk = true
				for dj = -1, 1 do
					local row = j + dj
					if row >= 0 and row < options.CellsV then
						writeu8(job.RowHasInk, row, 1)
					end
				end
				break
			end
		end
	end
	job.Painted = anyInk
	return true
end

local function colorOf(job: RebuildJob, owner: number): { number }
	local cached = job._colors[owner]
	if cached then
		return cached
	end
	local color = job.Options.ColorFor(owner)
	local factor = job.Options.DryFactor
	local entry = {
		floor(color.R * factor + 0.5),
		floor(color.G * factor + 0.5),
		floor(color.B * factor + 0.5),
	}
	job._colors[owner] = entry
	return entry
end

local function rasteriseRow(job: RebuildJob, y: number)
	local options = job.Options
	local t = options.Transform
	local cellsU, cellsV = options.CellsU, options.CellsV
	local cu, cv = options.SizeU / cellsU, options.SizeV / cellsV
	local cells = job.Cells
	local page = options.Canvas.Pages[options.PageIndex]
	local mirror = page.Mirror
	local stamps = page.Stamps
	local cellTexels = math.min(cu, cv) * t.Density
	local slope = cellTexels / SOFT
	local seed = options.SurfaceId * 0.618
	local amplitude = REBUILD.NoiseAmplitude
	local yc = y + 0.5 - t.Y0
	local written = false
	local clear = options.Clear == true
	local width = options.PageWidth
	for x = options.ClipX0, options.ClipX1 - 1 do
		if clear then
			-- (Chat 37) repaint: start from bare surface (ink below is written over it again)
			writeu32(mirror, (y * width + x) * 4, 0)
			writeu8(stamps, y * width + x, 0)
		end
		local xc = x + 0.5 - t.X0
		local u = xc * t.IUx + yc * t.IUy
		local v = xc * t.IVx + yc * t.IVy
		local fi = u / cu - 0.5
		local fj = v / cv - 0.5
		local i0 = floor(fi)
		local j0 = floor(fj)
		local fx, fy = fi - i0, fj - j0
		local ia = math.clamp(i0, 0, cellsU - 1)
		local ib = math.clamp(i0 + 1, 0, cellsU - 1)
		local ja = math.clamp(j0, 0, cellsV - 1)
		local jb = math.clamp(j0 + 1, 0, cellsV - 1)
		if readu8(job.RowHasInk, ja) == 0 and readu8(job.RowHasInk, jb) == 0 then
			continue
		end
		local o00 = readu8(cells, ja * cellsU + ia)
		local o10 = readu8(cells, ja * cellsU + ib)
		local o01 = readu8(cells, jb * cellsU + ia)
		local o11 = readu8(cells, jb * cellsU + ib)
		if o00 == 0 and o10 == 0 and o01 == 0 and o11 == 0 then
			continue
		end
		local owner, weight
		if o00 == o10 and o00 == o01 and o00 == o11 then
			owner, weight = o00, 1
		else
			local w00 = (1 - fx) * (1 - fy)
			local w10 = fx * (1 - fy)
			local w01 = (1 - fx) * fy
			local w11 = fx * fy
			-- strongest owner among the four corners (unrolled: no per-texel allocation)
			owner, weight = 0, 0
			if o00 ~= 0 then
				owner = o00
				weight = w00
					+ (if o10 == o00 then w10 else 0)
					+ (if o01 == o00 then w01 else 0)
					+ (if o11 == o00 then w11 else 0)
			end
			if o10 ~= 0 and o10 ~= o00 then
				local sum = w10 + (if o01 == o10 then w01 else 0) + (if o11 == o10 then w11 else 0)
				if sum > weight then
					owner, weight = o10, sum
				end
			end
			if o01 ~= 0 and o01 ~= o00 and o01 ~= o10 then
				local sum = w01 + (if o11 == o01 then w11 else 0)
				if sum > weight then
					owner, weight = o01, sum
				end
			end
			if o11 ~= 0 and o11 ~= o00 and o11 ~= o10 and o11 ~= o01 and w11 > weight then
				owner, weight = o11, w11
			end
			weight += noise(u, v, seed) * amplitude
		end
		local alpha = math.clamp(0.5 + (weight - 0.5) * slope, 0, 1)
		if owner == 0 or alpha <= 0 then
			continue
		end
		local color = colorOf(job, owner)
		local offset = (y * options.PageWidth + x) * 4
		writeu32(mirror, offset, color[1] + color[2] * 256 + color[3] * 65536 + floor(alpha * 255 + 0.5) * 16777216)
		writeu8(stamps, y * options.PageWidth + x, 0)
		job.TexelsWritten += 1
		written = true
		if x < job.MinX then
			job.MinX = x
		end
		if x > job.MaxX then
			job.MaxX = x
		end
	end
	if written then
		if y < job.MinY then
			job.MinY = y
		end
		if y > job.MaxY then
			job.MaxY = y
		end
	end
end

-- Advances the rebuild until `deadline`; true when finished (dirty rect already marked on the canvas).
function GridRebuild.run(job: RebuildJob, deadline: number): boolean
	local clear = job.Options.Clear == true
	if job.Phase == 1 then
		if not sampleCells(job, deadline) then
			return false
		end
		if not job.Painted and not clear then
			job.Phase = 3
			return true
		end
		if job.Painted and job.Options.OnPainted then
			job.Options.OnPainted()
		end
		job.Phase = 2
	end
	if job.Phase == 2 then
		local options = job.Options
		local startRow = job.Row
		while job.Row < options.ClipY1 do
			rasteriseRow(job, job.Row)
			job.Row += 1
			if job.Row % 4 == 0 and os.clock() >= deadline then
				break
			end
		end
		if (clear or job.MaxX >= job.MinX) and job.Row > startRow then
			options.Canvas:MarkDirty(options.PageIndex, options.ClipX0, startRow, options.ClipX1, job.Row)
		end
		if job.Row < options.ClipY1 then
			return false
		end
		job.Phase = 3
	end
	return true
end

return GridRebuild
