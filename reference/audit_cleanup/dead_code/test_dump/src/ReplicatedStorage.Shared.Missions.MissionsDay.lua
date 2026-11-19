--!strict
--[[
	Missions/MissionsDay — which mission day a server time falls in and when it resets (reference/missions/PLAN.md §4,
	D2 / D4: DAILY and RESET reset at 00:00 UTC). Day n starts at n * 86400 + DayOffsetHours h (unix seconds, UTC).
	Server time only (os.time on the server, workspace:GetServerTimeNow on a client); pure.

		MissionsDay.dayOf(unix, config?) -> number        the day index (20761 = 2026-11-04)
		MissionsDay.startsAt(day, config?) -> number      unix time the day starts
		MissionsDay.resetsAt(day, config?) -> number      unix time the day ends (= the next one starts)
		MissionsDay.timeLeftText(seconds) -> string       the timers' text: QuestWeek.timeLeftText ("19H 14M" / "59M 59S")

	Owner: Missions build, ms-systems (2026-11-04).
]]

local MissionsConfig = require(script.Parent.Parent.Config.MissionsConfig)
local QuestWeek = require(script.Parent.Parent.Quests.QuestWeek)

local MissionsDay = {}

MissionsDay.Seconds = 86400

type DayConfig = { DayOffsetHours: number }

local function offset(config: DayConfig?): number
	local source: DayConfig = config or (MissionsConfig :: any)
	local hours = source.DayOffsetHours
	return if type(hours) == "number" and hours == hours then hours * 3600 else 0
end

function MissionsDay.dayOf(unix: number, config: DayConfig?): number
	return math.floor((unix - offset(config)) / MissionsDay.Seconds)
end

function MissionsDay.startsAt(day: number, config: DayConfig?): number
	return day * MissionsDay.Seconds + offset(config)
end

function MissionsDay.resetsAt(day: number, config: DayConfig?): number
	return MissionsDay.startsAt(day + 1, config)
end

function MissionsDay.timeLeftText(seconds: number): string
	return QuestWeek.timeLeftText(seconds)
end

return table.freeze(MissionsDay)
