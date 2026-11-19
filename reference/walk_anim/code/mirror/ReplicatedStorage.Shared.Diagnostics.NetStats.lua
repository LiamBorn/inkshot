--!strict
--[[
	NetStats — a traffic meter for Net.SetMeter: messages and estimated bytes per remote, per
	direction, plus the receive CPU time recorded into PerfProbe as "Recv.<Message>".

		local stats = NetStats.new()
		Net.SetMeter(stats.Meter)  ...  Net.SetMeter(nil)
		stats:Snapshot() --> { Sent = { [name] = Counter }, Received = { [name] = Counter } }

	Sent counts every copy (a FireList to 3 players = 3 messages); on the server, divide by the player
	count for "per client". Bytes are Net.EstimatePayloadBytes (a conservative estimate of the Roblox
	wire size, type tags and key names included); compare with Stats.DataReceiveKbps for the real
	total, which also includes attribute/instance replication.
	Owner: Chat 25 (Documentation/PERFORMANCE.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PerfProbe = require(script.Parent.PerfProbe)

export type Counter = {
	Messages: number,
	Bytes: number,
}

export type Snapshot = {
	Sent: { [string]: Counter },
	Received: { [string]: Counter },
}

export type NetStats = {
	Meter: Net.Meter,
	Snapshot: (self: NetStats) -> Snapshot,
	Reset: (self: NetStats) -> (),
}

local NetStats = {}

local function add(counters: { [string]: Counter }, name: string, messages: number, bytes: number)
	local counter = counters[name]
	if counter == nil then
		counters[name] = { Messages = messages, Bytes = bytes }
	else
		counter.Messages += messages
		counter.Bytes += bytes
	end
end

local function copy(counters: { [string]: Counter }): { [string]: Counter }
	local result: { [string]: Counter } = {}
	for name, counter in counters do
		result[name] = { Messages = counter.Messages, Bytes = counter.Bytes }
	end
	return result
end

-- recordTimes = false keeps PerfProbe out of it (unit specs).
function NetStats.new(recordTimes: boolean?): NetStats
	local sent: { [string]: Counter } = {}
	local received: { [string]: Counter } = {}
	local labels: { [string]: string } = {}
	local timed = recordTimes ~= false

	local meter: Net.Meter = {
		OnSend = function(name: string, payload: any, recipients: number)
			add(sent, name, recipients, Net.EstimatePayloadBytes(payload) * recipients)
		end,
		OnReceive = function(name: string, payload: any, seconds: number)
			add(received, name, 1, Net.EstimatePayloadBytes(payload))
			if timed then
				local label = labels[name]
				if label == nil then
					label = "Recv." .. name
					labels[name] = label
				end
				PerfProbe.Record(label, seconds)
			end
		end,
	}

	local stats = {} :: NetStats
	stats.Meter = meter

	function stats.Snapshot(_self: NetStats): Snapshot
		return { Sent = copy(sent), Received = copy(received) }
	end

	function stats.Reset(_self: NetStats)
		table.clear(sent)
		table.clear(received)
	end

	return stats
end

return NetStats
