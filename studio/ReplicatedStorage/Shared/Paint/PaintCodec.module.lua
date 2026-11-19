--!strict
--[[
	PaintCodec — quantisation of SplatSpecs into SplatRecords and the binary wire formats of paint
	replication (Documentation/PAINT_API.md §3 and §6, NETWORK.md §4).

	Quantisation (QuantizeSpec): position 1/64 stud, radius 1/32 stud, normal and direction
	components 1/127, stretch 1/32, length 1/32 stud, seed u16, owner u8, server time 1/1024 s.
	Every numeric field of a quantised record is rebuilt from its integer exactly the way DecodeBatch
	rebuilds it, so decode(encode(record)) == record bit for bit and server and clients rasterise the
	same numbers.

	Batch (PaintSplatBatch.Data), little-endian:
		u8  version (1)
		u8  flags        bit0: a grid hash follows
		f64 baseTicks    min over the batch of round(ServerTime * 1024)
		[u32 gridHash]   the server's TurfGrid hash after applying the batch's last record
		records, each:
			u8  owner
			u8  flags    bit0 Stripe, bit1 normal, bit2 direction, bit3 stretch, bit4 length, bit5 wide position
			position     3 x i24 (1/64 stud, +-131071 studs) or 3 x i32 when wide
			u16 radius   (1/32 stud)
			u16 seed
			u16 time     ticks after baseTicks (1/1024 s)
			[3 x i8 normal] [3 x i8 direction] [u8 stretch (1/32)] [u16 length (1/32)]
	Sequences are implicit: record n has Sequence = FirstSequence + n - 1.

	Snapshot (PaintSnapshot.Data):
		u8  version (1)
		u32 surfaceCount, u32 totalCells, u32 layoutHash, u32 gridHash
		runs of (u8 owner, LEB128 varint length) covering every cell in surface-id order

	Owner: Chat 04.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local TurfGrid = require(script.Parent.TurfGrid)

type SplatSpec = PaintTypes.SplatSpec
type SplatRecord = PaintTypes.SplatRecord
type TurfGrid = TurfGrid.TurfGrid

local round = math.round
local clamp = math.clamp

local POSITION_SCALE = 1 / NetworkConfig.PaintPositionStep -- 64
local RADIUS_SCALE = 1 / NetworkConfig.PaintRadiusStep -- 32
local UNIT_SCALE = 1 / NetworkConfig.PaintDirectionStep -- 127
local STRETCH_SCALE = 1 / PaintConfig.StretchStep -- 32
local LENGTH_SCALE = 1 / PaintConfig.LengthStep -- 32
local TICKS = PaintConfig.TimeTicksPerSecond -- 1024

local BATCH_VERSION = 1
local SNAPSHOT_VERSION = 1
local BATCH_HEADER = 10
local MIN_RECORD_BYTES = 17 -- owner, flags, 3 x i24 position, radius, seed, time
local SNAPSHOT_HEADER = 17
local MAX_SNAPSHOT_CELLS = 2 ^ 26 -- (audit 2026-11-13, shared#27) a 64 MB owner buffer: far above any real map

local I24_MAX = 8388607
local I24_MIN = -8388608
local I32_MAX = 2147483647
local I32_MIN = -2147483648

local FLAG_STRIPE = 1
local FLAG_NORMAL = 2
local FLAG_DIRECTION = 4
local FLAG_STRETCH = 8
local FLAG_LENGTH = 16
local FLAG_WIDE = 32
local KNOWN_FLAGS = 63

export type SnapshotHeader = {
	Version: number,
	SurfaceCount: number,
	TotalCells: number,
	LayoutHash: number,
	GridHash: number,
}

local PaintCodec = {}

PaintCodec.BATCH_VERSION = BATCH_VERSION
PaintCodec.SNAPSHOT_VERSION = SNAPSHOT_VERSION

------------------------------------------------------------------------------------------------
-- Quantisation
------------------------------------------------------------------------------------------------

local function quantizeUnit(value: Vector3?): (number?, number?, number?)
	if value == nil then
		return nil
	end
	local magnitude = value.Magnitude
	if not (magnitude > 1e-6) or magnitude == math.huge then
		return nil
	end
	local unit = value / magnitude
	local qx = clamp(round(unit.X * UNIT_SCALE), -127, 127)
	local qy = clamp(round(unit.Y * UNIT_SCALE), -127, 127)
	local qz = clamp(round(unit.Z * UNIT_SCALE), -127, 127)
	if qx == 0 and qy == 0 and qz == 0 then
		return nil
	end
	return qx, qy, qz
end

local function unitFromInts(qx: number, qy: number, qz: number): Vector3
	return Vector3.new(qx / UNIT_SCALE, qy / UNIT_SCALE, qz / UNIT_SCALE)
end

-- Server time snapped to the 1/1024 s wire resolution (an exact binary fraction).
function PaintCodec.QuantizeTime(serverTime: number): number
	return round(serverTime * TICKS) / TICKS
end

--[[
	Builds the canonical SplatRecord for a validated spec. The caller (PaintService) validates the
	spec; this function only clamps to the wire ranges.
]]
function PaintCodec.QuantizeSpec(
	spec: SplatSpec,
	ownerId: number,
	seed: number,
	sequence: number,
	serverTime: number
): SplatRecord
	local position = spec.Position
	local qx = round(position.X * POSITION_SCALE)
	local qy = round(position.Y * POSITION_SCALE)
	local qz = round(position.Z * POSITION_SCALE)
	local stripe = spec.Shape == "Stripe"
	local qr = clamp(round(spec.Radius * RADIUS_SCALE), 1, 65535)
	local normal: Vector3? = nil
	local nx, ny, nz = quantizeUnit(spec.Normal)
	if nx ~= nil and ny ~= nil and nz ~= nil then
		normal = unitFromInts(nx, ny, nz)
	end
	local direction: Vector3? = nil
	local dx, dy, dz = quantizeUnit(spec.Direction)
	if dx ~= nil and dy ~= nil and dz ~= nil then
		direction = unitFromInts(dx, dy, dz)
	end
	local stretch = 0
	if not stripe and spec.Stretch ~= nil then
		stretch = clamp(round(spec.Stretch * STRETCH_SCALE), 0, 255) / STRETCH_SCALE
	end
	local length: number? = nil
	if stripe and spec.Length ~= nil then
		length = clamp(round(spec.Length * LENGTH_SCALE), 0, 65535) / LENGTH_SCALE
	end
	return {
		Sequence = sequence,
		OwnerId = clamp(round(ownerId), 0, PaintConfig.MaxOwnerId),
		Shape = if stripe then "Stripe" else "Round",
		Position = Vector3.new(qx / POSITION_SCALE, qy / POSITION_SCALE, qz / POSITION_SCALE),
		Radius = qr / RADIUS_SCALE,
		Normal = normal,
		Direction = direction,
		Stretch = stretch,
		Length = length,
		Seed = clamp(round(seed), 0, 65535),
		ServerTime = PaintCodec.QuantizeTime(serverTime),
	}
end

------------------------------------------------------------------------------------------------
-- Batches
------------------------------------------------------------------------------------------------

local function writeI24(b: buffer, offset: number, value: number)
	local low = value % 65536
	buffer.writeu16(b, offset, low)
	buffer.writei8(b, offset + 2, (value - low) // 65536)
end

local function readI24(b: buffer, offset: number): number
	return buffer.readi8(b, offset + 2) * 65536 + buffer.readu16(b, offset)
end

type Packed = {
	Flags: number,
	QX: number,
	QY: number,
	QZ: number,
	Size: number,
}

local function packRecord(record: SplatRecord): Packed
	local position = record.Position
	local qx = round(position.X * POSITION_SCALE)
	local qy = round(position.Y * POSITION_SCALE)
	local qz = round(position.Z * POSITION_SCALE)
	local flags = 0
	local size = 2 + 6 -- owner, flags, radius, seed, time
	if record.Shape == "Stripe" then
		flags += FLAG_STRIPE
	end
	if qx < I24_MIN or qx > I24_MAX or qy < I24_MIN or qy > I24_MAX or qz < I24_MIN or qz > I24_MAX then
		flags += FLAG_WIDE
		size += 12
		if qx < I32_MIN or qx > I32_MAX or qy < I32_MIN or qy > I32_MAX or qz < I32_MIN or qz > I32_MAX then
			error("PaintCodec.EncodeBatch: position out of the encodable range", 3)
		end
	else
		size += 9
	end
	if record.Normal ~= nil then
		flags += FLAG_NORMAL
		size += 3
	end
	if record.Direction ~= nil then
		flags += FLAG_DIRECTION
		size += 3
	end
	if record.Stretch > 0 then
		flags += FLAG_STRETCH
		size += 1
	end
	if record.Length ~= nil then
		flags += FLAG_LENGTH
		size += 2
	end
	return { Flags = flags, QX = qx, QY = qy, QZ = qz, Size = size }
end

local function writeUnit(b: buffer, offset: number, value: Vector3)
	buffer.writei8(b, offset, clamp(round(value.X * UNIT_SCALE), -127, 127))
	buffer.writei8(b, offset + 1, clamp(round(value.Y * UNIT_SCALE), -127, 127))
	buffer.writei8(b, offset + 2, clamp(round(value.Z * UNIT_SCALE), -127, 127))
end

--[[
	Encodes records (in sequence order, contiguous) into a PaintSplatBatch.Data buffer. `gridHash`
	(optional) is the sender's grid hash after the last record.
]]
function PaintCodec.EncodeBatch(records: { SplatRecord }, gridHash: number?): buffer
	local count = #records
	local packed: { Packed } = table.create(count)
	local size = BATCH_HEADER + (if gridHash ~= nil then 4 else 0)
	local baseTicks = math.huge
	for index, record in records do
		local p = packRecord(record)
		packed[index] = p
		size += p.Size
		local ticks = round(record.ServerTime * TICKS)
		if ticks < baseTicks then
			baseTicks = ticks
		end
	end
	if count == 0 then
		baseTicks = 0
	end
	local b = buffer.create(size)
	buffer.writeu8(b, 0, BATCH_VERSION)
	buffer.writeu8(b, 1, if gridHash ~= nil then 1 else 0)
	buffer.writef64(b, 2, baseTicks)
	local offset = BATCH_HEADER
	if gridHash ~= nil then
		buffer.writeu32(b, offset, gridHash % 4294967296)
		offset += 4
	end
	for index, record in records do
		local p = packed[index]
		local flags = p.Flags
		buffer.writeu8(b, offset, clamp(round(record.OwnerId), 0, 255))
		buffer.writeu8(b, offset + 1, flags)
		offset += 2
		if bit32.btest(flags, FLAG_WIDE) then
			buffer.writei32(b, offset, p.QX)
			buffer.writei32(b, offset + 4, p.QY)
			buffer.writei32(b, offset + 8, p.QZ)
			offset += 12
		else
			writeI24(b, offset, p.QX)
			writeI24(b, offset + 3, p.QY)
			writeI24(b, offset + 6, p.QZ)
			offset += 9
		end
		buffer.writeu16(b, offset, clamp(round(record.Radius * RADIUS_SCALE), 1, 65535))
		buffer.writeu16(b, offset + 2, clamp(round(record.Seed), 0, 65535))
		buffer.writeu16(b, offset + 4, clamp(round(record.ServerTime * TICKS) - baseTicks, 0, 65535))
		offset += 6
		local normal = record.Normal
		if normal ~= nil then
			writeUnit(b, offset, normal)
			offset += 3
		end
		local direction = record.Direction
		if direction ~= nil then
			writeUnit(b, offset, direction)
			offset += 3
		end
		if bit32.btest(flags, FLAG_STRETCH) then
			buffer.writeu8(b, offset, clamp(round(record.Stretch * STRETCH_SCALE), 0, 255))
			offset += 1
		end
		local length = record.Length
		if length ~= nil then
			buffer.writeu16(b, offset, clamp(round(length * LENGTH_SCALE), 0, 65535))
			offset += 2
		end
	end
	return b
end

--[[
	Decodes a PaintSplatBatch.Data buffer. Returns (records, gridHash?) or (nil, nil, reason) for a
	malformed buffer. Never throws.
]]
function PaintCodec.DecodeBatch(
	data: buffer,
	firstSequence: number,
	count: number
): ({ SplatRecord }?, number?, string?)
	if typeof(data) ~= "buffer" then
		return nil, nil, "data is not a buffer"
	end
	if type(firstSequence) ~= "number" or firstSequence % 1 ~= 0 or firstSequence < 1 then
		return nil, nil, "bad FirstSequence"
	end
	if type(count) ~= "number" or count % 1 ~= 0 or count < 0 then
		return nil, nil, "bad Count"
	end
	local length = buffer.len(data)
	if length < BATCH_HEADER + count * MIN_RECORD_BYTES then
		return nil, nil, "buffer too short"
	end
	local ok, recordsOrError, hashOrNil = pcall(function(): ({ SplatRecord }, number?)
		if buffer.readu8(data, 0) ~= BATCH_VERSION then
			error("unsupported batch version", 0)
		end
		local headerFlags = buffer.readu8(data, 1)
		local baseTicks = buffer.readf64(data, 2)
		if baseTicks ~= baseTicks or baseTicks % 1 ~= 0 then
			error("bad base time", 0)
		end
		local offset = BATCH_HEADER
		local hash: number? = nil
		if bit32.btest(headerFlags, 1) then
			hash = buffer.readu32(data, offset)
			offset += 4
		end
		local records: { SplatRecord } = table.create(count)
		for index = 1, count do
			local owner = buffer.readu8(data, offset)
			local flags = buffer.readu8(data, offset + 1)
			if bit32.band(flags, KNOWN_FLAGS) ~= flags then
				error("unknown record flags", 0)
			end
			offset += 2
			local qx, qy, qz
			if bit32.btest(flags, FLAG_WIDE) then
				qx = buffer.readi32(data, offset)
				qy = buffer.readi32(data, offset + 4)
				qz = buffer.readi32(data, offset + 8)
				offset += 12
			else
				qx = readI24(data, offset)
				qy = readI24(data, offset + 3)
				qz = readI24(data, offset + 6)
				offset += 9
			end
			local qr = buffer.readu16(data, offset)
			local seed = buffer.readu16(data, offset + 2)
			local ticks = buffer.readu16(data, offset + 4)
			offset += 6
			if qr == 0 then
				error("zero radius", 0)
			end
			local normal: Vector3? = nil
			if bit32.btest(flags, FLAG_NORMAL) then
				normal = unitFromInts(
					buffer.readi8(data, offset),
					buffer.readi8(data, offset + 1),
					buffer.readi8(data, offset + 2)
				)
				offset += 3
			end
			local direction: Vector3? = nil
			if bit32.btest(flags, FLAG_DIRECTION) then
				direction = unitFromInts(
					buffer.readi8(data, offset),
					buffer.readi8(data, offset + 1),
					buffer.readi8(data, offset + 2)
				)
				offset += 3
			end
			local stretch = 0
			if bit32.btest(flags, FLAG_STRETCH) then
				stretch = buffer.readu8(data, offset) / STRETCH_SCALE
				offset += 1
			end
			local lengthValue: number? = nil
			if bit32.btest(flags, FLAG_LENGTH) then
				lengthValue = buffer.readu16(data, offset) / LENGTH_SCALE
				offset += 2
			end
			records[index] = {
				Sequence = firstSequence + index - 1,
				OwnerId = owner,
				Shape = if bit32.btest(flags, FLAG_STRIPE) then "Stripe" else "Round",
				Position = Vector3.new(qx / POSITION_SCALE, qy / POSITION_SCALE, qz / POSITION_SCALE),
				Radius = qr / RADIUS_SCALE,
				Normal = normal,
				Direction = direction,
				Stretch = stretch,
				Length = lengthValue,
				Seed = seed,
				ServerTime = (baseTicks + ticks) / TICKS,
			}
		end
		if offset ~= length then
			error("trailing bytes", 0)
		end
		return records, hash
	end)
	if not ok then
		return nil, nil, tostring(recordsOrError)
	end
	return recordsOrError, hashOrNil
end

------------------------------------------------------------------------------------------------
-- Snapshots
------------------------------------------------------------------------------------------------

local function writeVarint(b: buffer, offset: number, value: number): number
	while value >= 128 do
		buffer.writeu8(b, offset, value % 128 + 128)
		value = value // 128
		offset += 1
	end
	buffer.writeu8(b, offset, value)
	return offset + 1
end

-- Encodes the grid's owners (run-length) with its layout identity and hash.
function PaintCodec.EncodeSnapshot(grid: TurfGrid): buffer
	local total = grid:GetTotalCells()
	local owners = grid:GetOwnersBuffer()
	-- worst case: one run per cell, 1 owner byte + 1..3 varint bytes (runs of 1 need 1)
	local scratch = buffer.create(SNAPSHOT_HEADER + total * 2 + 16)
	buffer.writeu8(scratch, 0, SNAPSHOT_VERSION)
	buffer.writeu32(scratch, 1, grid:GetSurfaceCount())
	buffer.writeu32(scratch, 5, total)
	buffer.writeu32(scratch, 9, grid:GetLayoutHash())
	buffer.writeu32(scratch, 13, grid:GetHash())
	local offset = SNAPSHOT_HEADER
	local k = 0
	while k < total do
		local owner = buffer.readu8(owners, k)
		local pattern = owner * 16843009 -- owner repeated in 4 bytes
		local runEnd = k + 1
		while runEnd + 4 <= total and buffer.readu32(owners, runEnd) == pattern do
			runEnd += 4
		end
		while runEnd < total and buffer.readu8(owners, runEnd) == owner do
			runEnd += 1
		end
		buffer.writeu8(scratch, offset, owner)
		offset = writeVarint(scratch, offset + 1, runEnd - k)
		k = runEnd
	end
	local out = buffer.create(offset)
	buffer.copy(out, 0, scratch, 0, offset)
	return out
end

-- Parses the snapshot header. Never throws.
function PaintCodec.ReadSnapshotHeader(data: buffer): (SnapshotHeader?, string?)
	if typeof(data) ~= "buffer" then
		return nil, "data is not a buffer"
	end
	if buffer.len(data) < SNAPSHOT_HEADER then
		return nil, "buffer too short"
	end
	local version = buffer.readu8(data, 0)
	if version ~= SNAPSHOT_VERSION then
		return nil, "unsupported snapshot version"
	end
	return {
		Version = version,
		SurfaceCount = buffer.readu32(data, 1),
		TotalCells = buffer.readu32(data, 5),
		LayoutHash = buffer.readu32(data, 9),
		GridHash = buffer.readu32(data, 13),
	}, nil
end

-- Decodes the owner runs into a new buffer of `totalCells` bytes. Never throws.
function PaintCodec.DecodeSnapshotOwners(data: buffer, totalCells: number): (buffer?, string?)
	-- (audit 2026-11-13, Round 5, shared#27) the arguments are checked too (a cell count is an integer a buffer can hold)
	if typeof(data) ~= "buffer" then
		return nil, "snapshot is not a buffer"
	end
	if type(totalCells) ~= "number" or not (totalCells >= 0 and totalCells <= MAX_SNAPSHOT_CELLS) or totalCells % 1 ~= 0 then
		return nil, "cell count out of range"
	end
	local length = buffer.len(data)
	local owners = buffer.create(math.max(1, totalCells))
	local offset = SNAPSHOT_HEADER
	local k = 0
	while k < totalCells do
		if offset + 2 > length then
			return nil, "truncated runs"
		end
		local owner = buffer.readu8(data, offset)
		offset += 1
		local run, shift = 0, 1
		for _ = 1, 5 do
			if offset >= length then
				return nil, "truncated varint"
			end
			local byte = buffer.readu8(data, offset)
			offset += 1
			run += (byte % 128) * shift
			shift *= 128
			if byte < 128 then
				shift = 0
				break
			end
		end
		if shift ~= 0 then
			return nil, "varint too long"
		end
		if run < 1 or k + run > totalCells then
			return nil, "run length out of range"
		end
		if owner ~= 0 then
			buffer.fill(owners, k, owner, run)
		end
		k += run
	end
	if offset ~= length then
		return nil, "trailing bytes"
	end
	return owners, nil
end

--[[
	Loads a snapshot into `grid` after checking that it was taken from the same layout. On success the
	grid's owners, coverage counts and hash equal the sender's. Returns (false, reason) otherwise; the
	grid is left untouched (audit 2026-11-13, shared#27: also when the final hash check fails, which put the
	previous owners back).
]]
function PaintCodec.ApplySnapshot(grid: TurfGrid, data: buffer): (boolean, string?)
	local header, headerError = PaintCodec.ReadSnapshotHeader(data)
	if header == nil then
		return false, headerError
	end
	if header.SurfaceCount ~= grid:GetSurfaceCount() or header.TotalCells ~= grid:GetTotalCells() then
		return false, "layout mismatch (surface or cell count)"
	end
	if header.LayoutHash ~= grid:GetLayoutHash() then
		return false, "layout mismatch (layout hash)"
	end
	local owners, decodeError = PaintCodec.DecodeSnapshotOwners(data, header.TotalCells)
	if owners == nil then
		return false, decodeError
	end
	-- (audit 2026-11-13, Round 5, shared#27) keep a copy of the owners in force, put back on a hash mismatch
	local previous = buffer.create(math.max(1, header.TotalCells))
	buffer.copy(previous, 0, grid:GetOwnersBuffer(), 0, header.TotalCells)
	grid:LoadOwners(owners)
	if grid:GetHash() ~= header.GridHash then
		grid:LoadOwners(previous)
		return false, "grid hash mismatch after load"
	end
	return true, nil
end

return PaintCodec
