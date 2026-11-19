--!strict
--[[
	Commands/quests — a player's quests of the week with their progress (reference/quests/PLAN.md §7).
	Owner: weekly quests build, server helper, 2026-10-10. Contract: reference/admin_panel/CONTRACT.md §4.2
	(definition), §4.5 (ctx: Lines), §5 (Player); reference/quests/CONTRACT.md §3 (QuestService:GetQuests).

	Reads QuestService:GetQuests (a copy; never writes) and answers with ctx.Lines: one line per quest (tier, text,
	progress / target, reward, done) and when the week resets. Players only, no bots.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QuestWeek = require(ReplicatedStorage.Shared.Quests.QuestWeek)

-- 1234567 -> "1,234,567"
local function commas(value: any): string
	if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return "?"
	end
	local text = string.format("%d", math.floor(value))
	local sign, digits = string.match(text, "^(%-?)(%d+)$")
	if digits == nil then
		return text
	end
	local grouped = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(grouped, 1, 1) == "," then
		grouped = string.sub(grouped, 2)
	end
	return (sign or "") .. grouped
end

local function now(ctx: any): number
	local effects = ctx.Effects
	if type(effects) == "table" and type(effects.Now) == "function" then
		local ok, value = pcall(effects.Now)
		if ok and type(value) == "number" then
			return value
		end
	end
	return os.time()
end

local function run(ctx: any, target: any): any
	if type(target) ~= "table" or target.Kind ~= "Player" or target.Player == nil then
		return ctx.Fail("Pick a player")
	end
	local service = ctx.Services.QuestService
	if service == nil then
		return ctx.Fail("Quests aren't available")
	end
	local quests = service:GetQuests(target.Player)
	if type(quests) ~= "table" then
		return ctx.Fail("%s's profile isn't loaded yet", target.Name)
	end
	if type(quests.Slots) ~= "table" or #quests.Slots == 0 then
		return ctx.Ok("%s has no quests drawn yet", target.Name)
	end
	local lines: { string } = {}
	for index, slot in quests.Slots do
		local reward = if type(slot.Reward) == "table" then slot.Reward else {}
		local done = slot.Paid == true or (type(slot.Progress) == "number" and slot.Progress >= slot.Target)
		table.insert(
			lines,
			string.format(
				"%d. %s: %s, %s/%s, %s %s%s",
				index,
				tostring(slot.Tier),
				tostring(slot.Text),
				commas(slot.Progress),
				commas(slot.Target),
				commas(reward.Amount),
				string.lower(tostring(reward.Kind)),
				if done then " (done)" else ""
			)
		)
	end
	if type(quests.ResetsAt) == "number" and quests.ResetsAt > 0 then
		table.insert(lines, "Resets in " .. QuestWeek.timeLeftText(quests.ResetsAt - now(ctx)))
	end
	return ctx.Lines(string.format("Quests for %s (week %s)", target.Name, tostring(quests.Week)), lines)
end

return {
	Name = "quests",
	Group = "Data",
	Description = "Show a player's quests of the week and their progress",
	Order = 440,
	Args = {
		{ Name = "player", Type = "Player" },
	},
	Run = run,
}
