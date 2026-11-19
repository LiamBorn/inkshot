--!strict
--[[
	Test doubles for the social specs (Chat 21): fake players, a manual clock, a payload/report
	recorder, a fake MatchService (StartMatch / GetPhase / MatchEnded) and a fake NetPort.
	Specs only; never required by game code.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local SocialFakes = {}

------------------------------------------------------------------------------------------------
-- Players
------------------------------------------------------------------------------------------------

export type PlayerDirectory = {
	Add: (userId: number, name: string?) -> Player,
	Find: (userId: number) -> Player?,
	Remove: (userId: number) -> (),
	List: () -> { Player },
}

-- Plain tables with UserId / Name / DisplayName, cast to Player (the cores only read those).
function SocialFakes.players(): PlayerDirectory
	local byId: { [number]: any } = {}
	local order: { number } = {}
	local directory = {}

	function directory.Add(userId: number, name: string?): Player
		local label = name or ("P" .. tostring(userId))
		local player = { UserId = userId, Name = label, DisplayName = label }
		byId[userId] = player
		if table.find(order, userId) == nil then
			table.insert(order, userId)
		end
		return player :: any
	end

	function directory.Find(userId: number): Player?
		return byId[userId]
	end

	function directory.Remove(userId: number)
		byId[userId] = nil
		local index = table.find(order, userId)
		if index then
			table.remove(order, index)
		end
	end

	function directory.List(): { Player }
		local list: { Player } = {}
		for _, userId in order do
			local player = byId[userId]
			if player then
				table.insert(list, player)
			end
		end
		return list
	end

	return directory :: any
end

------------------------------------------------------------------------------------------------
-- Clock
------------------------------------------------------------------------------------------------

export type Clock = {
	Now: () -> number,
	Advance: (seconds: number) -> (),
}

function SocialFakes.clock(start: number?): Clock
	local now = start or 1000
	return {
		Now = function(): number
			return now
		end,
		Advance = function(seconds: number)
			now += seconds
		end,
	}
end

------------------------------------------------------------------------------------------------
-- Recorder: last payload per user, every payload, every security report
------------------------------------------------------------------------------------------------

export type Report = { Player: Player?, Category: string, Severity: string, Detail: string? }

export type Recorder = {
	Publish: (player: Player, payload: any) -> (),
	Report: (player: Player?, category: string, severity: any, detail: string?) -> (),
	Last: (userId: number) -> any,
	Count: (userId: number) -> number,
	Reports: { Report },
	ReportCount: (category: string?) -> number,
	LastReport: () -> Report?,
	Clear: () -> (),
}

function SocialFakes.recorder(): Recorder
	local last: { [number]: any } = {}
	local counts: { [number]: number } = {}
	local recorder = { Reports = {} :: { Report } }

	function recorder.Publish(player: Player, payload: any)
		last[player.UserId] = payload
		counts[player.UserId] = (counts[player.UserId] or 0) + 1
	end

	function recorder.Report(player: Player?, category: string, severity: any, detail: string?)
		table.insert(recorder.Reports, { Player = player, Category = category, Severity = severity, Detail = detail })
	end

	function recorder.Last(userId: number): any
		return last[userId]
	end

	function recorder.Count(userId: number): number
		return counts[userId] or 0
	end

	function recorder.ReportCount(category: string?): number
		if category == nil then
			return #recorder.Reports
		end
		local count = 0
		for _, entry in recorder.Reports do
			if entry.Category == category then
				count += 1
			end
		end
		return count
	end

	function recorder.LastReport(): Report?
		return recorder.Reports[#recorder.Reports]
	end

	function recorder.Clear()
		table.clear(last)
		table.clear(counts)
		table.clear(recorder.Reports)
	end

	return recorder :: any
end

------------------------------------------------------------------------------------------------
-- Fake MatchService (the CONTRACTS.md §MatchService surface matchmaking uses)
------------------------------------------------------------------------------------------------

export type FakeMatchService = {
	Phase: string,
	Started: { any }, -- MatchSettings passed to StartMatch, in order
	FailWith: string?, -- StartMatch raises this when set
	MatchEnded: any,
	StartMatch: (self: FakeMatchService, settings: any) -> string,
	GetPhase: (self: FakeMatchService) -> string,
	-- Test helper: ends the match (phase -> Waiting) and fires MatchEnded with MatchResults-like data.
	EndMatch: (self: FakeMatchService, matchId: string) -> (),
}

function SocialFakes.matchService(): FakeMatchService
	local fake: FakeMatchService
	fake = {
		Phase = "Waiting",
		Started = {},
		FailWith = nil,
		MatchEnded = Signal.new(),
		StartMatch = function(self: FakeMatchService, settings: any): string
			if self.FailWith then
				error(self.FailWith, 0)
			end
			table.insert(self.Started, settings)
			self.Phase = "Loading"
			return "FAKE-MATCH-" .. tostring(#self.Started)
		end,
		GetPhase = function(self: FakeMatchService): string
			return self.Phase
		end,
		EndMatch = function(self: FakeMatchService, matchId: string)
			self.Phase = "Waiting"
			self.MatchEnded:Fire({ MatchId = matchId, ModeId = "Fake", MapId = "Fake" })
		end,
	}
	return fake
end

------------------------------------------------------------------------------------------------
-- Logging
------------------------------------------------------------------------------------------------

local SILENT_TAG = "SocialSpecs"

-- A logger whose output is switched off (for specs that provoke expected warnings).
function SocialFakes.silentLog(): Log.Logger
	Log.SetTagLevel(SILENT_TAG, "Off")
	return Log.new(SILENT_TAG)
end

------------------------------------------------------------------------------------------------
-- Isolated Net server endpoint (the real Chat 01 pipeline, detached from the game)
------------------------------------------------------------------------------------------------

export type SentMessage = { Name: string, Player: Player?, Payload: any }
export type Violation = { Player: Player, Name: string, Reason: string, Detail: string? }

export type NetHarness = {
	Server: Net.ServerApi,
	Sent: { SentMessage },
	Violations: { Violation },
	Advance: (seconds: number) -> (),
	Destroy: () -> (),
}

-- A Net server endpoint on a detached folder with every Remotes entry, a recording transport, a
-- manual rate-limit clock and a violation recorder. Call Destroy() when done.
function SocialFakes.netServer(): NetHarness
	local container = Instance.new("Folder")
	container.Name = "SocialNetHarness"
	local sent: { SentMessage } = {}
	local violations: { Violation } = {}
	local now = 1000
	local server = Net._createServer({
		Parent = container :: Instance,
		Clock = function(): number
			return now
		end,
		GetPlayers = function(): { Player }
			return {}
		end,
		Transport = {
			FireClient = function(remote: Instance, player: Player, payload: any)
				table.insert(sent, { Name = remote.Name, Player = player, Payload = payload })
			end,
			FireAllClients = function(remote: Instance, payload: any)
				table.insert(sent, { Name = remote.Name, Player = nil, Payload = payload })
			end,
			FireServer = function() end,
		},
	})
	server.SetViolationHandler(function(player: Player, name: string, reason: string, detail: string?)
		table.insert(violations, { Player = player, Name = name, Reason = reason, Detail = detail })
	end)
	server.Init()
	return {
		Server = server,
		Sent = sent,
		Violations = violations,
		Advance = function(seconds: number)
			now += seconds
		end,
		Destroy = function()
			server._Destroy()
			container:Destroy()
		end,
	}
end

return SocialFakes
