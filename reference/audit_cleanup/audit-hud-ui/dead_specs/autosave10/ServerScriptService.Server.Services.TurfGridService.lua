--!strict
--[[
	TurfGridService — the authoritative gameplay paint grid (Documentation/PAINT_API.md,
	CONTRACTS.md §6). Registers a map's PaintSurface parts, applies quantised SplatRecords (only
	PaintService calls ApplyRecord), answers ownership queries and computes turf coverage. The grid
	itself is the shared class Shared/Paint/TurfGrid, so the client replica runs identical code.

	Sessions: every ResetPaint / RegisterMap / ClearSurfaces starts a new paint session (SessionChanged),
	which PaintService turns into PaintReset + a fresh snapshot for clients.

	Map wiring: MapService.MapLoaded -> RegisterMap(map); MapService.MapUnloading -> ClearSurfaces()
	(only when the unloading map is the registered one). Start also registers a map that MapService
	loaded before these connections existed.

	(admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N14) FillOwners(ownerId): every
	registered cell (void cells stay neutral) becomes that owner's (team modes: the TeamId), through TurfGrid.LoadOwners
	(coverage counts and hash rebuilt), then a new paint session (reason "Filled"): PaintService sends PaintReset + the
	full snapshot like after any reset, so clients and the turf count follow. Projectiles in flight are dropped, as at
	every session change.

	Owner: Chat 04.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig) -- (admin dashboard 2026-10-14) MaxOwnerId
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local MapService = require(script.Parent.MapService)

type SplatRecord = PaintTypes.SplatRecord
type SplatResult = PaintTypes.SplatResult
type PaintSample = PaintTypes.PaintSample
type PaintSurface = PaintTypes.PaintSurface
type TurfCoverage = PaintTypes.TurfCoverage
type TurfGrid = TurfGrid.TurfGrid
type Signal<T...> = Core.Signal<T...>

local log = Log.new("TurfGridService")

local TurfGridService = {
	Name = "TurfGridService",
	Dependencies = { "MapService" },

	SurfacesRegistered = Signal.new() :: Signal<number>,
	CellsChanged = Signal.new() :: Signal<SplatRecord, SplatResult>,
	-- Additive: (session, reason) after every ResetPaint / RegisterMap / ClearSurfaces.
	SessionChanged = Signal.new() :: Signal<number, string>,
}

local grid: TurfGrid = TurfGrid.new()
local session = 0
local mapConnections: { Core.Connection } = {}

local function newSession(reason: string)
	session += 1
	TurfGridService.SessionChanged:Fire(session, reason)
end

function TurfGridService:Init()
	grid = TurfGrid.new()
	session = 0
	for _, connection in mapConnections do
		connection:Disconnect()
	end
	mapConnections = {
		MapService.MapLoaded:Connect(function(_mapId: string, map: Model)
			TurfGridService:RegisterMap(map)
		end),
		MapService.MapUnloading:Connect(function(_mapId: string, map: Model)
			-- runs while the map is still in place; must not yield (MapService destroys it next)
			if grid:GetRoot() == map then
				TurfGridService:ClearSurfaces()
			end
		end),
	}
end

function TurfGridService:Start()
	-- A map loaded before our connections existed (or by a service that boots earlier).
	local active = MapService:GetActiveMap()
	if active ~= nil and grid:GetRoot() ~= active then
		TurfGridService:RegisterMap(active)
	end
end

--[[
	Registers every PaintSurface-tagged part inside `map`, replacing the previous registration and
	clearing all paint (new session). Returns the number of registered surfaces.
]]
function TurfGridService:RegisterMap(map: Model): number
	if typeof(map) ~= "Instance" then
		error("TurfGridService:RegisterMap: map must be an Instance", 2)
	end
	-- Client replicas rebuild the grid from their own copy of the map, so they need all of it.
	if Workspace.StreamingEnabled and map:IsA("Model") and map:IsDescendantOf(Workspace) then
		local model = map :: Model
		if model.ModelStreamingMode ~= Enum.ModelStreamingMode.Persistent then
			model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			log:Info("%s.ModelStreamingMode set to Persistent (client paint replicas need the whole map)", map:GetFullName())
		end
	end
	local started = os.clock()
	local count = grid:RegisterMap(map)
	for _, warning in grid:GetWarnings() do
		log:Warn("%s", warning)
	end
	log:Info(
		"registered %d surfaces from %s: %d cells, %d scoreable, layout %08x (%.1f ms)",
		count,
		map:GetFullName(),
		grid:GetTotalCells(),
		grid:GetTotalScoreableCells(),
		grid:GetLayoutHash(),
		(os.clock() - started) * 1000
	)
	TurfGridService.SurfacesRegistered:Fire(count)
	newSession("MapRegistered")
	return count
