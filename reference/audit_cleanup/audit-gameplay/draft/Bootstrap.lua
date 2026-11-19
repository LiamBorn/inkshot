--!strict
--[[
	Client bootstrap — the only LocalScript. Waits for the initial replication and the server's
	remotes, then boots every Controller in Client/Controllers and Client/Rendering through the Loader.
	Owner: Chat 00 (Net/Log wiring: Chat 01). Do not add game logic here; put it in a Controller.
	(audit 2026-11-12, client_gameplay#11) A unit whose Start fails stays off and the rest still start
	(Loader ContinueOnStartError); BootError names it and BootState is still Ready. require / Init stay fail fast.
]]

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- game.Loaded guarantees the initial replication (all of ReplicatedStorage) has arrived.
local Loader = require(ReplicatedStorage.Shared.Core.Loader)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)

local BOOT = Keys.BootAttributes
local CONTEXT = "Client"
local clientRoot = script.Parent

-- Loader lines already start with "[Loader:Client] "; log them under that tag without doubling it.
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

clientRoot:SetAttribute(BOOT.BootState, "Booting")

local ok, result = pcall(function(): Loader.LoadReport
	-- Yields until every remote exists, so controllers can register handlers in their Init.
	Net.Client.Init()
	return Loader.Load({
		Context = CONTEXT,
		Folders = { clientRoot:WaitForChild("Controllers"), clientRoot:WaitForChild("Rendering") },
		Logger = loaderLogger,
		ContinueOnStartError = true, -- (audit 2026-11-12, client_gameplay#11)
	})
end)

if not ok then
	clientRoot:SetAttribute(BOOT.BootState, "Failed")
	clientRoot:SetAttribute(BOOT.BootError, tostring(result))
	error(result, 0)
end

local startErrors = (result :: Loader.LoadReport).StartErrors
if startErrors ~= nil and #startErrors > 0 then
	clientRoot:SetAttribute(BOOT.BootError, "Start failed: " .. table.concat(startErrors, ", "))
end
clientRoot:SetAttribute(BOOT.BootState, "Ready")
