--!strict
--[[
	RequestGate — per-combatant request bookkeeping for sub-weapon and special requests (pure: the
	caller passes the clock, so specs drive it deterministically). Used by BombService
	(RequestThrowBomb) and SpecialService (RequestUseSpecial / RequestSpecialAction).

	* Sequence (NETWORK.md §2.7): per stream ("Throw", "Use", "Action") Seq must strictly increase and
	  jump by at most MaxSequenceJump. Reasons "Duplicate" / "SequenceJump".
	* Clock: |ClientTime - now| <= MaxClientTimeSkew and ClientTime <= now + maxFuture ("ClockSkew").
	* Spacing: ClientTime >= the stream's last accepted ClientTime + interval ("Rate"); commit after
	  every other check passed.
	* SpawnTime: the moment a lag-compensated throw starts = clamp(ClientTime, now - maxLag, now).

		RequestGate.newEntry(): Entry
		RequestGate.CheckSequence(entry, stream, seq, maxJump?): (boolean, string?)   -- commits on success
		RequestGate.PeekSequence(entry, stream): number
		RequestGate.SetSequence(entry, stream, seq)                                     -- specs: hand a Seq back
		RequestGate.CheckClock(clientTime, now, maxSkew?, maxFuture?): (boolean, string?)
		RequestGate.CheckSpacing(entry, stream, clientTime, interval): (boolean, string?)
		RequestGate.CommitTime(entry, stream, clientTime)
		RequestGate.SpawnTime(clientTime, now, maxLag?): number
	Owner: Chat 11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)

export type Entry = {
	LastSeq: { [string]: number },
	LastTime: { [string]: number },
}

local DEFAULT_FUTURE = 0.25

local RequestGate = {}

function RequestGate.newEntry(): Entry
	return { LastSeq = {}, LastTime = {} }
end

function RequestGate.CheckSequence(entry: Entry, stream: string, seq: number, maxJump: number?): (boolean, string?)
	local last = entry.LastSeq[stream] or 0
	if seq ~= seq or seq <= last then
		return false, "Duplicate"
	end
	if seq - last > (maxJump or NetworkConfig.MaxSequenceJump) then
		return false, "SequenceJump"
	end
	entry.LastSeq[stream] = seq
	return true, nil
end

function RequestGate.PeekSequence(entry: Entry, stream: string): number
	return entry.LastSeq[stream] or 0
end

function RequestGate.SetSequence(entry: Entry, stream: string, seq: number)
	entry.LastSeq[stream] = seq
end

function RequestGate.CheckClock(clientTime: number, now: number, maxSkew: number?, maxFuture: number?): (boolean, string?)
	if clientTime ~= clientTime or math.abs(clientTime - now) > (maxSkew or NetworkConfig.MaxClientTimeSkew) then
		return false, "ClockSkew"
	end
	if clientTime > now + (maxFuture or DEFAULT_FUTURE) then
		return false, "ClockSkew"
	end
	return true, nil
end

function RequestGate.CheckSpacing(entry: Entry, stream: string, clientTime: number, interval: number): (boolean, string?)
	local last = entry.LastTime[stream]
	if last ~= nil and clientTime < last + interval then
		return false, "Rate"
	end
	return true, nil
end

function RequestGate.CommitTime(entry: Entry, stream: string, clientTime: number)
	entry.LastTime[stream] = clientTime
end

function RequestGate.SpawnTime(clientTime: number, now: number, maxLag: number?): number
	local lag = maxLag or NetworkConfig.MaxLagCompensation
	return math.clamp(clientTime, now - lag, now)
end

return table.freeze(RequestGate)
