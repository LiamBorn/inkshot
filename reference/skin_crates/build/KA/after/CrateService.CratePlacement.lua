--!strict
--[[
	CrateService/CratePlacement — where the crates of one opening land on the lobby plate (skin crates build, helper B,
	2026-10-12; build/CONTRACT.md §4 "Open" step 3, §3 Origin / Yaw / Pos). Pure apart from plateWorld(), which reads
	Workspace with raycasts and box queries (never creates instances).

	Frame: CrateMath.layout gives offsets in the OPENER's frame (X = the opener's right, Z = the opener's forward).
	Yaw is the opener's facing: forward = CFrame.fromOrientation(0, Yaw, 0).LookVector (the client uses the same).

	  CratePlacement.yawOf(look) -> number              Yaw of a look vector (flattened; 0 when it points straight up)
	  CratePlacement.axes(yaw) -> (right, forward)       unit vectors on the ground
	  CratePlacement.toWorld(origin, yaw, offset) -> Vector3   a layout offset at the opener (same height as origin)
	  CratePlacement.feet(rootPosition, world, feetDrop) -> Vector3   the opener's feet on the floor under the root
	  CratePlacement.place(origin, yaw, count, world, crateId?) -> ({ Vector3 }, { boolean })
	      each slot's floor point, in slot index order (CrateMath.layout(count, crateId)), and whether it was moved. A slot stays where
	      the layout puts it unless it misses the floor, lands on a ledge / stair / ramp (floor more than MaxStep studs
	      above or below the opener's), overlaps something solid (pillar, step, curb: World.Blocked), leaves the plate
	      (World.Inside) or comes closer than minGap to a crate already placed (or minOpener to the opener). Then it is
	      PULLED toward the opener (Scales), and only if no pulled spot fits, also swung around the opener (Nudges,
	      degrees; as far as behind them). Slots are placed in drop order (CrateMath.dropOrder): the middle ones get the
	      first pick. No spot on the opener's level (ten crates opened on the ledge): the same search on any floor
	      level. Still nothing: the most pulled spot at the opener's floor height.
	  CratePlacement.plateWorld(plate, options?) -> World    the real plate: rays and boxes against every child of
	      Workspace.LobbyPlate except its Walkers folder (Decor and the invisible walls have CanQuery off).

	World = { Floor(x, z, topY) -> number?  (the floor height under x, z, searched down from topY),
	          Blocked(floorPoint, box?) -> boolean, Inside(floorPoint) -> boolean }

	(Koi Crate, helper KA, 2026-10-12; build/KOI_CONTRACT.md) the spacing comes from the crate's size,
	CrateMath.footprint(crateId, count) (studs across), so a bigger crate (the Koi Crate) gets more room:
	  CratePlacement.minGap(crateId?, count)    max(MinGap, footprint + GapMargin)   between two crates' centres
	  CratePlacement.minOpener(crateId?, count) max(MinOpener, footprint / 2 + OpenerRoom)   from the opener's feet
	  CratePlacement.boxOf(crateId?, count)     the Blocked box: footprint + BoxMargin across (at least Footprint)
	Default crates (footprint 3.4 / 3.2 / 2.9) get exactly MinGap 3.5 (whenever two crates exist), MinOpener 3.5 and
	Footprint, as before.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)

export type World = {
	Floor: (x: number, z: number, topY: number) -> number?,
	Blocked: (floorPoint: Vector3, box: Vector3?) -> boolean, -- box: the crate's (boxOf), default Footprint
	Inside: (floorPoint: Vector3) -> boolean,
}

export type PlateOptions = {
	WalkersName: string?, -- default "Walkers"
	Center: Vector3?, -- the plate's floor centre (default: the plate's pivot)
	Radius: number?, -- the walkable radius (default: none, Inside always true)
	EdgeMargin: number?, -- studs kept from the edge (default 3.2)
}

local CratePlacement = {}

CratePlacement.MaxStep = 1.5 -- studs: a floor higher / lower than the opener's by more is a ledge or a stair
CratePlacement.MinGap = 3.5 -- studs between two crates' centres (a crate body is 3.4 wide; the layout's closest pair is 3.7)
CratePlacement.MinOpener = 3.5 -- studs between a crate and the opener's feet
CratePlacement.GapMargin = 0.3 -- (Koi) studs between two crate bodies (Koi 2-3 crates: 5.42 apart; their layout pair is 5.47)
CratePlacement.OpenerRoom = 1.5 -- (Koi) studs from a crate's side to the opener's feet
CratePlacement.BoxMargin = 0.8 -- (Koi) the Blocked box is this much wider than the crate (Footprint 4.2 = 3.4 + 0.8)
CratePlacement.Scales = table.freeze({ 1, 0.9, 0.8, 0.7, 0.6, 0.5, 0.42 })
CratePlacement.Nudges = table.freeze({ 0, 14, -14, 28, -28, 42, -42, 60, -60, 80, -80, 100, -100, 125, -125, 150, -150, 180 })
CratePlacement.Footprint = Vector3.new(4.2, 2.6, 4.2) -- the box a landed crate needs (any spin)
CratePlacement.Clearance = 0.3 -- the box starts this far above the floor point
CratePlacement.SearchUp = 6 -- studs above the opener's feet the floor search starts
CratePlacement.SearchDepth = 48

