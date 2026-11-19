--!strict
--[[
	Commands/questweek — a fresh draw of a player's quests for this week, as the weekly reset makes it (testing the
	reset; reference/quests/PLAN.md §7). Owner: weekly quests build, server helper, 2026-10-10. Contract:
	reference/admin_panel/CONTRACT.md §4.2 (definition), §4.5 (ctx: Lines), §5 (Player); reference/quests/
	CONTRACT.md §3 (QuestService:Redraw).

	QuestService:Redraw: the current quests become "last week" (avoided by the draw) and three new ones start from
	zero (they can be completed and paid again: an admin tool). Players only, no bots. In Studio this writes the
	Studio profile store (or the Studio mock), and the result says so.
]]

local REASONS: { [string]: string } = {
	Disabled = "quests are switched off (QuestConfig.Enabled)",
	NotLoaded = "profile isn't loaded yet",
	NotReady = "quests aren't ready yet",
	Released = "is leaving the server",
	LockLost = "profile is locked by another server",
}

local function storeNote(ctx: any): string
	if not ctx.IsStudio then
		return ""
	end
	local kind: any = nil
	pcall(function()
		kind = ctx.Services.DataService:GetStoreKind()
	end)
	return if kind == "Mock" then " (Studio mock store)" else " (Studio profile store)"
end

local function run(ctx: any, target: any): any
	if type(target) ~= "table" or target.Kind ~= "Player" or target.Player == nil then
		return ctx.Fail("Pick a player")
	end
	local service = ctx.Services.QuestService
	if service == nil then
		return ctx.Fail("Quests aren't available")
	end
	local ok, why = service:Redraw(target.Player)
	if not ok then
		local reason = if why == nil then "unknown error" else tostring(why)
		return ctx.Fail("Couldn't draw new quests for %s: %s", target.Name, REASONS[reason] or reason)
	end
	local quests = service:GetQuests(target.Player)
	local lines: { string } = {}
	if type(quests) == "table" and type(quests.Slots) == "table" then
		for index, slot in quests.Slots do
			table.insert(lines, string.format("%d. %s: %s", index, tostring(slot.Tier), tostring(slot.Text)))
		end
	end
	return ctx.Lines(string.format("New quests for %s this week%s", ctx.Describe(target), storeNote(ctx)), lines)
end

return {
	Name = "questweek",
	Group = "Data",
	Description = "Draw a player's quests for this week again, as the weekly reset does",
	Order = 450,
	Args = {
		{ Name = "player", Type = "Player" },
	},
	Run = run,
}