end

-- Removes every surface (no map). New session.
function TurfGridService:ClearSurfaces()
	grid:Clear()
	TurfGridService.SurfacesRegistered:Fire(0)
	newSession("SurfacesCleared")
end

-- All paint neutral, surfaces kept. New session.
function TurfGridService:ResetPaint()
	grid:ResetOwners()
	newSession("Reset")
end

--[[
	(+, admin dashboard 2026-10-14, match helper) Paints every registered cell `ownerId`'s (an integer 0..MaxOwnerId; team
	modes paint with the TeamId; 0 = neutral). Void cells stay neutral. New session ("Filled"), so clients get the
	snapshot and the coverage (turf count) follows. Returns how many cells changed owner (0 without a map: no session).
]]
function TurfGridService:FillOwners(ownerId: number): number
	if type(ownerId) ~= "number" or ownerId % 1 ~= 0 or ownerId < 0 or ownerId > PaintConfig.MaxOwnerId then
		error("TurfGridService:FillOwners: ownerId must be an integer 0.." .. tostring(PaintConfig.MaxOwnerId), 2)
	end
	local total = grid:GetTotalCells()
	if total <= 0 then
		return 0
	end
	local before = buffer.create(total)
	buffer.copy(before, 0, grid:GetOwnersBuffer(), 0, total)
	local filled = buffer.create(total)
	buffer.fill(filled, 0, ownerId, total)
	grid:LoadOwners(filled) -- void cells forced neutral; counts, hash and version rebuilt
	local after = grid:GetOwnersBuffer()
	local changed = 0
	for k = 0, total - 1 do
		if buffer.readu8(before, k) ~= buffer.readu8(after, k) then
			changed += 1
		end
	end
	log:Info("filled with owner %d: %d of %d cells changed", ownerId, changed, total)
	newSession("Filled")
	return changed
end

function TurfGridService:GetSession(): number
	return session
end

-- PaintService is the only caller. Fires CellsChanged when any cell changed owner.
function TurfGridService:ApplyRecord(record: SplatRecord): SplatResult
	local result = grid:ApplyRecord(record)
	if result.CellsChanged > 0 then
		TurfGridService.CellsChanged:Fire(record, result)
	end
	return result
end

function TurfGridService:GetOwnerAt(position: Vector3, normal: Vector3?, maxDistance: number?): PaintSample
	return grid:GetOwnerAt(position, normal, maxDistance)
end

function TurfGridService:GetOwnerOnSurface(part: BasePart, position: Vector3, normal: Vector3): PaintSample
	return grid:GetOwnerOnSurface(part, position, normal)
end

function TurfGridService:GetCoverage(): TurfCoverage
	return grid:GetCoverage()
end

function TurfGridService:GetSurfaces(): { PaintSurface }
	return grid:GetSurfaces()
end

function TurfGridService:GetSurface(id: number): PaintSurface?
	return grid:GetSurface(id)
end

-- Encoded ownership of every surface (PaintCodec snapshot format).
function TurfGridService:ExportSnapshot(): buffer
	return PaintCodec.EncodeSnapshot(grid)
end

------------------------------------------------------------------------------------------------
-- Additive API (documented in Documentation/handoffs/04-turfgrid.md)
------------------------------------------------------------------------------------------------

-- The live grid (read-only use: DevTools, tactical map data, tests).
function TurfGridService:GetGrid(): TurfGrid
	return grid
end

-- Incremental hash of all ownership (compare with a client replica's PaintController:GetGridHash()).
function TurfGridService:GetGridHash(): number
	return grid:GetHash()
end

function TurfGridService:GetLayoutHash(): number
	return grid:GetLayoutHash()
end

-- Bumps on every cell change (cheap polling for minimaps / bots).
function TurfGridService:GetVersion(): number
	return grid:GetVersion()
end

-- INKWAVE regionStats for bots: fractions Own / Enemy / Empty of live turf within `radius`.
function TurfGridService:GetRegionStats(position: Vector3, radius: number, ownerId: number): TurfGrid.RegionStats
	return grid:GetRegionStats(position, radius, ownerId)
end

return TurfGridService
