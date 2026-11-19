--!strict
--[[
	QueueModel — the matchmaking status panel's model, pure. It merges what the client asked for
	(RequestJoinQueue / RequestLeaveQueue) with what QueueService answered (QueueStatus) and
	MatchmakingService announced (MatchFound), and reports refused joins so the PLAY screen can
	mark playlists unavailable.

	QueueStatus.State: Idle | Searching | Found | Joining (Types/Net). The panel is active while a
	request is in flight or the state is not Idle. SearchStartedAt is server time
	(workspace:GetServerTimeNow()); the view needs `serverNow` for the elapsed clock.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local Format = require(ReplicatedStorage.Shared.Utilities.Format) -- (2026-11-13, Modular) the shared m:ss clock

export type Phase = "Idle" | "Requesting" | "Cancelling" | "Searching" | "Found" | "Joining"

export type Outcome = {
	Kind: "Started" | "Refused" | "Ended" | "Found",
	QueueId: string?,
	Reason: string?,
}

export type Queue = {
	Phase: Phase,
	QueueId: string?,
	RequestedAt: number?,
	SearchStartedAt: number?, -- server time
	EstimatedWait: number?,
	Found: NetTypes.MatchFound?,
	LastReason: string?,
}

export type View = {
	Active: boolean,
	Phase: Phase,
	QueueId: string?,
	Elapsed: number?, -- seconds searching
	ElapsedText: string,
	WaitText: string,
	CanCancel: boolean,
}

local QueueModel = {}

QueueModel.RequestTimeout = 6 -- seconds without an answer before a request is dropped

function QueueModel.new(): Queue
	return {
		Phase = "Idle",
		QueueId = nil,
		RequestedAt = nil,
		SearchStartedAt = nil,
		EstimatedWait = nil,
		Found = nil,
		LastReason = nil,
	}
end

QueueModel.clock = Format.clock -- (2026-11-13, Modular) one copy, Shared.Utilities.Format (it was this function, byte for byte)

-- The client sent RequestJoinQueue for `queueId`.
function QueueModel.onRequest(queue: Queue, queueId: string, now: number)
	queue.Phase = "Requesting"
	queue.QueueId = queueId
	queue.RequestedAt = now
	queue.Found = nil
	queue.LastReason = nil
end

-- The client sent RequestLeaveQueue.
function QueueModel.onCancel(queue: Queue, now: number)
	if queue.Phase == "Idle" then
		return
	end
	queue.Phase = "Cancelling"
	queue.RequestedAt = now
end

-- (Chat 27B) Reasons that describe a transition, not an outcome: the old search of a player who
-- queued again ends with "Requeued" right before the new search's Searching status.
local TRANSIENT: { [string]: boolean } = { Requeued = true }

--[[
	A QueueStatus arrived. Returns what it meant for the player: a search started, a join was
	refused (Reason says why; nil from an older server), a search ended (with its Reason), or a match
	was found; nil when nothing notable.
]]
function QueueModel.onStatus(queue: Queue, status: NetTypes.QueueStatus, _now: number): Outcome?
	local state = status.State
	local previous = queue.Phase
	local requestedId = queue.QueueId
	local reason = status.Reason
	if state == "Idle" and reason ~= nil and TRANSIENT[reason] then
		return nil -- the next status (Searching) says where the player is
	end
	if state == "Searching" then
		-- A request for another playlist refused while an older search keeps running.
		local refused = previous == "Requesting"
			and reason ~= nil
			and not TRANSIENT[reason]
			and requestedId ~= nil
			and status.QueueId ~= nil
			and status.QueueId ~= requestedId
		queue.Phase = "Searching"
		queue.QueueId = status.QueueId or requestedId
		queue.SearchStartedAt = status.SearchStartedAt
		queue.EstimatedWait = status.EstimatedWait
		queue.RequestedAt = nil
		if refused then
			queue.LastReason = reason
			return { Kind = "Refused", QueueId = requestedId, Reason = reason }
		end
		if previous ~= "Searching" then
			return { Kind = "Started", QueueId = queue.QueueId, Reason = nil }
		end
		return nil
	elseif state == "Found" or state == "Joining" then
		queue.Phase = state
		queue.QueueId = status.QueueId or requestedId
		queue.RequestedAt = nil
		if previous ~= "Found" and previous ~= "Joining" then
			return { Kind = "Found", QueueId = queue.QueueId, Reason = nil }
		end
		return nil
	end
	-- Idle
	queue.Phase = "Idle"
	queue.RequestedAt = nil
	queue.SearchStartedAt = nil
	queue.EstimatedWait = nil
	queue.LastReason = status.Reason
	if previous == "Requesting" then
		return { Kind = "Refused", QueueId = requestedId, Reason = status.Reason }
	elseif previous == "Searching" and status.Reason ~= nil then
		return { Kind = "Ended", QueueId = requestedId, Reason = status.Reason }
	end
	return nil
end

function QueueModel.onMatchFound(queue: Queue, payload: NetTypes.MatchFound)
	queue.Found = payload
	if queue.Phase == "Searching" or queue.Phase == "Requesting" then
		queue.Phase = "Found"
	end
end

-- A match started or the player left the lobby: the panel has nothing more to show.
function QueueModel.reset(queue: Queue)
	queue.Phase = "Idle"
	queue.RequestedAt = nil
	queue.SearchStartedAt = nil
	queue.EstimatedWait = nil
	queue.Found = nil
end

-- Drops a request the server never answered. Returns the refusal outcome when it did.
function QueueModel.step(queue: Queue, now: number): Outcome?
	local requestedAt = queue.RequestedAt
	if requestedAt == nil or now - requestedAt < QueueModel.RequestTimeout then
		return nil
	end
	local phase = queue.Phase
	queue.RequestedAt = nil
	if phase == "Requesting" then
		queue.Phase = "Idle"
		return { Kind = "Refused", QueueId = queue.QueueId, Reason = "NoResponse" }
	elseif phase == "Cancelling" then
		queue.Phase = "Idle"
	end
	return nil
end

function QueueModel.view(queue: Queue, serverNow: number): View
	local phase = queue.Phase
	local elapsed: number? = nil
	if phase == "Searching" and queue.SearchStartedAt ~= nil then
		elapsed = math.max(0, serverNow - queue.SearchStartedAt)
	end
	local waitText = ""
	local wait = queue.EstimatedWait
	if phase == "Searching" and wait ~= nil and wait == wait then
		waitText = if wait < 5 then "starting soon" else "about " .. QueueModel.clock(wait)
	end
	return {
		Active = phase ~= "Idle",
		Phase = queue.Phase,
		QueueId = queue.QueueId,
		Elapsed = elapsed,
		ElapsedText = if elapsed ~= nil then QueueModel.clock(elapsed) else "0:00",
		WaitText = waitText,
		CanCancel = phase == "Searching" or phase == "Requesting",
	}
end

return QueueModel
