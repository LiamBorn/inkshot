--!strict
--[[
	MapSpatialIndex — a uniform XZ hash over shapes (INKWAVE uses the same idea: a 4 m block hash,
	53b9aa3 src/world/level.js), so point and box queries against a map's pieces touch only the
	few pieces nearby. Queries return unique shape indices; pass your own `out` table when queries
	nest.
	Owner: Chat 16.
]]

local MapGeometry = require(script.Parent.MapGeometry)

type Shape = MapGeometry.Shape

local MapSpatialIndex = {}

export type Index = {
	CellSize: number,
	Cells: { [number]: { number } },
	Stamp: { [number]: number },
	Counter: number,
	Scratch: { number },
	Shapes: { Shape },
}

local DEFAULT_CELL = 16

local function key(cx: number, cz: number): number
	return (cx + 4096) * 8192 + (cz + 4096)
end

function MapSpatialIndex.new(shapes: { Shape }, cellSize: number?): Index
	local size = cellSize or DEFAULT_CELL
	local cells: { [number]: { number } } = {}
	for index, shape in shapes do
		for cx = math.floor(shape.Min.X / size), math.floor(shape.Max.X / size) do
			for cz = math.floor(shape.Min.Z / size), math.floor(shape.Max.Z / size) do
				local k = key(cx, cz)
				local list = cells[k]
				if list == nil then
					list = {}
					cells[k] = list
				end
				table.insert(list, index)
			end
		end
	end
	return { CellSize = size, Cells = cells, Stamp = {}, Counter = 0, Scratch = {}, Shapes = shapes }
end

--[[
	Unique indices of shapes whose hash cells overlap the XZ rectangle. Without `out`, the result
	is the index's shared scratch table (valid until the next query).
]]
function MapSpatialIndex.query(index: Index, minX: number, minZ: number, maxX: number, maxZ: number, out: { number }?): { number }
	local result = out or index.Scratch
	table.clear(result)
	index.Counter += 1
	local stamp = index.Counter
	local size = index.CellSize
	for cx = math.floor(minX / size), math.floor(maxX / size) do
		for cz = math.floor(minZ / size), math.floor(maxZ / size) do
			local list = index.Cells[key(cx, cz)]
			if list then
				for _, shapeIndex in list do
					if index.Stamp[shapeIndex] ~= stamp then
						index.Stamp[shapeIndex] = stamp
						table.insert(result, shapeIndex)
					end
				end
			end
		end
	end
	return result
end

--[[
	First shape (index) that contains `point` (with `pad`, see MapGeometry.contains), skipping
	`exclude`; 0 when none.
]]
function MapSpatialIndex.findContaining(index: Index, point: Vector3, pad: number?, exclude: number?): number
	for _, shapeIndex in MapSpatialIndex.query(index, point.X, point.Z, point.X, point.Z) do
		if shapeIndex ~= exclude and MapGeometry.contains(index.Shapes[shapeIndex], point, pad) then
			return shapeIndex
		end
	end
	return 0
end

return MapSpatialIndex