function CratePlacement.yawOf(look: Vector3): number
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-4 then
		return 0
	end
	flat = flat.Unit
	return math.atan2(-flat.X, -flat.Z)
end

function CratePlacement.axes(yaw: number): (Vector3, Vector3)
	local frame = CFrame.fromOrientation(0, yaw, 0)
	return frame.RightVector, frame.LookVector
end

function CratePlacement.toWorld(origin: Vector3, yaw: number, offset: Vector3): Vector3
	local right, forward = CratePlacement.axes(yaw)
	return origin + right * offset.X + forward * offset.Z
end

function CratePlacement.feet(rootPosition: Vector3, world: World, feetDrop: number): Vector3
	local floor = world.Floor(rootPosition.X, rootPosition.Z, rootPosition.Y)
	if floor ~= nil and rootPosition.Y - floor <= feetDrop + 40 then
		return Vector3.new(rootPosition.X, floor, rootPosition.Z)
	end
	return rootPosition - Vector3.new(0, feetDrop, 0)
end

-- (Koi) the least distance between two crates' centres of this opening.
function CratePlacement.minGap(crateId: string?, count: number): number
	return math.max(CratePlacement.MinGap, CrateMath.footprint(crateId, count) + CratePlacement.GapMargin)
end

-- (Koi) the least distance between a crate's centre and the opener's feet.
function CratePlacement.minOpener(crateId: string?, count: number): number
	return math.max(CratePlacement.MinOpener, CrateMath.footprint(crateId, count) / 2 + CratePlacement.OpenerRoom)
end

-- (Koi) the box a landed crate needs (any spin): Footprint, wider for a bigger crate.
function CratePlacement.boxOf(crateId: string?, count: number): Vector3
	local footprint = CratePlacement.Footprint
	local across = CrateMath.footprint(crateId, count) + CratePlacement.BoxMargin
	return Vector3.new(math.max(across, footprint.X), footprint.Y, math.max(across, footprint.Z))
end

local function rotate(offset: Vector3, degrees: number): Vector3
	if degrees == 0 then
		return offset
	end
	local a = math.rad(degrees)
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(offset.X * c + offset.Z * s, 0, -offset.X * s + offset.Z * c)
end

