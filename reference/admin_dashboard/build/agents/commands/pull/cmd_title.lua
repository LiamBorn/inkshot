--!strict
--[[
	Commands/title — gives and equips a title (titles build, helper A, 2026-10-12; reference/titles/build/CONTRACT.md §6,
	reference/titles/PLAN.md §5). Contract: reference/admin_panel/CONTRACT.md §4.2 (definition), §4.5 (ctx), §4.6
	(guards), §5 (Choice, Players).

	  title <id | none> [players = me]
	  Players  TitleService:GiveAndEquip(player, id, "admin:<caller UserId>"): grants the title cosmetic when missing
	           (OwnedCosmetics), then wears it (EquippedTitle), saved like `give` (RequestSave). `none` takes the title
	           off and keeps what is owned. Everyone sees it at once (the TitleId attributes).
	  Bots     TitleService:SetBotTitle(combatantId, id): the bot's record only, for this round (no store write).
	  Developer only for TitleService.Developers (the guard; TitleService refuses it too): "The Developer title is for
	           developers only". Bots never wear it.
	In Studio the result names the store it wrote, like `give` ("(Studio profile store)" / "(Studio mock store)").
	Never fires a remote or opens a store itself.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Guards = require(script.Parent.Parent.Guards)
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig)

local NONE_CHOICE = "none"
local DEVELOPER = TitleConfig.DeveloperId
local DEVELOPERS_ONLY = "The Developer title is for developers only"

-- Every title id in plan order, then "none".
local CHOICES: { string } = {}
for _, entry in TitleConfig.List do
	table.insert(CHOICES, entry.Id)
end
table.insert(CHOICES, NONE_CHOICE)

local REASONS: { [string]: string } = {
	NotLoaded = "profile isn't loaded yet",
	NotReady = "profiles aren't ready yet",
	Released = "is leaving the server",
	LockLost = "profile is locked by another server",
	ReadOnly = "profile is read-only on this server",
	UnknownTitle = "unknown title",
	DevelopersOnly = "the Developer title is for developers only",
	NotOwned = "doesn't own it",
	NoRecord = "isn't in the round",
	NotABot = "isn't a bot",
}

local function reasonText(reason: any): string
	local text = if reason == nil then "failed" else tostring(reason)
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

local function titleService(ctx: any): any
	local ok, service = pcall(function(): any
		return ctx.Services.TitleService
	end)
	return if ok then service else nil
end

local function isDeveloper(ctx: any, target: any): boolean
	if target.Kind ~= "Player" or target.Player == nil then
		return false
	end
	local service = titleService(ctx)
	if service == nil then
		return false
	end
	local ok, result = pcall(function(): any
		return service:IsDeveloper(target.Player)
	end)
	return ok and result == true
end

-- The Developer title only for developers (players on TitleService.Developers; never bots). Reopens the title prompt.
local function developerGuard(ctx: any): (string?, number?)
	local args = if type(ctx.Args) == "table" then ctx.Args else {}
	if args[1] ~= DEVELOPER then
		return nil, nil
	end
	for _, target in Guards.targetsOf(args[2]) do
		if not isDeveloper(ctx, target) then
			return DEVELOPERS_ONLY, 1
		end
	end
	return nil, nil
end

local function displayName(id: string): string
	local entry = TitleConfig.ById[id]
	return if entry ~= nil then entry.DisplayName else id
end

-- One target: (ok, line, wroteStore). `line` is the per-target result or the failure reason.
local function apply(ctx: any, service: any, target: any, id: string, source: string): (boolean, string, boolean)
	if target.Kind == "Bot" then
		local combatantId = target.CombatantId
		if type(combatantId) ~= "number" then
			combatantId = ctx.CombatantOf(target)
		end
		local ok, why = service:SetBotTitle(combatantId, if id == "" then nil else id)
		if not ok then
			return false, reasonText(why), false
		end
		return true, if id == "" then "title off" else "for this round", false
	end
	local player = target.Player
	if player == nil then
		return false, "not a player", false
	end
	local ok, why, granted = service:GiveAndEquip(player, id, source)
	if not ok then
		return false, reasonText(why), false
	end
	if id == "" then
		return true, "title off", true
	end
	return true, if granted then "given and worn" else "worn", true
end

local function run(ctx: any, title: any, targets: any): any
	local service = titleService(ctx)
	if service == nil then
		return ctx.Fail("Titles aren't available")
	end
	if type(title) ~= "string" or (title ~= NONE_CHOICE and not TitleConfig.IsTitle(title)) then
		return ctx.Fail("Pick a title")
	end
	local list = Guards.targetsOf(targets)
	if #list == 0 then
		return ctx.Fail("Pick at least one player")
	end
	if title == DEVELOPER then
		for _, target in list do
			if not isDeveloper(ctx, target) then
				return ctx.Fail(DEVELOPERS_ONLY)
			end
		end
	end
	local id = if title == NONE_CHOICE then TitleConfig.None else title
	local name = if id == "" then "" else displayName(id)
	local source = string.format("admin:%d", ctx.Caller.UserId)

	local done: { any } = {}
	local failures: { string } = {}
	local notes: { string } = {}
	local firstReason: string? = nil
	local lastNote = ""
	local wrote = false
	for _, target in list do
		local ok, note, stored = apply(ctx, service, target, id, source)
		if ok then
			table.insert(done, target)
			lastNote = note
			wrote = wrote or stored
			table.insert(notes, string.format("%s: %s", target.Name, note))
		else
			firstReason = firstReason or note
			table.insert(failures, string.format("%s: %s", target.Name, note))
		end
	end

	local where = if wrote then storeNote(ctx) else ""
	if #done == 0 then
		if #list == 1 then
			if id == "" then
				return ctx.Fail("Couldn't take the title off %s: %s", ctx.Describe(list[1]), firstReason or "failed")
			end
			return ctx.Fail("Couldn't give %s %s: %s", ctx.Describe(list[1]), name, firstReason or "failed")
		end
		return ctx.Fail("Couldn't change the title of %s (%s)", ctx.Describe(list), failures[1])
	end
	if #list == 1 then
		local who = ctx.Describe(list[1])
		if id == "" then
			return ctx.Ok("Took the title off %s%s", who, where)
		end
		if list[1].Kind == "Bot" then
			return ctx.Ok("%s wears %s for this round", who, name)
		end
		if lastNote == "given and worn" then
			return ctx.Ok("Gave %s %s and put it on%s", who, name, where)
		end
		return ctx.Ok("Put %s on %s%s", name, who, where)
	end
	local text = if id == ""
		then string.format("Took the title off %d of %d%s", #done, #list, where)
		else string.format("Put %s on %d of %d%s", name, #done, #list, where)
	local lines: { string } = {}
	for _, line in failures do
		table.insert(lines, line)
	end
	for _, line in notes do
		table.insert(lines, line)
	end
	return ctx.Lines(text, lines)
end

return {
	Name = "title",
	Aliases = { "givetitle" },
	Group = "Data",
	Description = "Give and equip a title (none = take it off)",
	Order = 435,
	Args = {
		{ Name = "title", Type = "Choice", Options = { Choices = CHOICES } },
		{ Name = "players", Type = "Players", Optional = true, Default = "me", Options = { Bots = true } },
	},
	Guards = { Guards.MaxTargets(2, 50), developerGuard },
	Run = run,
}
