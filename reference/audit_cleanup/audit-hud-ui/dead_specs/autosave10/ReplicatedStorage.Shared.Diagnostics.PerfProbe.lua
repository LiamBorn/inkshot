--!strict
--[[
	PerfProbe — opt-in CPU timing of hot code, per label (a service, controller or remote).
	One probe per Luau VM: the server and every client measure their own work.

		RunService.Heartbeat:Connect(PerfProbe.Wrap("PaintService", function(dt: number) ... end))
		PerfProbe.SetEnabled(true)  ...  PerfProbe.Snapshot()  ...  PerfProbe.SetEnabled(false)

	* Wrap(label, fn) returns a function that calls fn with the same arguments. While the probe is
	  disabled (the default; only a perf capture enables it) that costs one extra call and one boolean
	  check. While enabled, each call is timed with os.clock() and added to the label (calls, total,
	  max) and to the frame accumulator.
	* Record(label, seconds) adds a measurement taken elsewhere (the Net traffic meter records remote
	  receive times as "Recv.<Message>").
	* TakeFrameWork() returns the seconds recorded since the previous call and restarts the sum:
	  called once per frame it gives the distribution of total measured work per frame.
	Labels never nest: wrap only top-level per-frame callbacks and remote dispatch, so the per-frame
	sum is not double counted. Use "<Unit>" or "<Unit>.<Part>" labels.
	Owner: Chat 25 (Documentation/PERFORMANCE.md).
]]

export type Entry = {
	Calls: number,
	Total: number, -- seconds
	Max: number, -- seconds (slowest single call)
}

local PerfProbe = {}

local enabled = false
local entries: { [string]: Entry } = {}
local frameWork = 0

function PerfProbe.IsEnabled(): boolean
	return enabled
end

function PerfProbe.SetEnabled(on: boolean)
	if type(on) ~= "boolean" then
		error("PerfProbe.SetEnabled: on must be a boolean", 2)
	end
	enabled = on
end

-- Clears every label and the frame accumulator (the enabled flag is kept).
function PerfProbe.Reset()
	table.clear(entries)
	frameWork = 0
end

function PerfProbe.Record(label: string, seconds: number)
	local entry = entries[label]
	if entry == nil then
		entries[label] = { Calls = 1, Total = seconds, Max = seconds }
	else
		entry.Calls += 1
		entry.Total += seconds
		if seconds > entry.Max then
			entry.Max = seconds
		end
	end
	frameWork += seconds
end

function PerfProbe.Wrap<A...>(label: string, fn: (A...) -> ()): (A...) -> ()
	if type(label) ~= "string" or label == "" then
		error("PerfProbe.Wrap: label must be a non-empty string", 2)
	end
	if type(fn) ~= "function" then
		error("PerfProbe.Wrap: fn must be a function", 2)
	end
	return function(...: A...)
		if not enabled then
			fn(...)
			return
		end
		local started = os.clock()
		fn(...)
		PerfProbe.Record(label, os.clock() - started)
	end
end

-- Seconds recorded since the previous call (all labels together).
function PerfProbe.TakeFrameWork(): number
	local work = frameWork
	frameWork = 0
	return work
end

-- A copy of every label's totals.
function PerfProbe.Snapshot(): { [string]: Entry }
	local copy: { [string]: Entry } = {}
	for label, entry in entries do
		copy[label] = { Calls = entry.Calls, Total = entry.Total, Max = entry.Max }
	end
	return copy
end

return PerfProbe
