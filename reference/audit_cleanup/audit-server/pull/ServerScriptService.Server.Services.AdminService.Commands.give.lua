--!strict
--[[
	Commands/give — gives players coins, XP, a weapon, a skin or a cosmetic (PLAN §6 Data).
	Owner: data helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md
	§4.2 (definition), §4.5 (ctx), §4.6 (guards), §5 (Players, Item, Number).

	  coins  DataService:Update: Currency = clamp(floor(Currency + n), 0, ProgressionConfig.CurrencyMax).
	  xp     Rewards.applyXp + TotalXp (capped at TotalXpMax), as Progression._grant does, except that
	         level-ups pay NO coins: an admin grant gives exactly what was typed (`give <p> coins n`
	         gives coins). InventoryService:SyncUnlocks when levels were gained.
	  item   InventoryService:GrantItem(player, value.Id, "admin:<caller UserId>", value.SkinId): a skin
	         brings its base weapon; specials are refused (the Item type, and GrantItem "NotGrantable").
	         An item the player already owns is reported, not granted again.
	n is at most AdminConfig.Limits.MaxCoins / MaxXp. Never fires RewardGranted (the match history would
	list the grant as a match reward). Every changed profile gets RequestSave. Players only, no bots.
	DataService:Update validates strictly and never clamps, so every value is floored and clamped here.
	In Studio this writes the Studio profile store (or the Studio mock), and the result says so.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminConfig = require(script.Parent.Parent.AdminConfig)
local Guards = require(script.Parent.Parent.Guards)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local Rewards = require(script.Parent.Parent.Parent.ProgressionService.Rewards)

local LIMITS: any = AdminConfig.Limits
local MAX_AMOUNT: number = math.max(LIMITS.MaxCoins, LIMITS.MaxXp)

local REASONS: { [string]: string } = {
	NotLoaded = "profile isn't loaded yet",
	NotReady = "profiles aren't ready yet",
	Released = "is leaving the server",
	LockLost = "profile is locked by another server",
	NotGrantable = "that can't be given (specials unlock by level)",
	UnknownItem = "unknown item",
	UnknownSkin = "unknown skin",
}

-- 1234567 -> "1,234,567"
local function commas(value: number): string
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

local function limitOf(ctx: any, key: string): number
	local limits = if type(ctx.Limits) == "table" then ctx.Limits else LIMITS
	local value = limits[key]
	return if type(value) == "number" then value else LIMITS[key]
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

-- Each give returns (ok, note?) where note is a short remark ("now level 6") or the failure reason.

local function giveCoins(data: any, player: any, amount: number): (boolean, string?, boolean)
	local gained = 0
	local ok, why = data:Update(player, function(profile: any)
		local before = profile.Currency
		profile.Currency = math.clamp(math.floor(before + amount), 0, ProgressionConfig.CurrencyMax)
		gained = profile.Currency - before
	end)
	if not ok then
		return false, reasonText(why), false
	end
	if gained < amount then
		return true, string.format("got %s, the coin cap is %s", commas(gained), commas(ProgressionConfig.CurrencyMax)), gained > 0
	end
	return true, nil, true
end

local function giveXp(data: any, inventory: any, player: any, amount: number): (boolean, string?, boolean)
	local levels, level = 0, 0
	local ok, why = data:Update(player, function(profile: any)
		local newLevel, xp, gained = Rewards.applyXp(profile.Level, profile.Xp, amount)
		profile.Level = newLevel
		profile.Xp = xp
		profile.TotalXp = math.min(math.floor(profile.TotalXp + amount), ProgressionConfig.TotalXpMax)
		levels, level = gained, newLevel
	end)
	if not ok then
		return false, reasonText(why), false
	end
	if levels > 0 then
		if inventory ~= nil then
			inventory:SyncUnlocks(player)
		end
		return true, string.format("now level %d", level), true
	end
	return true, nil, true
end

local function giveItem(ctx: any, inventory: any, player: any, item: any): (boolean, string?, boolean)
	if inventory == nil then
		return false, "the inventory isn't available", false
	end
	local key = item.SkinId or item.Id
	if inventory:Owns(player, key) then
		return true, "already had it", false
	end
	local withWeapon = item.SkinId ~= nil and not inventory:Owns(player, item.Id)
	local source = string.format("admin:%d", ctx.Caller.UserId)
	local ok, why = inventory:GrantItem(player, item.Id, source, item.SkinId)
	if not ok then
		return false, reasonText(why), false
	end
	return true, if withWeapon then "with its weapon" else nil, true
end

local function run(ctx: any, targets: any, item: any, amount: any): any
	local data = ctx.Services.DataService
	local inventory = ctx.Services.InventoryService
	if data == nil then
		return ctx.Fail("Player data isn't available")
	end
	local players = playersOf(targets)
	if #players == 0 then
		return ctx.Fail("Pick at least one player")
	end
	if type(item) ~= "table" then
		return ctx.Fail("Pick what to give")
	end

	local kind = item.Kind
	local n = 0
	local what: string
	if kind == "Coins" or kind == "Xp" then
		if type(amount) ~= "number" or amount ~= amount or math.abs(amount) == math.huge then
			return ctx.Fail("Pick an amount")
		end
		n = math.floor(amount)
		local cap = limitOf(ctx, if kind == "Coins" then "MaxCoins" else "MaxXp")
		if n < 1 then
			return ctx.Fail("Pick an amount of at least 1")
		end
		if n > cap then
			return ctx.Fail("At most %s %s at once", commas(cap), if kind == "Coins" then "coins" else "XP")
		end
		what = if kind == "Coins" then commas(n) .. " coins" else commas(n) .. " XP"
	elseif kind == "Item" and type(item.Id) == "string" then
		what = if type(item.Name) == "string" then item.Name else (item.SkinId or item.Id)
	else
		return ctx.Fail("Pick what to give")
	end

	local given: { any } = {}
	local notes: { string } = {}
	local failures: { string } = {}
	local lastNote: string? = nil
	local lastChanged = false
	local firstReason: string? = nil
	for _, target in players do
		local player = target.Player
		local ok, note, changed
		if kind == "Coins" then
			ok, note, changed = giveCoins(data, player, n)
		elseif kind == "Xp" then
			ok, note, changed = giveXp(data, inventory, player, n)
		else
			ok, note, changed = giveItem(ctx, inventory, player, item)
		end
		if ok then
			table.insert(given, target)
			lastNote = note
			lastChanged = changed == true
			if note ~= nil then
				table.insert(notes, string.format("%s: %s", target.Name, note))
			end
			if changed then
				data:RequestSave(player)
			end
		else
			firstReason = firstReason or note or "failed"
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
		local who = ctx.Describe(players[1])
		if kind == "Item" and not lastChanged then
			if who == "you" then
				return ctx.Ok("You already have %s", what)
			end
			return ctx.Ok("%s already has %s", who, what)
		end
		local suffix = if lastNote ~= nil then " (" .. lastNote .. ")" else ""
		return ctx.Ok("Gave %s %s%s%s", who, what, suffix, where)
	end
	local lines: { string } = {}
	for _, line in failures do
		table.insert(lines, line)
	end
	for _, line in notes do
		table.insert(lines, line)
	end
	local text = if #failures == 0
		then string.format("Gave %s %s%s", ctx.Describe(given), what, where)
		else string.format("Gave %d of %d players %s%s", #given, #players, what, where)
	if #lines == 0 then
		return ctx.Ok("%s", text)
	end
	return ctx.Lines(text, lines)
end

return {
	Name = "give",
	Group = "Data",
	Description = "Give players coins, XP, a weapon, a skin or a cosmetic",
	Order = 400,
	Args = {
		{ Name = "players", Type = "Players" },
		{ Name = "item", Type = "Item" },
		{
			Name = "amount",
			Type = "Number",
			When = { Arg = "item", Is = { "coins", "xp" } },
			Options = { Min = 1, Max = MAX_AMOUNT, Integer = true, Presets = { 100, 1000, 10000, 100000 } },
		},
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = run,
}
