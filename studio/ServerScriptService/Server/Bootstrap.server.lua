--!strict
--[[
	Server bootstrap — the only server Script. Creates the network layer, boots every Service in
	Server/Services through the Loader and publishes the boot state for diagnostics and tests.
	Owner: Chat 00 (Net/Log wiring: Chat 01). Do not add game logic here; put it in a Service.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Loader = require(ReplicatedStorage.Shared.Core.Loader)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)

local BOOT = Keys.BootAttributes
local CONTEXT = "Server"
local serverRoot = script.Parent

-- Loader lines already start with "[Loader:Server] "; log them under that tag without doubling it.
local loaderLog = Log.new("Loader:" .. CONTEXT)
local LOADER_PREFIX = "[Loader:" .. CONTEXT .. "] "
local function loaderLogger(level: Loader.LogLevel, message: string)
	local text = if string.sub(message, 1, #LOADER_PREFIX) == LOADER_PREFIX
		then string.sub(message, #LOADER_PREFIX + 1)
		else message
	if level == "Warn" then
		loaderLog:Warn("%s", text)
	else
		loaderLog:Info("%s", text)
	end
end

serverRoot:SetAttribute(BOOT.BootState, "Booting")
ReplicatedStorage:SetAttribute(BOOT.ServerBootState, "Booting")

-- (matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md) boot metadata like ServerBootState, published
-- before any remote exists so every client controller can read it when it is required: "Lobby" (rotation + queues)
-- or "Match" (a reserved match server). Deployment only reads QueueConfig and the DataModel; on a failure "Lobby".
do
	local roleOk, role = pcall(function(): string
		local Deployment = require(serverRoot:WaitForChild("Services").PartyService.SocialKit.Deployment) :: any
		return Deployment.Role()
	end)
	ReplicatedStorage:SetAttribute(Keys.MatchmakingAttributes.ServerRole, if roleOk then role else "Lobby")
end

local ok, result = pcall(function(): Loader.LoadReport
	-- Remotes must exist before any service registers handlers in its Init.
	Net.Server.Init()
	return Loader.Load({
		Context = CONTEXT,
		Folders = { serverRoot:FindFirstChild("Services") :: Instance },
		Logger = loaderLogger,
	})
end)

if not ok then
	serverRoot:SetAttribute(BOOT.BootState, "Failed")
	serverRoot:SetAttribute(BOOT.BootError, tostring(result))
	ReplicatedStorage:SetAttribute(BOOT.ServerBootState, "Failed")
	-- (audit 2026-11-12, shared#9) the services that did start keep running, so a failed boot would keep players on a
	-- half-working server (data loads, matches never start): on a live server everyone is sent off to rejoin a new one.
	-- Studio keeps them, to debug the failure.
	if not RunService:IsStudio() then
		local Players = game:GetService("Players")
		local message = "This server failed to start. Please rejoin to get a new server."
		Players.PlayerAdded:Connect(function(player: Player)
			player:Kick(message)
		end)
		for _, player in Players:GetPlayers() do
			player:Kick(message)
		end
	end
	error(result, 0)
end

local report = result :: Loader.LoadReport

--[[
	Studio-only test bridge. `execute_luau` on the Server datamodel runs in a separate Luau VM with its
	own require cache, so requiring a service there returns a fresh, un-booted copy. Invoking this
	BindableFunction runs the TestRunner inside THIS VM, where require returns the live services:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Integration" })
	(weapon showroom, 2026-10-08) Robux store tests without real products (StoreService:DevCommand):
		...DevBridge:Invoke("StoreSimulate", { BundleId = "TestBundle", Kind = "Buy" | "Gift", RecipientUserId?, UserId?, PurchaseId? })
		...DevBridge:Invoke("StoreReset", { BundleId = "TestBundle", Inbox = true, UserId? })
	(weekly quests, 2026-10-10) quest helpers (QuestService:DevCommand; the Studio profile store only):
		...DevBridge:Invoke("Quests", { Action = "Get" | "Ensure" | "Feed" | "Set" | "Complete" | "Reroll" | "Redraw",
			UserId?, Slot?, Value?, Event? })
	(2026-11-04, Missions build, ms-systems) mission helpers (MissionsService:DevCommand; the Studio profile store only):
		...DevBridge:Invoke("Missions", { Action = "Get" | "State" | "Ensure" | "Feed" | "Set" | "Complete" | "Claim" | "Reset"
			| "AddXp" | "NewDay" | "ResetUse" | "Clock", UserId?, Kind?, Slot?, Value?, Event?, Day?, Offset? })
	Never created on live servers.
]]
if RunService:IsStudio() then
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: string, options: any): any
		if command == "Ping" then
			return "pong"
		elseif command == "RunTests" then
			local TestRunner = require(ServerStorage.DevTools.TestRunner)
			-- (2026-10-18, Test Arena removed; reference/remove_test_arena) the live specs' arena: the specs' fixture
			-- ServerStorage.Maps.SpecArena is built for the run and is MatchService's lobby map while it lasts (the boot
			-- map, MatchConfig.Map.LobbyMapId, is a real map), so the paused rotation below hands the specs that arena.
			local SpecArena = require(ServerStorage.DevTools.MapBuilders.SpecArena) :: any
			local MatchService = require(serverRoot.Services.MatchService) :: any
			local releaseArena = SpecArena.Hold()
			local overridden, overrideProblem = pcall(MatchService.SetLobbyMapOverride, MatchService, SpecArena.MapId)
			if not overridden then
				loaderLog:Warn("RunTests: the specs' arena is not the lobby map: %s", tostring(overrideProblem))
			end
			-- (Chat 31) Live specs expect an idle MatchService: the wave H rotation pauses for the run (the
			-- round ends without results, its bots leave) and comes back afterwards.
			local RotationService = require(serverRoot.Services.RotationService) :: any
			local paused, resume = pcall(RotationService.SuspendForTests, RotationService)
			if not paused then
				loaderLog:Warn("RunTests: the rotation could not be paused: %s", tostring(resume))
			end
			local ran, report = pcall(TestRunner.Run, if type(options) == "table" then options else nil)
			if paused then
				local resumed, problem = pcall(resume)
				if not resumed then
					loaderLog:Warn("RunTests: the rotation could not be resumed: %s", tostring(problem))
				end
			end
			if overridden then
				local cleared, problem = pcall(MatchService.SetLobbyMapOverride, MatchService, nil)
				if not cleared then
					loaderLog:Warn("RunTests: the lobby map override could not be cleared: %s", tostring(problem))
				end
			end
			releaseArena()
			if not ran then
				error(report, 0)
			end
			return report
		elseif command == "Perf" then
			-- Chat 25: stress scenario and server perf captures (Documentation/PERFORMANCE.md)
			local PerfBridge = require(ServerStorage.DevTools.Perf.PerfBridge) :: any
			return PerfBridge.Invoke(options)
		elseif command == "StoreSimulate" or command == "StoreReset" then
			-- (weapon showroom, 2026-10-08) a fake receipt through the real receipt handler / a test profile reset
			local StoreService = require(serverRoot.Services.StoreService) :: any
			return StoreService:DevCommand(command, options)
		elseif command == "Quests" then
			-- (weekly quests, 2026-10-10) e.g. { Action = "Complete", Slot = 1 }: pays it and plays the eruption
			local QuestService = require(serverRoot.Services.QuestService) :: any
			return QuestService:DevCommand(options)
		elseif command == "Missions" then
			-- (2026-11-04, Missions build) e.g. { Action = "Complete", Slot = 1 } (done, nothing paid) or { Action = "Claim",
			-- Kind = "Daily", Slot = 1 } (exactly what RequestClaimMission does)
			local MissionsService = require(serverRoot.Services.MissionsService) :: any
			return MissionsService:DevCommand(options)
		end
		error("DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = serverRoot
end

serverRoot:SetAttribute(BOOT.BootState, "Ready")
ReplicatedStorage:SetAttribute(BOOT.ServerBootState, "Ready")

game:BindToClose(function(reason: any)
	-- (audit 2026-11-13, rules + scale / decision 11) update day: on a developer update or shutdown every player first gets
	-- the admin banner (AdminService/ShutdownNotice); then the services stop and DataService:Stop flushes the saves.
	pcall(function()
		local notice = require(serverRoot.Services.AdminService.ShutdownNotice).payload(reason)
		if notice ~= nil then
			Net.Server.FireAll("Notify", notice)
		end
	end)
	-- (audit 2026-11-13, round 4: shared#32) the same Stops in the same order, with a floor for DataService's profile saves: a slow
	-- Stop before them is no longer waited for once ShutdownChain.Config.BeforeSave s of the shutdown have passed.
	-- Style "Sequential", or a chain that fails to load or run, = Loader.Stop (the old chain)
	local chained, chain = pcall(require, serverRoot:FindFirstChild("ShutdownChain") :: any)
	if chained and type(chain) == "table" and chain.Config.Style == "SaveFloor" then
		local ran, problem = pcall(chain.run, report, { Logger = loaderLogger, Reason = reason }) -- (audit 2026-11-14, round 8 C: soft shutdown) the close reason, for ShutdownChain's SoftShutdown (off by default)
		if not ran then
			loaderLog:Warn("ShutdownChain failed (%s): the old chain stops the rest", tostring(problem))
			Loader.Stop(report, loaderLogger)
		end
	else
		Loader.Stop(report, loaderLogger)
	end
end)
