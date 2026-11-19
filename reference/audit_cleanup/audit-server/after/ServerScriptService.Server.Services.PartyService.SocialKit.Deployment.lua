--!strict
--[[
	Deployment — answers "which phase are we in and which backends do we use" for the social
	services (ARCHITECTURE.md §14). Phase 1 (QueueConfig.Deployment.Mode = "SinglePlace"): one place,
	in-server queues and matches. Phase 2 ("LobbyAndMatch"): lobby servers share MemoryStore queues
	and send matched players to reserved servers of the match place. In Studio the MemoryStore and
	TeleportService are replaced by mocks (TeleportService does not work in Studio).
	(matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md) Places = "Same": lobby and match servers are
	servers of THIS place (GetMatchPlaceId / GetLobbyPlaceId = game.PlaceId); "Split" reads the config's place ids.
	Role() = "Match" on a reserved server of the match place with no owner (a VIP / private server has an owner and
	stays a lobby), else "Lobby"; Server.Bootstrap publishes it as the ReplicatedStorage attribute ServerRole (the
	client cannot work it out: DataModel.PrivateServerId / PrivateServerOwnerId do not replicate). Studio only: the
	Studio trip (MatchmakingService.StudioTrip) plays a match server with SetRoleOverride, and specs inject the game
	values with _setGameForSpecs.
	Owner: Chat 21.
]]

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local MockMemoryStore = require(script.Parent.MockMemoryStore)
local RequestMeter = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RequestMeter) -- (audit 2026-11-13, rules + scale) "Budgets"

export type Role = "Lobby" | "Match"

-- What decides the role, read from the DataModel (specs may inject them in Studio).
export type GameValues = { PlaceId: number, PrivateServerId: string, PrivateServerOwnerId: number }

-- An unpublished Studio copy has PlaceId 0: the mocks then stand in for "this place" with 1, so a launch is not
-- refused "NoMatchPlace" while testing.
local STUDIO_STAND_IN_PLACE = 1

local Deployment = {}

local studioJobId: string? = nil
local roleOverride: Role? = nil
local gameOverride: GameValues? = nil

function Deployment.IsLobbyAndMatch(): boolean
	return QueueConfig.Deployment.Mode == "LobbyAndMatch"
end

function Deployment.UseMocks(): boolean
	return RunService:IsStudio() and QueueConfig.Deployment.UseMocksInStudio
end

-- MemoryStoreService on live servers, the shared MockMemoryStore in Studio. (audit 2026-11-13, rules + scale) every map call counts in
-- AnalyticsService/RequestMeter (same methods, forwarded).
function Deployment.GetMemoryStore(): any
	if Deployment.UseMocks() then
		return RequestMeter.wrapMemoryStore(MockMemoryStore.shared())
	end
	return RequestMeter.wrapMemoryStore(MemoryStoreService)
end

-- A stable id for this server (game.JobId is empty in Studio).
function Deployment.GetJobId(): string
	if game.JobId ~= "" then
		return game.JobId
	end
	local id = studioJobId
	if id == nil then
		id = "studio-" .. HttpService:GenerateGUID(false)
		studioJobId = id
	end
	return id :: string
end

local function gameValues(): GameValues
	local injected = gameOverride
	if injected ~= nil then
		return injected
	end
	return { PlaceId = game.PlaceId, PrivateServerId = game.PrivateServerId, PrivateServerOwnerId = game.PrivateServerOwnerId }
end

local function thisPlace(): number
	local placeId = gameValues().PlaceId
	if placeId == 0 and Deployment.UseMocks() then
		return STUDIO_STAND_IN_PLACE
	end
	return placeId
end

-- (matchmaking 2026-10-20) The place whose reserved servers host the matches (0 = none).
function Deployment.GetMatchPlaceId(): number
	if QueueConfig.Deployment.Places == "Split" then
		return QueueConfig.Deployment.MatchPlaceId
	end
	return thisPlace()
end

-- (matchmaking 2026-10-20) The place a match server sends its players back to (0 = none).
function Deployment.GetLobbyPlaceId(): number
	if QueueConfig.Deployment.Places == "Split" then
		return QueueConfig.Deployment.LobbyPlaceId
	end
	return thisPlace()
end

--[[
	Phase 2: this server is a reserved match server of the match place. (matchmaking 2026-10-20) A reserved server
	has a PrivateServerId and owner 0; a VIP / private server has an owner and stays a lobby (rotation + queues).
]]
function Deployment.IsMatchServer(): boolean
	return Deployment.Role() == "Match"
end

-- (matchmaking 2026-10-20) "Match" on a match server, else "Lobby" (phase 1 is always "Lobby").
function Deployment.Role(): Role
	local override = roleOverride
	if override ~= nil then
		return override
	end
	if not Deployment.IsLobbyAndMatch() then
		return "Lobby"
	end
	local values = gameValues()
	local matchPlaceId = Deployment.GetMatchPlaceId()
	if matchPlaceId ~= 0 and values.PlaceId == matchPlaceId and values.PrivateServerId ~= "" and values.PrivateServerOwnerId == 0 then
		return "Match"
	end
	return "Lobby"
end

-- STUDIO-ONLY: the Studio trip plays a match server in this server ("Match"), nil = the real role again.
function Deployment.SetRoleOverride(role: Role?)
	if not RunService:IsStudio() then
		error("Deployment.SetRoleOverride is only available in Studio", 2)
	end
	if role ~= nil and role ~= "Lobby" and role ~= "Match" then
		error("Deployment.SetRoleOverride: role must be \"Lobby\", \"Match\" or nil", 2)
	end
	roleOverride = role
end

-- STUDIO-ONLY (specs): decide the role from these game values instead of the DataModel's; nil restores them.
function Deployment._setGameForSpecs(values: GameValues?)
	if not RunService:IsStudio() then
		error("Deployment._setGameForSpecs is only available in Studio", 2)
	end
	gameOverride = if values ~= nil then table.clone(values) else nil
end

return Deployment
