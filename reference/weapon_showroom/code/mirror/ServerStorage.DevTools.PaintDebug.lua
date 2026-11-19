--!strict
--[[
	PaintDebug — renders the GAMEPLAY paint grid (TurfGrid cells) for a region, for debugging only.
	Never used in normal play: it creates one thin anchored Part per cell under Workspace.PaintDebug.

	Usage (Edit mode or a playtest's Server datamodel, via execute_luau):
		local PaintDebug = require(game.ServerStorage.DevTools.PaintDebug)
		local grid = PaintDebug.FindServerGrid()             -- running TurfGridService grid (playtest)
		PaintDebug.Show(grid, Vector3.new(0, 0, -40), 12)     -- cells within 12 studs
		print(PaintDebug.Describe(grid))
		PaintDebug.Clear()
	Colours: ReplicatedStorage.PaintOwners.<OwnerId> when present, else a fixed palette; neutral cells
	are pale and translucent (ShowNeutral), dead cells dark, void cells are not drawn.
	Owner: Chat 04.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)

type TurfGrid = TurfGrid.TurfGrid

export type ShowOptions = {
	Parent: Instance?, -- default Workspace
	Lift: number?, -- studs above the face (default 0.06)
	ShowNeutral: boolean?, -- draw unpainted cells (default true)
	ShowDead: boolean?, -- draw dead cells (default true)
	MaxCells: number?, -- safety cap (default 6000)
}

local FOLDER_NAME = "PaintDebug"

local PALETTE = {
	Color3.fromRGB(255, 140, 26),
	Color3.fromRGB(41, 98, 255),
	Color3.fromRGB(46, 204, 64),
	Color3.fromRGB(220, 50, 160),
	Color3.fromRGB(250, 220, 30),
	Color3.fromRGB(20, 200, 210),
}
local NEUTRAL_COLOR = Color3.fromRGB(235, 235, 240)
local DEAD_COLOR = Color3.fromRGB(25, 25, 30)

local PaintDebug = {}

local function ownerColor(owner: number): Color3
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	local value = folder and folder:FindFirstChild(tostring(owner))
	if value ~= nil and value:IsA("Color3Value") then
		return value.Value
	end
	return PALETTE[(owner - 1) % #PALETTE + 1]
end

-- The running server grid (playtest Server datamodel), or nil in Edit mode.
function PaintDebug.FindServerGrid(): TurfGrid?
	local server = ServerScriptService:FindFirstChild("Server")
	local services = server and server:FindFirstChild("Services")
	local module = services and services:FindFirstChild("TurfGridService")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local service = (require :: any)(module)
	return if type(service) == "table" and type(service.GetGrid) == "function" then service:GetGrid() else nil
end

-- Removes the debug cells.
function PaintDebug.Clear(parent: Instance?)
	local folder = (parent or Workspace):FindFirstChild(FOLDER_NAME)
	if folder ~= nil then
		folder:Destroy()
	end
end

--[[
	Draws every cell whose centre is within `radius` studs of `center` (all registered surfaces).
	Replaces a previous drawing. Returns the folder and the number of cells drawn.
]]
function PaintDebug.Show(grid: TurfGrid, center: Vector3, radius: number, options: ShowOptions?): (Folder, number)
	local opts: ShowOptions = options or {}
	local parent = opts.Parent or Workspace
	local lift = opts.Lift or 0.06
	local showNeutral = opts.ShowNeutral ~= false
	local showDead = opts.ShowDead ~= false
	local maxCells = opts.MaxCells or 6000
	PaintDebug.Clear(parent)
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	local drawn = 0
	local radius2 = radius * radius
	for _, surface in grid:GetSurfaces() do
		local frame = surface.Frame
		local u, v = frame.RightVector, frame.UpVector
		local cellU, cellV = surface.SizeU / surface.CellsU, surface.SizeV / surface.CellsV
		-- the face rectangle's closest point to the centre decides whether to scan it at all
		local rel = center - frame.Position
		local lu = math.clamp(rel:Dot(u), 0, surface.SizeU)
		local lv = math.clamp(rel:Dot(v), 0, surface.SizeV)
		local closest = frame.Position + u * lu + v * lv
		if (closest - center).Magnitude > radius then
			continue
		end
		for j = 0, surface.CellsV - 1 do
			for i = 0, surface.CellsU - 1 do
				local owner, dead, void = grid:GetCellState(surface.Id, i, j)
				if void or (dead and not showDead) or (owner == 0 and not dead and not showNeutral) then
					continue
				end
				local position = grid:GetCellCenter(surface.Id, i, j, lift)
				local offset = position - center
				if offset:Dot(offset) > radius2 then
					continue
				end
				if drawn >= maxCells then
					break
				end
				local cell = Instance.new("Part")
				cell.Name = string.format("S%d_%d_%d_o%d", surface.Id, i, j, owner)
				cell.Anchored = true
				cell.CanCollide = false
				cell.CanQuery = false
				cell.CanTouch = false
				cell.CastShadow = false
				cell.Material = Enum.Material.SmoothPlastic
				cell.Size = Vector3.new(cellU * 0.9, cellV * 0.9, 0.06)
				cell.CFrame = CFrame.fromMatrix(position, u, v, surface.Normal)
				if dead then
					cell.Color = DEAD_COLOR
					cell.Transparency = 0.35
				elseif owner == 0 then
					cell.Color = NEUTRAL_COLOR
					cell.Transparency = 0.75
				else
					cell.Color = ownerColor(owner)
					cell.Transparency = 0.1
				end
				cell.Parent = folder
				drawn += 1
			end
		end
	end
	folder:SetAttribute("Cells", drawn)
	folder.Parent = parent
	return folder, drawn
end

-- A text summary: surfaces (id, part, face, kind, cells, dead, void) and coverage.
function PaintDebug.Describe(grid: TurfGrid): string
	local lines = {
		string.format(
			"TurfGrid: %d surfaces, %d cells, %d scoreable, hash %08x, layout %08x, geometry %08x",
			grid:GetSurfaceCount(),
			grid:GetTotalCells(),
			grid:GetTotalScoreableCells(),
			grid:GetHash(),
			grid:GetLayoutHash(),
			grid:GetGeometryHash()
		),
	}
	for _, surface in grid:GetSurfaces() do
		local cells, dead, void = grid:GetSurfaceCellCounts(surface.Id)
		table.insert(
			lines,
			string.format(
				"  #%d %s.%s %s%s%s %dx%d cells=%d dead=%d void=%d",
				surface.Id,
				surface.Part.Name,
				surface.Face.Name,
				surface.Kind,
				if surface.Scoreable then " scoreable" else "",
				if surface.WallSwimmable then " swim" else "",
				surface.CellsU,
				surface.CellsV,
				cells,
				dead,
				void
			)
		)
	end
	local coverage = grid:GetCoverage()
	local parts = {}
	for owner, cells in coverage.ByOwner do
		table.insert(parts, string.format("%d=%d", owner, cells))
	end
	table.sort(parts)
	table.insert(lines, "coverage: total " .. coverage.TotalScoreableCells .. " | " .. table.concat(parts, " "))
	return table.concat(lines, "\n")
end

return PaintDebug
