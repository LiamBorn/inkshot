--!strict
--[[
	QuestWeek — which quest week a server time falls in, when it resets, and the panel's countdown text
	(reference/quests/PLAN.md §4.3). Week n starts at QuestConfig.WeekAnchor + ResetOffsetHours h + n weeks
	(345600 = Monday 1970-01-05 00:00 UTC), so every week resets on Monday 00:00 UTC unless the offset moves it.
	Server time only (os.time on the server, workspace:GetServerTimeNow on a client); pure.

		QuestWeek.weekOf(unix, config?) -> number         the week index (2961 = Mon 2026-10-05 .. Mon 2026-10-12)
		QuestWeek.startsAt(week, config?) -> number       unix time the week starts
		QuestWeek.resetsAt(week, config?) -> number       unix time the week ends (= the next one starts)
		QuestWeek.timeLeftText(seconds) -> string         "6D 23H 59M" / "23H 59M" / "59M 59S" / "00M 00S"

	Owner: weekly quests build (lead), 2026-10-10.
]]

local QuestConfig = require(script.Parent.Parent.Config.QuestConfig)

local QuestWeek = {}

QuestWeek.Seconds = 604800

type WeekConfig = { WeekAnchor: number, ResetOffsetHours: number }

local function origin(config: WeekConfig?): number
	local source: WeekConfig = config or (QuestConfig :: any)
	return source.WeekAnchor + source.ResetOffsetHours * 3600
end

function QuestWeek.weekOf(unix: number, config: WeekConfig?): number
	return math.floor((unix - origin(config)) / QuestWeek.Seconds)
end

function QuestWeek.startsAt(week: number, config: WeekConfig?): number
	return origin(config) + week * QuestWeek.Seconds
end

function QuestWeek.resetsAt(week: number, config: WeekConfig?): number
	return QuestWeek.startsAt(week + 1, config)
end

-- The time left in the panel's style (the bundle card's zero-padded "100D 00H 43M 23S" family): days, hours and
-- minutes while a day or more is left, hours and minutes under a day, minutes and seconds under an hour.
function QuestWeek.timeLeftText(seconds: number): string
	local s = if seconds == seconds and seconds > 0 then math.floor(seconds) else 0
	local days = s // 86400
	local hours = (s % 86400) // 3600
	local minutes = (s % 3600) // 60
	local secs = s % 60
	if days > 0 then
		return string.format("%dD %02dH %02dM", days, hours, minutes)
	elseif hours > 0 then
		return string.format("%02dH %02dM", hours, minutes)
	end
	return string.format("%02dM %02dS", minutes, secs)
end

return table.freeze(QuestWeek)
