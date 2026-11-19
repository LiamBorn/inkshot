--!strict
--[[
	Commands/opencrate — opens the caller's own skin crates in the lobby (skin crates build, helper B, 2026-10-12;
	reference/skin_crates/build/CONTRACT.md §0 "Opening", §4). Contract: reference/admin_panel/CONTRACT.md §4.2, §4.5,
	§5 (Choice, Number).

	  opencrate <StreetPaint | NeonArcade | CosmicVault | KoiCrate> <count 1..CrateConfig.MaxOpen>
	  (the crate choices are CrateConfig.List's ids; KoiCrate added 2026-10-12, helper KA: its own, longer Koi show)
	  CrateService:Open(caller, crateId, count): lobby only, the caller must own `count`, one opening at a time; every
	  lobby player sees the show (CrateService broadcasts it). The answer is a short summary (best drop, duplicates and
	  their refund) with one line per crate, best first, or CrateService's error as it is.
	Never fires a remote or opens a store itself.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)

local MAX_LINES = 8

local CHOICES: { string } = {}
for _, crate in CrateConfig.List do
	table.insert(CHOICES, crate.Id)
end

local function crateService(ctx: any): any
	local ok, service = pcall(function(): any
		return ctx.Services.CrateService
	end)
	return if ok then service else nil
end

-- 1500 -> "1,500"
local function commas(value: number): string
	local digits = string.format("%d", math.floor(value))
	local grouped = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(grouped, 1, 1) == "," then
		grouped = string.sub(grouped, 2)
	end
	return grouped
end

-- "Ink AK | Wildstyle"
local function skinTitle(skinId: string): string
	local skin = CrateConfig.SkinById[skinId]
	if skin == nil then
		return skinId
	end
	local item = ItemCatalog.Items[skin.ItemId]
	local weapon = if item ~= nil and type(item.DisplayName) == "string" then item.DisplayName else skin.ItemId
	return weapon .. " | " .. skin.Name
end

-- (text, lines) for an opening's CrateShow Data.
local function summary(data: any, crate: any): (string, { string })
	local items: { any } = table.clone(data.Items or {})
	table.sort(items, function(a: any, b: any): boolean
		local ta, tb = CrateConfig.tierOrder(a.Rarity), CrateConfig.tierOrder(b.Rarity)
		if ta ~= tb then
			return ta > tb
		end
		return (a.Slot or 0) < (b.Slot or 0)
	end)
	local dupes = 0
	for _, item in items do
		if item.Dupe then
			dupes += 1
		end
	end
	local best = items[1]
	local text = string.format("Opened %d × %s: best %s %s", #items, crate.DisplayName, tostring(best and best.Rarity), if best then skinTitle(best.SkinId) else "?")
	if dupes > 0 then
		text ..= string.format(", %d duplicate%s (+%s coins)", dupes, if dupes == 1 then "" else "s", commas(data.Refund or 0))
	end
	local lines: { string } = {}
	for index, item in items do
		if index == MAX_LINES and #items > MAX_LINES then
			table.insert(lines, string.format("+%d more", #items - MAX_LINES + 1))
			break
		end
		local line = string.format("%s %s", tostring(item.Rarity), skinTitle(item.SkinId))
		if item.Dupe then
			line ..= string.format(" (duplicate, +%s coins)", commas(item.Refund or 0))
		end
		table.insert(lines, line)
	end
	return text, lines
end

local function run(ctx: any, crateId: any, count: any): any
	local service = crateService(ctx)
	if service == nil then
		return ctx.Fail("Crates aren't available")
	end
	if not CrateConfig.IsCrate(crateId) then
		return ctx.Fail("Pick a crate")
	end
	if type(count) ~= "number" then
		return ctx.Fail("Pick how many crates to open")
	end
	local caller = ctx.Caller
	local ok, result = service:Open(caller, crateId, count)
	if not ok then
		return ctx.Fail("%s", tostring(result))
	end
	if type(result) ~= "table" then
		return ctx.Ok("Opened %d × %s", count, CrateConfig.ById[crateId].DisplayName)
	end
	local text, lines = summary(result, CrateConfig.ById[crateId])
	if #lines <= 1 then
		return ctx.Ok("%s", text)
	end
	return ctx.Lines(text, lines)
end

return {
	Name = "opencrate",
	Aliases = { "unbox" },
	Group = "Data",
	Description = "Open your own crates in the lobby (everyone in the lobby watches)",
	Order = 438,
	Args = {
		{ Name = "crate", Type = "Choice", Options = { Choices = CHOICES } },
		{
			Name = "count",
			Type = "Number",
			Options = { Min = 1, Max = CrateConfig.MaxOpen, Integer = true, Presets = { 1, 5, 10 } },
		},
	},
	Run = run,
}
