--!strict
--[[
	MatchPort — the one adapter between matchmaking and MatchService (Chat 09).

	Matchmaking only ever talks to MatchService through this port: StartMatch(settings) per
	CONTRACTS.md, GetPhase() to know whether the single-place server is free, and the MatchEnded
	signal to reopen custom lobbies. Every method is feature-detected, so a build where MatchService
	is still a skeleton boots cleanly (IsAvailable() = false; nothing is launched) and specs inject a
	fake MatchService table with the same shape.
	(matchmaking 2026-10-20) + OnPhaseChanged / OnParticipantLeft (the match server's trip back at Resetting, QUIT
	MATCH back to a lobby), AddParticipant / IsInMatch (an arcade late joiner) and GetTimeRemaining (the open-match
	registry), all feature-detected like the rest.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

type MatchSettings = MatchTypes.MatchSettings

export type EndedHandler = (matchId: string?, results: any) -> ()
export type PhaseHandler = (newPhase: string, oldPhase: string?) -> ()
export type LeftHandler = (info: any) -> ()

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
	-- (matchmaking 2026-10-20) MatchService.PhaseChanged(new, old); false when the signal does not exist.
	OnPhaseChanged: (self: MatchPort, handler: PhaseHandler) -> boolean,
	-- (matchmaking 2026-10-20) MatchService.ParticipantLeft(info: { UserId?, Reason, ... }); false without it.
	OnParticipantLeft: (self: MatchPort, handler: LeftHandler) -> boolean,
	-- (matchmaking 2026-10-20) MatchService:AddParticipant(combatantId, teamId?) -> (ok, reason). Never throws.
	AddParticipant: (self: MatchPort, combatantId: number, teamId: number?) -> (boolean, string?),
	-- (matchmaking 2026-10-20) MatchService:IsInMatch(combatantId); false when it cannot tell.
	IsInMatch: (self: MatchPort, combatantId: number) -> boolean,
	-- (matchmaking 2026-10-20) MatchService:GetTimeRemaining() in seconds, or nil.
	GetTimeRemaining: (self: MatchPort) -> number?,
	-- (matchmaking 2026-10-20) MatchService:SetPhaseDurations(overrides?) (only while idle); false when missing or refused.
	SetPhaseDurations: (self: MatchPort, overrides: { [string]: number }?) -> boolean,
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

	-- (matchmaking 2026-10-20) a signal of the service, connected safely; false when it does not exist
	local function connectSignal(name: string, handler: (...any) -> ()): boolean
		local signal = if type(service) == "table" then service[name] else nil
		if type(signal) ~= "table" or type(signal.Connect) ~= "function" then
			return false
		end
		local ok, connection = pcall(signal.Connect, signal, handler)
		if not ok then
			logger:Warn("could not connect MatchService.%s: %s", name, tostring(connection))
			return false
		end
		table.insert(connections, connection)
		return true
	end

	function port.OnPhaseChanged(_self: MatchPort, handler: PhaseHandler): boolean
		return connectSignal("PhaseChanged", function(newPhase: any, oldPhase: any)
			if type(newPhase) == "string" then
				handler(newPhase, if type(oldPhase) == "string" then oldPhase else nil)
			end
		end)
	end

	function port.OnParticipantLeft(_self: MatchPort, handler: LeftHandler): boolean
		return connectSignal("ParticipantLeft", function(info: any)
			if type(info) == "table" then
				handler(info)
			end
		end)
	end

	function port.AddParticipant(_self: MatchPort, combatantId: number, teamId: number?): (boolean, string?)
		if not hasMethod("AddParticipant") then
			return false, "MatchServiceUnavailable"
		end
		local ok, added, reason = pcall(service.AddParticipant, service, combatantId, teamId)
		if not ok then
			logger:Warn("MatchService:AddParticipant failed: %s", tostring(added))
			return false, "Failed"
		end
		return added == true, if type(reason) == "string" then reason else nil
	end

	function port.IsInMatch(_self: MatchPort, combatantId: number): boolean
		if not hasMethod("IsInMatch") then
			return false
		end
		local ok, inMatch = pcall(service.IsInMatch, service, combatantId)
		return ok and inMatch == true
	end

	function port.GetTimeRemaining(_self: MatchPort): number?
		if not hasMethod("GetTimeRemaining") then
			return nil
		end
		local ok, remaining = pcall(service.GetTimeRemaining, service)
		if ok and type(remaining) == "number" and remaining == remaining then
			return remaining
		end
		return nil
	end

	function port.SetPhaseDurations(_self: MatchPort, overrides: { [string]: number }?): boolean
		if not hasMethod("SetPhaseDurations") then
			return false
		end
		local ok, problem = pcall(service.SetPhaseDurations, service, overrides)
		if not ok then
			logger:Warn("MatchService:SetPhaseDurations failed: %s", tostring(problem))
		end
		return ok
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
