--!strict
--[[
	PaintController — the client's gameplay-paint replica (CONTRACTS.md §7, PAINT_API.md §6).

	Registers its own copy of Workspace.ActiveMap with the shared TurfGrid class and applies the
	server's confirmed SplatRecords (PaintSplatBatch) with the same code, so its grid matches the
	server's bit for bit. Snapshots (join, gap, hash mismatch) and resets keep it in sync; the
	replication state machine lives in ./Replica. Queries here drive client prediction (swimming,
	wall swimming, enemy ink) and never decide gameplay: the server re-checks everything.

	Signals (fired after the grid changed): RecordApplied(record), PaintReset(session),
	SnapshotApplied(). PaintRenderer (Chat 05) draws the records it receives from RecordApplied and
	redraws everything on PaintReset / SnapshotApplied.
	(2026-10-12, live fix: slow devices; reference/live_fix_mapready) Every ActiveMap it binds also goes to ./MapAck,
	which sends MapReady { MapId } once the map settled: the server's spawn hold and Loading wait for it (capped).
	Owner: Chat 04.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintTransport = require(ReplicatedStorage.Shared.Paint.PaintTransport)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local Replica = require(script.Replica)
local MapAck = require(script.MapAck) -- (2026-10-12) MapReady per new ActiveMap

type SplatRecord = PaintTypes.SplatRecord
type PaintSample = PaintTypes.PaintSample
type PaintSurface = PaintTypes.PaintSurface
type InkRelation = PaintTypes.InkRelation
type TurfCoverage = PaintTypes.TurfCoverage
type Signal<T...> = Core.Signal<T...>
type TurfGrid = TurfGrid.TurfGrid
type Replica = Replica.Replica
type ClientTransport = PaintTransport.ClientTransport

local MESSAGES = PaintTransport.Messages
local MAX_LAYOUT_RETRY_DELAY = 8

local log = Log.new("PaintController")

local PaintController = {
	Name = "PaintController",
	Dependencies = {},

	-- (Chat 37, additive) the second argument is the replica grid's SplatResult for the record (CellsChanged...)
	RecordApplied = Signal.new() :: Signal<SplatRecord, PaintTypes.SplatResult?>,
	PaintReset = Signal.new() :: Signal<number>,
	SnapshotApplied = Signal.new() :: Signal<>,
}

local grid: TurfGrid = TurfGrid.new()
local replica: Replica -- created in makeReplica() below (module load) and again in Init
local transport: ClientTransport = PaintTransport.InactiveClient()
local transportOverride: ClientTransport? = nil
local localOwnerId = 0
local boundMap: Instance? = nil
local mapConnections: { RBXScriptConnection } = {}
local layoutRefreshQueued = false
local lastMismatchWarning = -math.huge
local started = false
local mapAck = MapAck.new() -- (2026-10-12, live fix: slow devices) confirms each bound ActiveMap to the server

------------------------------------------------------------------------------------------------
-- Snapshot requests (client-side token bucket mirroring the server's Net rate limit)
------------------------------------------------------------------------------------------------

local requestLimit = Remotes[MESSAGES.RequestSnapshot].RateLimit :: Remotes.RateLimit
local requestTokens = requestLimit.Burst
local requestRefilledAt = os.clock()
local requestRetryQueued = false

local function requestSnapshot(reason: string)
	local now = os.clock()
	-- refill a little slower than the server so a request is never dropped as over-rate
	requestTokens = math.min(requestLimit.Burst, requestTokens + (now - requestRefilledAt) * requestLimit.PerSecond * 0.9)
	requestRefilledAt = now
	if requestTokens >= 1 then
		requestTokens -= 1
		log:Debug("requesting paint snapshot (%s)", reason)
		transport.Fire(MESSAGES.RequestSnapshot, {})
	elseif not requestRetryQueued then
		requestRetryQueued = true
		task.delay((1 - requestTokens) / (requestLimit.PerSecond * 0.9) + 0.05, function()
			requestRetryQueued = false
			requestSnapshot(reason)
		end)
	end
end

------------------------------------------------------------------------------------------------
-- Map registration
------------------------------------------------------------------------------------------------

local function registerLayout()
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
	if map ~= nil then
		grid:RegisterMap(map)
	else
		grid:Clear()
	end
end

local function queueLayoutRefresh()
	if layoutRefreshQueued then
		return
	end
	layoutRefreshQueued = true
	task.delay(0.25, function()
		layoutRefreshQueued = false
		replica:LayoutChanged()
	end)
end

-- (audit 2026-11-12, client_gameplay#28) only parts change the paint layout: the renderer's own Textures / SurfaceGuis
-- under the map's parts are not map changes (they re-laid the grid and asked for a snapshot at round start)
local function onMapDescendant(descendant: Instance)
	if descendant:IsA("BasePart") then
		queueLayoutRefresh()
	end
end

local function bindMap(map: Instance?, refresh: boolean)
	for _, connection in mapConnections do
		connection:Disconnect()
	end
	table.clear(mapConnections)
	boundMap = map
	if map ~= nil then
		table.insert(mapConnections, map.DescendantAdded:Connect(onMapDescendant))
		table.insert(mapConnections, map.DescendantRemoving:Connect(onMapDescendant))
	end
	if refresh then
		queueLayoutRefresh()
	end
end

------------------------------------------------------------------------------------------------
-- Local ink owner (for GetRelation)
------------------------------------------------------------------------------------------------

local function bindLocalOwner()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	local connections: { RBXScriptConnection } = {}
	local function clear()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end
	local rebind: () -> ()
	rebind = function()
		clear()
		localOwnerId = 0
		local id = player:GetAttribute(Keys.PlayerAttributes.CombatantId)
		if type(id) ~= "number" then
			return
		end
		local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
		if folder == nil then
			table.insert(
				connections,
				ReplicatedStorage.ChildAdded:Connect(function(child)
					if child.Name == Keys.Instances.CombatantsFolder then
						rebind()
					end
				end)
			)
			return
		end
		local recordName = tostring(id)
		local record = folder:FindFirstChild(recordName)
		if record == nil then
			table.insert(
				connections,
				folder.ChildAdded:Connect(function(child)
					if child.Name == recordName then
						rebind()
					end
				end)
			)
			return
		end
		local function read()
			local value = record:GetAttribute(Keys.CombatantAttributes.PaintOwnerId)
			localOwnerId = if type(value) == "number" then value else 0
		end
		table.insert(connections, record:GetAttributeChangedSignal(Keys.CombatantAttributes.PaintOwnerId):Connect(read))
		read()
	end
	player:GetAttributeChangedSignal(Keys.PlayerAttributes.CombatantId):Connect(rebind)
	rebind()
end

------------------------------------------------------------------------------------------------
-- Studio-only diagnostics bridge
------------------------------------------------------------------------------------------------

--[[
	execute_luau runs in a separate Luau VM with its own require cache, so tools cannot require the
	LIVE controller. In Studio this BindableFunction (child of this module, named like the server's
	DevBridge) exposes the replica's state:
		PlayerScripts.Client.Controllers.PaintController.DevBridge:Invoke("PaintState")
	and "Resync" drops the replica and re-joins through a snapshot (late-join path).
]]
local function createDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local existing = script:FindFirstChild(Keys.Instances.DevBridge)
	if existing ~= nil then
		existing:Destroy()
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: string): any
		if command == "PaintState" then
			-- string keys only: bindable marshalling drops sparse / zero numeric keys
			local coverage = grid:GetCoverage()
			local byOwner: { [string]: number } = {}
			for owner, cells in coverage.ByOwner do
				byOwner[tostring(owner)] = cells
			end
			return {
				Started = started,
				Transport = transport.Available,
				Ready = replica:IsReady(),
				Session = replica:GetSession(),
				LastSequence = replica:GetLastSequence(),
				GridHash = grid:GetHash(),
				LayoutHash = grid:GetLayoutHash(),
				GeometryHash = grid:GetGeometryHash(),
				Surfaces = grid:GetSurfaceCount(),
				TotalCells = grid:GetTotalCells(),
				LocalOwnerId = localOwnerId,
				TotalScoreableCells = coverage.TotalScoreableCells,
				CoverageByOwner = byOwner,
				Stats = replica:GetStats(),
			}
		end
		if command == "Resync" then
			replica:Resync() -- behave like a late joiner: drop everything, request a snapshot
			return true
		end
		if command == "MapAck" then
			return mapAck:Inspect() -- (2026-10-12) the MapReady messages this client sent
		end
		error("PaintController.DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = script
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

local function makeReplica(): Replica
	return Replica.new(grid, {
		RequestSnapshot = requestSnapshot,
		RegisterLayout = registerLayout,
		OnRecordApplied = function(record: SplatRecord, result: PaintTypes.SplatResult?)
			PaintController.RecordApplied:Fire(record, result)
		end,
		OnReset = function(session: number)
			PaintController.PaintReset:Fire(session)
		end,
		OnSnapshotApplied = function()
			PaintController.SnapshotApplied:Fire()
		end,
		Warn = function(message: string)
			local now = os.clock()
			if now - lastMismatchWarning >= PaintConfig.MismatchLogInterval then
				lastMismatchWarning = now
				log:Warn("%s", message)
			end
		end,
		Now = os.clock,
	})
end

replica = makeReplica()

function PaintController:Init()
	grid = TurfGrid.new()
	replica = makeReplica()
	transport = transportOverride or PaintTransport.Client()
	transport.On(MESSAGES.SplatBatch, function(payload)
		replica:HandleBatch(payload)
	end)
	transport.On(MESSAGES.Snapshot, function(payload)
		replica:HandleSnapshot(payload)
	end)
	transport.On(MESSAGES.Reset, function(payload)
		replica:HandleReset(payload)
	end)
end

function PaintController:Start()
	Workspace.ChildAdded:Connect(function(child)
		if child.Name == Keys.Instances.ActiveMap then
			bindMap(child, true)
			mapAck:Track(child) -- (2026-10-12) MapReady once it settled
		end
	end)
	Workspace.ChildRemoved:Connect(function(child)
		if child == boundMap then
			bindMap(Workspace:FindFirstChild(Keys.Instances.ActiveMap), true)
		end
	end)
	-- replica:Start() registers the current map itself; only listen for later changes here
	bindMap(Workspace:FindFirstChild(Keys.Instances.ActiveMap), false)
	mapAck:Track(boundMap) -- (2026-10-12) the map already here (a join) is confirmed too
	mapAck:Start()
	bindLocalOwner()
	replica:Start()
	started = true
	createDevBridge()

	-- A snapshot whose layout did not match (map still streaming in) is retried with backoff.
	task.spawn(function()
		local delay = PaintConfig.LayoutRetryDelay
		while true do
			task.wait(delay)
			if replica:HasPendingSnapshot() and not replica:IsReady() then
				replica:LayoutChanged()
				delay = math.min(delay * 2, MAX_LAYOUT_RETRY_DELAY)
			else
				delay = PaintConfig.LayoutRetryDelay
			end
		end
	end)
end

------------------------------------------------------------------------------------------------
-- Public API (CONTRACTS.md §7)
------------------------------------------------------------------------------------------------

function PaintController:GetOwnerAt(position: Vector3, normal: Vector3?, maxDistance: number?): PaintSample
	return grid:GetOwnerAt(position, normal, maxDistance)
end

function PaintController:GetOwnerOnSurface(part: BasePart, position: Vector3, normal: Vector3): PaintSample
	return grid:GetOwnerOnSurface(part, position, normal)
end

-- Relation of an ink owner to the local combatant: 0 = Neutral, own PaintOwnerId = Friendly, else Hostile.
function PaintController:GetRelation(ownerId: number): InkRelation
	if ownerId == 0 then
		return "Neutral"
	elseif ownerId == localOwnerId then
		return "Friendly"
	end
	return "Hostile"
end

function PaintController:GetSurfaces(): { PaintSurface }
	return grid:GetSurfaces()
end

------------------------------------------------------------------------------------------------
-- Additive API
------------------------------------------------------------------------------------------------

-- True once Start ran (diagnostics).
function PaintController:IsStarted(): boolean
	return started
end

function PaintController:GetLocalOwnerId(): number
	return localOwnerId
end

-- Replica coverage (prediction/UI only; the server's coverage decides matches).
function PaintController:GetCoverage(): TurfCoverage
	return grid:GetCoverage()
end

function PaintController:GetRegionStats(position: Vector3, radius: number, ownerId: number): TurfGrid.RegionStats
	return grid:GetRegionStats(position, radius, ownerId)
end

-- The replica grid (read-only use: renderer, tactical map, debug).
function PaintController:GetGrid(): TurfGrid
	return grid
end

function PaintController:GetGridHash(): number
	return grid:GetHash()
end

function PaintController:GetLayoutHash(): number
	return grid:GetLayoutHash()
end

function PaintController:GetGeometryHash(): number
	return grid:GetGeometryHash()
end

function PaintController:GetVersion(): number
	return grid:GetVersion()
end

-- True once the replica has a server baseline for the current session.
function PaintController:IsReady(): boolean
	return replica:IsReady()
end

function PaintController:GetSession(): number
	return replica:GetSession()
end

function PaintController:GetLastSequence(): number
	return replica:GetLastSequence()
end

function PaintController:GetStats(): Replica.ReplicaStats
	return replica:GetStats()
end

-- Re-register Workspace.ActiveMap now (debug / tests); the replica then needs a snapshot to be ready.
function PaintController:RefreshLayout()
	registerLayout()
end

-- Tests: replace the network transport (call before Init).
function PaintController:_SetTransport(fake: ClientTransport?)
	transportOverride = fake
end

return PaintController
