--!strict
--[[
	SpatialHash — a tiny XZ broadphase for axis-aligned boxes (surfaces, solid parts).

	Items are integer ids inserted with their XZ bounds; a query returns every id whose bucket
	overlaps the query rectangle exactly once (stamp-based de-duplication, no allocation per query).
	Callers still do their own precise tests. Deterministic: ids come back in bucket order, and every
	caller in Shared/Paint treats the candidate set as unordered (results never depend on the order).
	Owner: Chat 04.
]]

local floor = math.floor

export type SpatialHash = {
	CellSize: number,
	_buckets: { [number]: { number } },
	_stamps: { [number]: number },
	_stamp: number,
}

local KEY_OFFSET = 32768
local KEY_STRIDE = 65536

local SpatialHash = {}

function SpatialHash.new(cellSize: number): SpatialHash
	assert(cellSize > 0, "SpatialHash.new: cellSize must be > 0")
	return {
		CellSize = cellSize,
		_buckets = {},
		_stamps = {},
		_stamp = 0,
	}
end

local function cellIndex(value: number, cellSize: number): number
	local index = floor(value / cellSize)
	if index < -KEY_OFFSET then
		return -KEY_OFFSET
	elseif index > KEY_OFFSET - 1 then
		return KEY_OFFSET - 1
	end
	return index
end

function SpatialHash.Insert(hash: SpatialHash, id: number, minX: number, minZ: number, maxX: number, maxZ: number)
	local size = hash.CellSize
	local buckets = hash._buckets
	for ix = cellIndex(minX, size), cellIndex(maxX, size) do
		for iz = cellIndex(minZ, size), cellIndex(maxZ, size) do
			local key = (ix + KEY_OFFSET) * KEY_STRIDE + (iz + KEY_OFFSET)
			local bucket = buckets[key]
			if bucket == nil then
				buckets[key] = { id }
			else
				table.insert(bucket, id)
			end
		end
	end
end

--[[
	Writes the unique ids overlapping the rectangle into `out` (from index 1) and returns the count.
	Entries beyond the count are stale and must be ignored.
]]
function SpatialHash.Query(
	hash: SpatialHash,
	minX: number,
	minZ: number,
	maxX: number,
	maxZ: number,
	out: { number }
): number
	local size = hash.CellSize
	local buckets = hash._buckets
	local stamps = hash._stamps
	local stamp = hash._stamp + 1
	hash._stamp = stamp
	local count = 0
	for ix = cellIndex(minX, size), cellIndex(maxX, size) do
		for iz = cellIndex(minZ, size), cellIndex(maxZ, size) do
			local bucket = buckets[(ix + KEY_OFFSET) * KEY_STRIDE + (iz + KEY_OFFSET)]
			if bucket ~= nil then
				for _, id in bucket do
					if stamps[id] ~= stamp then
						stamps[id] = stamp
						count += 1
						out[count] = id
					end
				end
			end
		end
	end
	return count
end

return SpatialHash
