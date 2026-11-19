--!strict
--[[
	MatchPort — the one adapter between matchmaking and MatchService (Chat 09).

	Matchmaking only ever talks to MatchService through this port: StartMatch(settings) per
	CONTRACTS.md, GetPhase() to know whether the single-place server is free, and the MatchEnded
	signal to reopen custom lobbies. Every method is feature-detected, so a build where MatchService
	is still a skeleton boots cleanly (IsAvailable() = false; nothing is launched) and specs inject a
	fake MatchService table with the same shape.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

type MatchSettings = MatchTypes.MatchSettings

export type EndedHandler = (matchId: string?, results: any) -> ()

export type MatchPort = {
	-- MatchService:StartMatch exists.
	IsAvailable: (self: MatchPort) -> boolean,
	-- MatchService:GetPhase() or nil when it cannot tell.
	GetPhase: (self: MatchPort) -> string?,
	-- No match running: phase Waiting/Lobby (or, without GetPhase, no match we started is live).
	IsIdle: (self: MatchPort) -> boolean,
	-- (Chat 44) Another system runs this server's matches (MatchService's roster policy names an Owner: the
	-- wave H rotation); matchmaking then launches nothing, even in the idle gap between two of its rounds.
	IsReserved: (self: MatchPort) -> boolean,
	-- (true, matchId) or (false, error). Never throws.
	StartMatch: (self: MatchPort, settings: MatchSettings) -> (boolean, string),
	GetActiveMatchId: (self: MatchPort) -> string?,
	-- Subscribes to MatchService.MatchEnded; false when the signal does not exist.
	OnMatchEnded: (self: MatchPort, handler: EndedHandler) -> boolean,
	Destroy: (self: MatchPort) -> (),
}

local IDLE_PHASES: { [string]: boolean } = { Waiting = true, Lobby = true }

local MatchPort = {}

function MatchPort.fromService(service: any, log: Log.Logger?): MatchPort
	local logger = log or Log.new("MatchPort")
	local activeMatchId: string? = nil
	local connections: { any } = {}
	local port = {}

	local function hasMethod(name: string): boolean
		return type(service) == "table" and type(service[name]) == "function"
	end

	function port.IsAvailable(_self: MatchPort): boolean
		return hasMethod("StartMatch")
	end

	function port.GetPhase(_self: MatchPort): string?
		if not hasMethod("GetPhase") then
			return nil
		end
		local ok, phase = pcall(service.GetPhase, service)
		if ok and type(phase) == "string" then
			return phase
		end
		return nil
	end

	function port.IsIdle(self: MatchPort): boolean
		if not port.IsAvailable(self) then
			return false
		end
		local phase = port.GetPhase(self)
		if phase ~= nil then
			return IDLE_PHASES[phase] == true
		end
		return activeMatchId == nil
	end

	function port.IsReserved(_self: MatchPort): boolean
		if not hasMethod("GetRosterPolicy") then
			return false
		end
		local ok, policy = pcall(service.GetRosterPolicy, service)
		return ok and type(policy) == "table" and type(policy.Owner) == "string"
	end

	function port.StartMatch(self: MatchPort, settings: MatchSettings): (boolean, string)
		if not port.IsAvailable(self) then
			return false, "MatchServiceUnavailable"
		end
		local ok, result = pcall(service.StartMatch, service, settings)
		if not ok then
			logger:Warn("MatchService:StartMatch failed: %s", tostring(result))
			return false, "StartFailed: " .. tostring(result)
		end
		local matchId = if result ~= nil then tostring(result) else "match"
		activeMatchId = matchId
		return true, matchId
	end

	function port.GetActiveMatchId(_self: MatchPort): string?
		return activeMatchId
	end

	function port.OnMatchEnded(_self: MatchPort, handler: EndedHandler): boolean
		local signal = if type(service) == "table" then service.MatchEnded else nil
		if type(signal) ~= "table" or type(signal.Connect) ~= "function" then
			return false
		end
		local ok, connection = pcall(signal.Connect, signal, function(results: any)
			local matchId = if type(results) == "table" and results.MatchId ~= nil then tostring(results.MatchId) else nil
			if matchId == nil or matchId == activeMatchId then
				activeMatchId = nil
			end
			handler(matchId, results)
		end)
		if not ok then
			logger:Warn("could not connect MatchService.MatchEnded: %s", tostring(connection))
			return false
		end
		table.insert(connections, connection)
		return true
	end

	function port.Destroy(_self: MatchPort)
		for _, connection in connections do
			pcall(function()
				connection:Disconnect()
			end)
		end
		table.clear(connections)
	end

	return port :: any
end

return MatchPort
