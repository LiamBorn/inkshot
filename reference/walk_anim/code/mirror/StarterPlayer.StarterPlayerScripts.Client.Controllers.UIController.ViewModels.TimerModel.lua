--!strict
--[[
	TimerModel — match timer presentation (INKWAVE_Systems.md §3.1, §9 "Timer").

	* `format`: "m:ss" of the remaining time rounded UP (a timer never shows 0:00 while time is left).
	* `style`: Normal; LastMinute (<= 60 s, only when the match is longer than a minute: dark purple
	  pill, yellow digits); FinalTen (<= 10 s: red, glowing, bumps every second).
	* Tracker (`TimerModel.new()`): turns remaining-time samples into one-shot events — "OneMinute"
	  once when crossing 60 s from above, "Count" (10..1) once per whole second, "Expired" at 0.
]]

export type TimerStyle = "Normal" | "LastMinute" | "FinalTen"
export type TimerEvent = { Kind: "OneMinute" | "Count" | "Expired", Value: number? }

export type Tracker = {
	Update: (self: Tracker, remaining: number) -> { TimerEvent },
	Reset: (self: Tracker) -> (),
	_lastWhole: number?,
	_sawAboveMinute: boolean,
	_oneMinuteFired: boolean,
}

local TimerModel = {}

local LAST_MINUTE = 60
local FINAL_TEN = 10

function TimerModel.wholeSeconds(remaining: number): number
	if remaining ~= remaining or remaining <= 0 then
		return 0
	end
	if remaining == math.huge then
		return 5999
	end
	return math.ceil(remaining)
end

function TimerModel.format(remaining: number): string
	local total = TimerModel.wholeSeconds(remaining)
	return string.format("%d:%02d", total // 60, total % 60)
end

function TimerModel.style(remaining: number, duration: number?): TimerStyle
	local total = TimerModel.wholeSeconds(remaining)
	if total <= FINAL_TEN then
		return "FinalTen"
	elseif total <= LAST_MINUTE and (duration == nil or duration > LAST_MINUTE) then
		return "LastMinute"
	end
	return "Normal"
end

-- The big centre countdown number for `remaining`, or nil outside the final ten seconds.
function TimerModel.countdownValue(remaining: number): number?
	local total = TimerModel.wholeSeconds(remaining)
	if total >= 1 and total <= FINAL_TEN then
		return total
	end
	return nil
end

local function update(self: Tracker, remaining: number): { TimerEvent }
	local events: { TimerEvent } = {}
	local whole = TimerModel.wholeSeconds(remaining)
	local last = self._lastWhole
	if last == nil or whole > last + 1 then
		-- First sample, or the clock jumped up (new match): re-arm.
		self._lastWhole = whole
		self._sawAboveMinute = whole > LAST_MINUTE
		self._oneMinuteFired = false
		if whole >= 1 and whole <= FINAL_TEN then
			table.insert(events, { Kind = "Count", Value = whole })
		end
		return events
	end
	if whole == last then
		return events
	end
	if whole > LAST_MINUTE then
		self._sawAboveMinute = true
	end
	if self._sawAboveMinute and not self._oneMinuteFired and last > LAST_MINUTE and whole <= LAST_MINUTE then
		self._oneMinuteFired = true
		table.insert(events, { Kind = "OneMinute" })
	end
	if whole < last and whole >= 1 and whole <= FINAL_TEN then
		table.insert(events, { Kind = "Count", Value = whole })
	end
	if whole == 0 and last > 0 then
		table.insert(events, { Kind = "Expired" })
	end
	self._lastWhole = whole
	return events
end

local function reset(self: Tracker)
	self._lastWhole = nil
	self._sawAboveMinute = false
	self._oneMinuteFired = false
end

function TimerModel.new(): Tracker
	return {
		Update = update,
		Reset = reset,
		_lastWhole = nil,
		_sawAboveMinute = false,
		_oneMinuteFired = false,
	}
end

return TimerModel
