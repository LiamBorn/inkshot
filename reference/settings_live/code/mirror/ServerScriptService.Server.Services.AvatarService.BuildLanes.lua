--!strict
--[[
	BuildLanes — which queued avatar template build may start now, and when a player's failed avatar fetch
	is tried again (private helper of AvatarService; Chat 38, user report 2026-10-04: "when I join the game it
	makes me a bacon / default avatar"). Pure: no Instances, no yields.

	Two lanes:
	  * Priority — players and the Default template: never queued behind bot builds. A fresh server starts
	    with a whole bot team to dress (each bot job may wait for the random-avatar pool), so a joining
	    player's own template used to wait in line for up to a minute, showing the Default (generated)
	    avatar meanwhile. Limited to `Priority` builds at once.
	  * Bot — random / friends' looks, at most `Bot` builds at once (AvatarConfig.MaxConcurrentBuilds).
	Within a lane the queue order holds (front first).

	Retries: a player whose description could not be fetched wears a fallback look; the fetch is tried again
	after RetryAfter[1], [2], ... seconds (the last wait repeats `Repeat` more times), and only a real
	description is then published.

		BuildLanes.lane(kind) -> "Priority" | "Bot"
		BuildLanes.pick(queue, running, limits) -> index?     -- the next job to start (cancelled ones first out)
		BuildLanes.retryDelay(round, waits, repeats?) -> number?
]]

export type Lane = "Priority" | "Bot"
export type QueuedJob = { Kind: string, Cancelled: boolean }
export type Counts = { Priority: number, Bot: number }

local BuildLanes = {}

function BuildLanes.lane(kind: string): Lane
	return if kind == "Bot" then "Bot" else "Priority"
end

--[[
	The index of the next queued job allowed to start with `running` builds per lane, or nil. A cancelled job
	is returned too (the caller drops it without starting it), so the queue never clogs.
]]
function BuildLanes.pick<J>(queue: { J }, running: Counts, limits: Counts): number?
	local botFree = running.Bot < limits.Bot
	local priorityFree = running.Priority < limits.Priority
	for index, entry in queue do
		local job: QueuedJob = entry :: any -- any job table with Kind and Cancelled
		if job.Cancelled then
			return index
		end
		local lane = BuildLanes.lane(job.Kind)
		if lane == "Priority" and priorityFree then
			return index
		elseif lane == "Bot" and botFree then
			return index
		end
	end
	return nil
end

-- Seconds before retry `round` (1-based) of a failed player fetch; nil when no retry is left.
function BuildLanes.retryDelay(round: number, waits: { number }, repeats: number?): number?
	local count = #waits
	if count == 0 or round < 1 or round ~= round then
		return nil
	end
	if round <= count then
		return waits[round]
	end
	if round - count <= (repeats or 0) then
		return waits[count]
	end
	return nil
end

return table.freeze(BuildLanes)
