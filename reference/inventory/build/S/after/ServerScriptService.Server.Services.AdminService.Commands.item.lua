--!strict
--[[
	Commands/item — gives players Inventory consumables (InkShot Inventory build, helper S, 2026-10-13; reference/inventory/
	build/CONTRACT.md "Consumables"; mirrors Commands/crate). Contract: reference/admin_panel/CONTRACT.md §4.2 (definition),
	§4.5 (ctx), §4.6 (guards), §5 (Players, Choice, Number).

	  item <players> <XpBoost | CoinBoost | QuestReroll | all> <amount 1..ConsumableConfig.MaxGive>   (aliases giveitem,
	  consumable; the choices are ConsumableConfig.List's ids, so a new item shows up by itself)
	  ConsumableService:Give(player, itemId, amount) per player (and per item for `all`): adds to the profile's
	  Consumables, clamped to ConsumableConfig.MaxOwned per item (the answer says so), saved like `give` (RequestSave).
	  Players only. Before schema v10 the profile has no Consumables and the answer says the items aren't ready.
	In Studio the result names the store it wrote, like `give` ("(Studio profile store)" / "(Studio mock store)").
	Never fires a remote or opens a store itself.
	Owner: InkShot Inventory build, helper S, 2026-10-13.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig)
local Guards = require(script.Parent.Parent.Guards)

local ALL = "all"

-- Every item id (ConsumableConfig order), then "all".
local CHOICES: { string } = {}
for _, item in ConsumableConfig.List do
	table.insert(CHOICES, item.Id)
end
table.insert(CHOICES, ALL)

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

local function itemService(ctx: any): any
	local ok, service = pcall(function(): any
		return ctx.Services.ConsumableService
	end)
	return if ok then service else nil
end

-- The Player targets (the arg allows no bots; anything else is ignored).
local function playersOf(targets: any): { any }
	local list: { any } = {}
	for _, target in Guards.targetsOf(targets) do
		if target.Kind == "Player" and target.Player ~= nil then
			table.insert(list, target)
		end
	end
	return list
end

-- One player: (ok, note?) — note = "XP Boost at the 999 cap" or the failure reason.
local function giveOne(service: any, player: any, items: { string }, amount: number): (boolean, string?)
	local capped: { string } = {}
	for _, itemId in items do
		local ok, result, added = service:Give(player, itemId, amount)
		if not ok then
			return false, tostring(result)
		end
		if type(added) == "number" and added < amount then
			table.insert(capped, ConsumableConfig.Items[itemId].Name)
		end
	end
	if #capped > 0 then
		return true, string.format("%s at the %d cap", table.concat(capped, ", "), ConsumableConfig.MaxOwned)
	end
	return true, nil
end

local function run(ctx: any, targets: any, choice: any, amount: any): any
	local service = itemService(ctx)
	if service == nil then
		return ctx.Fail("Items aren't available")
	end
	if type(choice) ~= "string" or (choice ~= ALL and not ConsumableConfig.IsItem(choice)) then
		return ctx.Fail("Pick an item")
	end
	if type(amount) ~= "number" or amount ~= math.floor(amount) or amount < 1 or amount > ConsumableConfig.MaxGive then
		return ctx.Fail("Pick an amount from 1 to %d", ConsumableConfig.MaxGive)
	end
	local players = playersOf(targets)
	if #players == 0 then
		return ctx.Fail("Pick at least one player")
	end
	local items: { string } = {}
	if choice == ALL then
		for _, item in ConsumableConfig.List do
			table.insert(items, item.Id)
		end
	else
		items = { choice }
	end
	local what = if choice == ALL
		then string.format("%d × each item", amount)
		else string.format("%d × %s", amount, ConsumableConfig.Items[choice].Name)

	local given: { any } = {}
	local failures: { string } = {}
	local notes: { string } = {}
	local firstReason: string? = nil
	local lastNote: string? = nil
	for _, target in players do
		local ok, note = giveOne(service, target.Player, items, amount)
		if ok then
			table.insert(given, target)
			lastNote = note
			if note ~= nil then
				table.insert(notes, string.format("%s: %s", target.Name, note))
			end
		else
			firstReason = firstReason or note
			table.insert(failures, string.format("%s: %s", target.Name, note or "failed"))
		end
	end

	local where = storeNote(ctx)
	if #given == 0 then
		if #players == 1 then
			return ctx.Fail("Couldn't give %s %s: %s", ctx.Describe(players[1]), what, firstReason or "failed")
		end
		return ctx.Fail("Couldn't give %s to %s (%s)", what, ctx.Describe(players), failures[1])
	end
	if #players == 1 then
		local suffix = if lastNote ~= nil then " (" .. lastNote .. ")" else ""
		return ctx.Ok("Gave %s to %s%s%s", what, ctx.Describe(players[1]), suffix, where)
	end
	local text = if #failures == 0
		then string.format("Gave %s to %s%s", what, ctx.Describe(given), where)
		else string.format("Gave %s to %d of %d players%s", what, #given, #players, where)
	local lines: { string } = {}
	for _, line in failures do
		table.insert(lines, line)
	end
	for _, line in notes do
		table.insert(lines, line)
	end
	if #lines == 0 then
		return ctx.Ok("%s", text)
	end
	return ctx.Lines(text, lines)
end

return {
	Name = "item",
	Aliases = { "giveitem", "consumable" },
	Group = "Data",
	Description = "Give players Inventory items: boosts and quest rerolls (all = every kind)",
	Order = 436,
	Args = {
		{ Name = "players", Type = "Players" },
		{ Name = "item", Type = "Choice", Options = { Choices = CHOICES } },
		{
			Name = "amount",
			Type = "Number",
			Options = { Min = 1, Max = ConsumableConfig.MaxGive, Integer = true, Presets = { 1, 5, 10, 25 } },
		},
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = run,
}