local function flatDistance(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- How one opening's crates are spaced (minGap / minOpener / boxOf for its crate and count).
type Spacing = { Gap: number, Opener: number, Box: Vector3 }

-- The floor point for `flat` (x, z) when a crate fits there, else nil. `anyHeight`: any floor level will do.
local function fits(flat: Vector3, origin: Vector3, world: World, placed: { Vector3 }, anyHeight: boolean, spacing: Spacing): Vector3?
	if flatDistance(flat, origin) < spacing.Opener then
		return nil
	end
	for _, other in placed do
		if flatDistance(flat, other) < spacing.Gap then
			return nil
		end
	end
	if not world.Inside(flat) then
		return nil
	end
	local floor = world.Floor(flat.X, flat.Z, origin.Y + CratePlacement.SearchUp)
	if floor == nil or (not anyHeight and math.abs(floor - origin.Y) > CratePlacement.MaxStep) then
		return nil
	end
	local point = Vector3.new(flat.X, floor, flat.Z)
	if world.Blocked(point, spacing.Box) then
		return nil
	end
	return point
end

-- The first spot that fits for a slot: pulled toward the opener first, then swung around them. (point, moved)
local function search(origin: Vector3, yaw: number, offset: Vector3, world: World, placed: { Vector3 }, anyHeight: boolean, spacing: Spacing): (Vector3?, boolean)
	local first = true
	for _, nudge in CratePlacement.Nudges do
		local turned = rotate(offset, nudge)
		for _, scale in CratePlacement.Scales do
			local point = fits(CratePlacement.toWorld(origin, yaw, turned * scale), origin, world, placed, anyHeight, spacing)
			if point ~= nil then
				return point, not first
			end
			first = false
		end
	end
	return nil, true
end

function CratePlacement.place(origin: Vector3, yaw: number, count: number, world: World, crateId: string?): ({ Vector3 }, { boolean })
	local layout = CrateMath.layout(count, crateId)
	local spacing: Spacing = {
		Gap = CratePlacement.minGap(crateId, count),
		Opener = CratePlacement.minOpener(crateId, count),
		Box = CratePlacement.boxOf(crateId, count),
	}
	local positions: { Vector3 } = {}
	local moved: { boolean } = {}
	local placed: { Vector3 } = {}
	local lastScale = CratePlacement.Scales[#CratePlacement.Scales]
	for _, slot in CrateMath.dropOrder(count, crateId) do
		local offset = layout[slot]
		local point, wasMoved = search(origin, yaw, offset, world, placed, false, spacing)
		if point == nil then
			-- no room on the opener's level (e.g. ten crates opened on the ledge): any floor level, then the last resort
			point, wasMoved = search(origin, yaw, offset, world, placed, true, spacing)
		end
		local final = point or CratePlacement.toWorld(origin, yaw, offset * lastScale)
		positions[slot] = final
		moved[slot] = wasMoved or point == nil
		table.insert(placed, final)
	end
	return positions, moved
end

function CratePlacement.plateWorld(plate: Instance, options: PlateOptions?): World
	local opts: PlateOptions = options or {}
	local walkersName = opts.WalkersName or "Walkers"
	local include: { Instance } = {}
	for _, child in plate:GetChildren() do
		if child.Name ~= walkersName then
			table.insert(include, child)
		end
	end
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Include
	rays.FilterDescendantsInstances = include
	local boxes = OverlapParams.new()
	boxes.FilterType = Enum.RaycastFilterType.Include
	boxes.FilterDescendantsInstances = include
	local center: Vector3 = opts.Center or (if plate:IsA("Model") then plate:GetPivot().Position else Vector3.zero)
	local radius = opts.Radius
	local margin = opts.EdgeMargin or 3.2
	local footprint = CratePlacement.Footprint
	local lift = Vector3.new(0, CratePlacement.Clearance + footprint.Y / 2, 0)

	return {
		Floor = function(x: number, z: number, topY: number): number?
			local hit = Workspace:Raycast(Vector3.new(x, topY, z), Vector3.new(0, -CratePlacement.SearchDepth, 0), rays)
			return if hit ~= nil then hit.Position.Y else nil
		end,
		Blocked = function(point: Vector3, box: Vector3?): boolean
			local size = box or footprint
			local up = if box == nil then lift else Vector3.new(0, CratePlacement.Clearance + size.Y / 2, 0)
			for _, part in Workspace:GetPartBoundsInBox(CFrame.new(point + up), size, boxes) do
				if part.CanCollide then
					return true
				end
			end
			return false
		end,
		Inside = function(point: Vector3): boolean
			if radius == nil then
				return true
			end
			return flatDistance(point, center) <= radius - margin
		end,
	}
end

return table.freeze(CratePlacement)
