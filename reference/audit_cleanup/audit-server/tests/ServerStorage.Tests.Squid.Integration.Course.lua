--!strict
--[[
	Course — the squid milestone course on the live SpecArena (Workspace.ActiveMap), painted through
	the REAL PaintService (live services only: require it inside the game VM, e.g. from specs run by
	Server.DevBridge:Invoke("RunTests", ...)).

	West of the CenterTower, along the tower's centre line: a neutral run-up, an own-ink strip on the
	floor up to the tower's west face, and that face painted from the floor to just below the top, so
	a squid can run -> dive -> swim -> climb -> ledge pop onto the top -> emerge.
	Owner: Chat 06 (test helper, not a spec).
]]

local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local PaintService = require(ServerScriptService.Server.Services.PaintService)
local TurfGridService = require(ServerScriptService.Server.Services.TurfGridService)

export type Geometry = {
	Map: Instance,
	FloorY: number,
	WallX: number, -- the tower's west face (normal -X)
	TopY: number,
	CenterZ: number,
	Start: Vector3, -- feet position of the run-up start
	InkStartX: number, -- the floor ink strip starts here and runs to the wall
}

local Course = {}

local SPLAT_RADIUS = 4
local SPLAT_STEP = 2.5

local function findPart(map: Instance, name: string): BasePart?
	local part = map:FindFirstChild(name, true)
	return if part ~= nil and part:IsA("BasePart") then part else nil
end

-- The course geometry, or nil (with a reason) when the live arena is not loaded.
function Course.Find(): (Geometry?, string?)
	local map = Workspace:FindFirstChild("ActiveMap")
	if map == nil then
		return nil, "no Workspace.ActiveMap"
	end
	local tower = findPart(map, "CenterTower")
	local floor = findPart(map, "Floor")
	if tower == nil or floor == nil then
		return nil, "ActiveMap is not the SpecArena (no CenterTower / Floor)"
	end
	if #TurfGridService:GetSurfaces() == 0 then
		return nil, "no registered paint surfaces"
	end
	local floorY = floor.Position.Y + floor.Size.Y / 2
	local wallX = tower.Position.X - tower.Size.X / 2
	return {
		Map = map,
		FloorY = floorY,
		WallX = wallX,
		TopY = tower.Position.Y + tower.Size.Y / 2,
		CenterZ = tower.Position.Z,
		Start = Vector3.new(wallX - 38, floorY, tower.Position.Z),
		InkStartX = wallX - 28,
	},
		nil
end

local function splat(owner: number, position: Vector3, normal: Vector3)
	PaintService:Paint(
		{ OwnerId = owner, CombatantId = nil, Kind = "System" },
		{ Position = position, Radius = SPLAT_RADIUS, Normal = normal }
	)
end

-- Paints the floor strip and the wall for `owner`.
function Course.Paint(geometry: Geometry, owner: number)
	local x = geometry.InkStartX
	while x <= geometry.WallX + 0.5 do
		splat(owner, Vector3.new(x, geometry.FloorY, geometry.CenterZ), Vector3.yAxis)
		x += SPLAT_STEP
	end
	local y = geometry.FloorY + 1
	while y <= geometry.TopY - 1 do
		splat(owner, Vector3.new(geometry.WallX, y, geometry.CenterZ), -Vector3.xAxis)
		y += SPLAT_STEP
	end
end

-- Paints a floor patch (radius ~6) centred at `center` for `owner` (enemy-ink tests).
function Course.PaintPatch(center: Vector3, owner: number)
	for dx = -3, 3, 3 do
		for dz = -3, 3, 3 do
			splat(owner, center + Vector3.new(dx, 0, dz), Vector3.yAxis)
		end
	end
end

-- Paints one floor splat / one wall splat (small fixtures).
function Course.PaintAt(position: Vector3, normal: Vector3, owner: number)
	splat(owner, position, normal)
end

-- A hostile owner id for `owner` (team modes use 1 and 2).
function Course.EnemyOf(owner: number): number
	return if owner == 1 then 2 else 1
end

-- Removes all paint (a new paint session; clients get PaintReset + a snapshot).
function Course.Clear()
	TurfGridService:ResetPaint()
end

return Course
