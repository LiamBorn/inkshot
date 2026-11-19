--!strict
--[[
	Commands/stats (alias viewdata) — a player's profile at a glance (PLAN §6 Data).
	Owner: data helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md
	§4.2 (definition), §4.5 (ctx: Lines), §5 (Player).

	Reads DataService:GetProfileData (a private copy; never writes) and answers with ctx.Lines: coins,
	level and XP, lifetime XP, kills / deaths / K/D, matches / wins, owned copies (skins among them),
	cosmetics and net worth (InventoryService:GetNetWorth), and in Studio which store it read.
	Players only, no bots.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)

local LEVEL = ProgressionConfig.Level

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

local function number(value: any): number
	return if type(value) == "number" and value == value then value else 0
end

local function run(ctx: any, target: any): any
	if type(target) ~= "table" or target.Kind ~= "Player" or target.Player == nil then
		return ctx.Fail("Pick a player")
	end
	local data = ctx.Services.DataService
	if data == nil then
		return ctx.Fail("Player data isn't available")
	end
	local profile = data:GetProfileData(target.Player)
	if type(profile) ~= "table" then
		return ctx.Fail("%s's profile isn't loaded yet", target.Name)
	end

	local level = number(profile.Level)
	local levelLine: string
	if level >= LEVEL.Max then
		levelLine = string.format("Level %d (max)", level)
	else
		levelLine = string.format(
			"Level %d, %s / %s XP to level %d",
			level,
			commas(number(profile.Xp)),
			commas(ProgressionConfig.XpToNextLevel(level)),
			level + 1
		)
	end

	local stats = if type(profile.Stats) == "table" then profile.Stats else {}
	local kills, deaths = number(stats.Kills), number(stats.Deaths)
	local ratio = if deaths > 0 then string.format("%.2f", kills / deaths) else (if kills > 0 then "no deaths" else "-")

	local copies, skins = 0, 0
	local inventory = profile.Inventory
	if type(inventory) == "table" and type(inventory.Items) == "table" then
		for _, copy in inventory.Items do
			copies += 1
			if type(copy) == "table" and copy.SkinId ~= nil then
				skins += 1
			end
		end
	end
	local cosmetics = if type(profile.OwnedCosmetics) == "table" then #profile.OwnedCosmetics else 0
	local itemsLine = string.format("Items: %d (%d skin%s), %d cosmetic%s", copies, skins, if skins == 1 then "" else "s", cosmetics, if cosmetics == 1 then "" else "s")
	local items = ctx.Services.InventoryService
	if items ~= nil then
		local ok, worth = pcall(function(): any
			return items:GetNetWorth(target.Player)
		end)
		if ok and type(worth) == "number" then
			itemsLine ..= ", worth " .. commas(worth)
		end
	end

	local lines: { string } = {
		"Coins: " .. commas(number(profile.Currency)),
		levelLine,
		"Lifetime XP: " .. commas(number(profile.TotalXp)),
		string.format("Kills %s, deaths %s, K/D %s", commas(kills), commas(deaths), ratio),
		string.format("Matches %s, wins %s", commas(number(stats.Matches)), commas(number(stats.Wins))),
		itemsLine,
	}
	if ctx.IsStudio then
		local kind: any = nil
		pcall(function()
			kind = data:GetStoreKind()
		end)
		table.insert(lines, if kind == "Mock" then "Store: Studio mock" else "Store: Studio profiles")
	end
	return ctx.Lines(string.format("Stats for %s", target.Name), lines)
end

return {
	Name = "stats",
	Aliases = { "viewdata" },
	Group = "Data",
	Description = "Show a player's coins, level, XP, K/D, matches and items",
	Order = 420,
	Args = {
		{ Name = "player", Type = "Player" },
	},
	Run = run,
}
