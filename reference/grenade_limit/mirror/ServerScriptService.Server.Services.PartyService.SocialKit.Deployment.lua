--!strict
--[[
	Deployment — answers "which phase are we in and which backends do we use" for the social
	services (ARCHITECTURE.md §14). Phase 1 (QueueConfig.Deployment.Mode = "SinglePlace"): one place,
	in-server queues and matches. Phase 2 ("LobbyAndMatch"): lobby servers share MemoryStore queues
	and send matched players to reserved servers of the match place. In Studio the MemoryStore and
	TeleportService are replaced by mocks (TeleportService does not work in Studio).
	Owner: Chat 21.
]]

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local MockMemoryStore = require(script.Parent.MockMemoryStore)

local Deployment = {}

local studioJobId: string? = nil

function Deployment.IsLobbyAndMatch(): boolean
	return QueueConfig.Deployment.Mode == "LobbyAndMatch"
end

function Deployment.UseMocks(): boolean
	return RunService:IsStudio() and QueueConfig.Deployment.UseMocksInStudio
end

-- MemoryStoreService on live servers, the shared MockMemoryStore in Studio.
function Deployment.GetMemoryStore(): any
	if Deployment.UseMocks() then
		return MockMemoryStore.shared()
	end
	return MemoryStoreService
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

-- Phase 2: this server is a reserved match server of the match place.
function Deployment.IsMatchServer(): boolean
	local matchPlaceId = QueueConfig.Deployment.MatchPlaceId
	return Deployment.IsLobbyAndMatch() and matchPlaceId ~= 0 and game.PlaceId == matchPlaceId and game.PrivateServerId ~= ""
end

return Deployment
