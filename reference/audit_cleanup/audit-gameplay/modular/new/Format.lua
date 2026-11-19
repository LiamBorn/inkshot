--!strict
--[[
	Format — number and time text shared by the shared models and the UI (audit 2026-11-12, "Modular": the same
	formatter existed in three or more identical copies). Exactly the outputs of the copies it replaces; the spec
	Audit/Gameplay/ModularFormat pins each against today's text.

		Format.commas(n) -> string        the whole part (math.floor) with thousands commas, sign kept: 1234567.8 ->
		                                  "1,234,567", -1234 -> "-1,234", -0.5 -> "-1"; a value that does not print as
		                                  digits (nan, inf) comes back as tostring(math.floor(n)). (The copies in
		                                  Quests/QuestDraw, Missions/MissionsTrack and the match HUD's HudCallouts.)
		Format.clock(seconds) -> string   "m:ss" of the whole seconds (math.floor), never below 0:00: 75.9 -> "1:15",
		                                  3600 -> "60:00", -3 -> "0:00". (The copies in MatchmakingController Banner /
		                                  MatchingBar / MatchmakingModel and Menus QueueModel.)
	Owner: audit-gameplay (2026-11-12; reference/audit_cleanup/audit-gameplay/CHANGES.md).
]]

local Format = {}

function Format.commas(n: number): string
	local text = tostring(math.floor(n))
	local sign, digits = string.match(text, "^(%-?)(%d+)$")
	if digits == nil then
		return text
	end
	local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return (sign or "") .. out
end

function Format.clock(seconds: number): string
	local total = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
end

return table.freeze(Format)
