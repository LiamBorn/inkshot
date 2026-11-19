--!strict
--[[
	MapService — loads/unloads maps from ServerStorage.Maps into Workspace.ActiveMap and exposes map
	metadata (Documentation/CONTRACTS.md §MapService, ARCHITECTURE.md §15).

	* LoadMap clones ServerStorage.Maps.<MapId> into Workspace as "ActiveMap" (one map at a time) and
	  fires MapLoaded; UnloadMap fires MapUnloading while the map is still in place (handlers must
	  not yield: the map is destroyed right after) and destroys it.
	* At runtime the first load moves the place's template Workspace.Baseplate/SpawnLocation into
	  ServerStorage.TemplateStash for the session; the saved place is never edited.
	MatchService decides which map is loaded (lobby map at boot and after matches, match maps in
	Loading). Chat 16 adds validation and authoring tools later.
	Owner: Chat 09.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local MapManager = require(script.MapManager)

local TEMPLATE_NAMES = { "Baseplate", "SpawnLocation" }

local MapService = {
	Name = "MapService",
	Dependencies = {},

	MapLoaded = Signal.new() :: Core.Signal<string, Model>,
	MapUnloading = Signal.new() :: Core.Signal<string, Model>,
}

local manager: MapManager.MapManager? = nil

local function current(method: string): MapManager.MapManager
	local active = manager
	if active == nil then
		error("MapService:" .. method .. " called before Init", 3)
	end
	return active
end

function MapService:Init()
	manager = MapManager.new({
		GetMapsFolder = function(): Instance?
			return ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
		end,
		TargetParent = Workspace,
		TemplateStash = if RunService:IsRunning()
			then { Container = Workspace, Parent = ServerStorage, Names = TEMPLATE_NAMES }
			else nil,
		DefaultMaxPlayers = MatchConfig.Map.DefaultMaxPlayers,
		OnLoaded = function(mapId: string, map: Model)
			MapService.MapLoaded:Fire(mapId, map)
		end,
		OnUnloading = function(mapId: string, map: Model)
			MapService.MapUnloading:Fire(mapId, map)
		end,
	})
end

function MapService:Start() end

function MapService:Stop()
	local active = manager
	if active ~= nil then
		active:Destroy()
	end
end

------------------------------------------------------------------------------------------------
-- Contract API (CONTRACTS.md §MapService)
------------------------------------------------------------------------------------------------

function MapService:GetMapIds(): { string }
	return current("GetMapIds"):GetMapIds()
end

function MapService:GetMapInfo(mapId: string): MapManager.MapInfo?
	return current("GetMapInfo"):GetMapInfo(mapId)
end

-- Clones ServerStorage.Maps[mapId] to Workspace as "ActiveMap"; raises for an unknown map.
function MapService:LoadMap(mapId: string): Model
	return current("LoadMap"):LoadMap(mapId)
end

function MapService:UnloadMap()
	current("UnloadMap"):UnloadMap()
end

function MapService:GetActiveMap(): Model?
	return current("GetActiveMap"):GetActiveMap()
end

function MapService:GetActiveMapId(): string?
	return current("GetActiveMapId"):GetActiveMapId()
end

------------------------------------------------------------------------------------------------
-- Additive API
------------------------------------------------------------------------------------------------

function MapService:HasMap(mapId: string): boolean
	return current("HasMap"):HasMap(mapId)
end

-- True when the map's SupportedModes attribute lists the mode (or "*").
function MapService:SupportsMode(mapId: string, modeId: string): boolean
	return current("SupportsMode"):SupportsMode(mapId, modeId)
end

return MapService
