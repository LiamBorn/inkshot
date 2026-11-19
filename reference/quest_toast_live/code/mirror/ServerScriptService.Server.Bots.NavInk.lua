--!strict
--[[
	NavInk — the gameplay ink under every nav node, for ink-aware routing (ours; INKWAVE's A* ignores
	ink): each node is bound once to the TurfGrid cell under it (surface id + cell), and the owners are
	refreshed incrementally (a slice of nodes per call), so path costs read a plain array.

	EdgeCost(ownerId) returns a PathFinder hook: stepping onto enemy ink costs Nav.EnemyInkCost extra
	studs, a step between two own-inked nodes costs Nav.OwnInkScale of its length (squids swim there at
	twice the run speed).
	The grid is injected (TurfGridService:GetGrid() in the game, a fake in specs): it needs
	GetOwnerAt(position, normal, maxDistance) -> { OwnerId, SurfaceId? }, WorldToCell(surfaceId,
	position) -> (i, j) and GetCellOwner(surfaceId, i, j) -> owner.
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local NavGrid = require(script.Parent.NavGrid)

local NAV = BotConfig.Nav
local UP = Vector3.yAxis
local BIND_DISTANCE = 1.5

export type GridLike = {
	GetOwnerAt: (self: any, position: Vector3, normal: Vector3?, maxDistance: number?) -> { OwnerId: number, SurfaceId: number? },
	WorldToCell: (self: any, surfaceId: number, position: Vector3) -> (number, number),
	GetCellOwner: (self: any, surfaceId: number, i: number, j: number) -> number,
}

export type NavInk = {
	Graph: NavGrid.Graph,
	Owners: { number }, -- node -> last known owner (0 neutral / unbound)
	_grid: GridLike,
	_surface: { number }, -- node -> surface id (0 = none)
	_cellI: { number },
	_cellJ: { number },
	_bound: number, -- nodes bound so far (binding is incremental too)
	_cursor: number, -- next node to refresh
}

local NavInkModule = {}

function NavInkModule.new(graph: NavGrid.Graph, grid: GridLike): NavInk
	local count = graph.Count
	return {
		Graph = graph,
		Owners = table.create(count, 0),
		_grid = grid,
		_surface = table.create(count, 0),
		_cellI = table.create(count, 0),
		_cellJ = table.create(count, 0),
		_bound = 0,
		_cursor = 1,
	}
end

--[[
	Binds up to `bindBudget` nodes to their cells (the first pass, a face search per node), or once
	every node is bound refreshes up to `refreshBudget` owners (one buffer read each). Returns the
	number of nodes processed.
]]
function NavInkModule.Update(ink: NavInk, bindBudget: number, refreshBudget: number?): number
	local graph = ink.Graph
	local count = graph.Count
	if count == 0 then
		return 0
	end
	local grid = ink._grid
	local processed = 0
	local budget = bindBudget
	while processed < budget and ink._bound < count do
		local id = ink._bound + 1
		ink._bound = id
		processed += 1
		local position = NavGrid.Position(graph, id)
		local ok, sample = pcall(grid.GetOwnerAt, grid, position, UP, BIND_DISTANCE)
		if ok and sample ~= nil and sample.SurfaceId ~= nil then
			local surfaceId = sample.SurfaceId :: number
			local cellOk, i, j = pcall(grid.WorldToCell, grid, surfaceId, position)
			if cellOk then
				ink._surface[id] = surfaceId
				ink._cellI[id] = i
				ink._cellJ[id] = j
				ink.Owners[id] = sample.OwnerId
			end
		end
	end
	if ink._bound < count then
		return processed -- still binding: the refresh starts once every node has its cell
	end
	budget = refreshBudget or bindBudget
	while processed < budget do
		local id = ink._cursor
		ink._cursor = if id >= count then 1 else id + 1
		processed += 1
		local surfaceId = ink._surface[id]
		if surfaceId ~= 0 then
			local ok, owner = pcall(grid.GetCellOwner, grid, surfaceId, ink._cellI[id], ink._cellJ[id])
			ink.Owners[id] = if ok then owner else 0
		end
		if processed >= count then
			break
		end
	end
	return processed
end

-- True once every node has been bound to its cell.
function NavInkModule.IsBound(ink: NavInk): boolean
	return ink._bound >= ink.Graph.Count
end

-- Re-reads one node now (cheap; used for the few nodes a decision needs to be exact about).
function NavInkModule.OwnerOf(ink: NavInk, id: number): number
	local surfaceId = ink._surface[id]
	if surfaceId == nil or surfaceId == 0 then
		return 0
	end
	local ok, owner = pcall(ink._grid.GetCellOwner, ink._grid, surfaceId, ink._cellI[id], ink._cellJ[id])
	if ok then
		ink.Owners[id] = owner
		return owner
	end
	return 0
end

-- PathFinder edge-cost hook for a combatant owning `ownerId` ink.
function NavInkModule.EdgeCost(ink: NavInk, ownerId: number): (from: number, to: number, baseCost: number) -> number
	local owners = ink.Owners
	local enemyCost = NAV.EnemyInkCost
	local ownScale = NAV.OwnInkScale
	return function(from: number, to: number, baseCost: number): number
		local owner = owners[to]
		if owner ~= 0 and owner ~= ownerId then
			return baseCost + enemyCost
		end
		if owner == ownerId and owners[from] == ownerId then
			return baseCost * ownScale
		end
		return baseCost
	end
end

return table.freeze(NavInkModule)
