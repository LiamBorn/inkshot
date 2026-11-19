--!strict
--[[
	Commands/quest — sets, completes or rerolls one of a player's quests (reference/quests/PLAN.md §7).
	Owner: weekly quests build, server helper, 2026-10-10. Contract: reference/admin_panel/CONTRACT.md §4.2
	(definition), §4.5 (ctx), §5 (Player, Number, Choice); reference/quests/CONTRACT.md §3.

	  set n     QuestService:SetProgress(player, slot, n): clamped to 0..target; reaching the target completes it
	  complete  QuestService:Complete(player, slot): the coins are paid at once (one DataService:Update with the
	            Paid mark), the save is requested and every client gets the QuestComplete message (the eruption)
	  reroll    QuestService:Reroll(player, slot): a fresh quest of the same tier, progress 0. (audit 2026-11-12,
	            server_meta#13) Never a paid quest: complete-then-reroll paid the same slot again and again.
	A done (paid) quest can't be set or completed again. Players only, no bots. In Studio this writes the Studio
	profile store (or the Studio mock), and the result says so.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)

local MAX_PROGRESS = 1000000

local REASONS: { [string]: string } = {
	NoQuest = "has no quest in that slot",
	AlreadyDone = "already finished that quest",
	NoReplacement = "has no other quest that fits that slot",
	Disabled = "quests are switched off (QuestConfig.Enabled)",
	NotLoaded = "profile isn't loaded yet",
	NotReady = "quests aren't ready yet",
	Released = "is leaving the server",
	LockLost = "profile is locked by another server",
	BadArgs = "bad slot or amount",
}

local function reasonText(reason: any): string
	local text = if reason == nil then "unknown error" else tostring(reason)
	return REASONS[text] or text
end

-- " (Studio profile store)" in Studio: the data commands say which store they wrote.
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

local function slotOf(service: any, player: any, index: number): any
	local quests = service:GetQuests(player)
	return if type(quests) == "table" and type(quests.Slots) == "table" then quests.Slots[index] else nil
end

local function run(ctx: any, target: any, index: any, action: any, amount: any): any
	if type(target) ~= "table" or target.Kind ~= "Player" or target.Player == nil then
		return ctx.Fail("Pick a player")
	end
	local service = ctx.Services.QuestService
	if service == nil then
		return ctx.Fail("Quests aren't available")
	end
	if type(index) ~= "number" or index ~= index or index < 1 or index > QuestConfig.SlotsPerWeek then
		return ctx.Fail("Pick a quest slot from 1 to %d", QuestConfig.SlotsPerWeek)
	end
	index = math.floor(index)
	local player = target.Player
	local who = ctx.Describe(target)
	local whose = if who == "you" then "your" else who .. "'s"
	local ok, why
	if action == "set" then
		if type(amount) ~= "number" or amount ~= amount or amount < 0 or amount > MAX_PROGRESS then
			return ctx.Fail("Pick a progress from 0 to %d", MAX_PROGRESS)
		end
		ok, why = service:SetProgress(player, index, amount)
	elseif action == "complete" then
		ok, why = service:Complete(player, index)
	elseif action == "reroll" then
		ok, why = service:Reroll(player, index)
	else
		return ctx.Fail("Pick set, complete or reroll")
	end
	if not ok then
		return ctx.Fail("Couldn't change %s quest %d: %s %s", whose, index, target.Name, reasonText(why))
	end
	local slot = slotOf(service, player, index)
	local where = storeNote(ctx)
	if slot == nil then
		return ctx.Ok("Changed %s quest %d%s", whose, index, where)
	end
	if action == "reroll" then
		return ctx.Ok("Rerolled %s quest %d: %s%s", whose, index, tostring(slot.Text), where)
	end
	if slot.Paid == true then
		local reward = if type(slot.Reward) == "table" then slot.Reward else {}
		return ctx.Ok(
			"Completed %s quest %d (%s): +%s %s%s",
			whose,
			index,
			tostring(slot.Text),
			tostring(reward.Amount),
			string.lower(tostring(reward.Kind)),
			where
		)
	end
	return ctx.Ok("Set %s quest %d to %s/%s (%s)%s", whose, index, tostring(slot.Progress), tostring(slot.Target), tostring(slot.Text), where)
end

return {
	Name = "quest",
	Group = "Data",
	Description = "Set, complete or reroll one of a player's quests",
	Order = 445,
	Args = {
		{ Name = "player", Type = "Player" },
		{
			Name = "slot",
			Type = "Number",
			Options = { Min = 1, Max = QuestConfig.SlotsPerWeek, Integer = true, Presets = { 1, 2, 3 } },
		},
		{ Name = "action", Type = "Choice", Options = { Choices = { "set", "complete", "reroll" } } },
		{
			Name = "progress",
			Type = "Number",
			When = { Arg = "action", Is = { "set" } },
			Options = { Min = 0, Max = MAX_PROGRESS, Integer = true, Presets = { 0, 1, 10, 100 } },
		},
	},
	Run = run,
}
