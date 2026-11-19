--!strict
--[[
	Commands/crate — gives players skin crates (skin crates build, helper B, 2026-10-12; reference/skin_crates/build/
	CONTRACT.md §0 "Opening": only admin commands give and open crates for now). Contract: reference/admin_panel/
	CONTRACT.md §4.2 (definition), §4.5 (ctx), §4.6 (guards), §5 (Players, Choice, Number).

	  crate <players> <StreetPaint | NeonArcade | CosmicVault | KoiCrate | all> <amount 1..CrateConfig.MaxGive>
	  (the crate choices are CrateConfig.List's ids, so a new crate shows up by itself; KoiCrate added 2026-10-12, helper KA)
	  CrateService:Give(player, crateId, amount) per player (and per crate for `all`): adds to the profile's Crates,
	  clamped to CrateConfig.MaxOwned per type (the answer says so), saved like `give` (RequestSave). Players only.
	In Studio the result names the store it wrote, like `give` ("(Studio profile store)" / "(Studio mock store)").
	Never fires a remote or opens a store itself.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local Guards = require(script.Parent.Parent.Guards)

local ALL = "all"

-- Every crate id (CrateConfig order), then "all".
local CHOICES: { string } = {}
for _, crate in CrateConfig.List do
	table.insert(CHOICES, crate.Id)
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

local function crateService(ctx: any): any
	local ok, service = pcall(function(): any
		return ctx.Services.CrateService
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

-- One player: (ok, note?) — note = "now 999, the most one can hold" or the failure reason.
local function giveOne(service: any, player: any, crates: { string }, amount: number): (boolean, string?)
	local capped: { string } = {}
	for _, crateId in crates do
		local ok, result, added = service:Give(player, crateId, amount)
		if not ok then
			return false, tostring(result)
		end
		if type(added) == "number" and added < amount then
			table.insert(capped, CrateConfig.ById[crateId].ShortName)
		end
	end
	if #capped > 0 then
		return true, string.format("%s at the %d cap", table.concat(capped, ", "), CrateConfig.MaxOwned)
	end
	return true, nil
end

local function run(ctx: any, targets: any, choice: any, amount: any): any
	local service = crateService(ctx)
	if service == nil then
		return ctx.Fail("Crates aren't available")
	end
	if type(choice) ~= "string" or (choice ~= ALL and not CrateConfig.IsCrate(choice)) then
		return ctx.Fail("Pick a crate")
	end
	if type(amount) ~= "number" or amount ~= math.floor(amount) or amount < 1 or amount > CrateConfig.MaxGive then
		return ctx.Fail("Pick an amount from 1 to %d", CrateConfig.MaxGive)
	end
	local players = playersOf(targets)
	if #players == 0 then
		return ctx.Fail("Pick at least one player")
	end
	local crates: { string } = {}
	if choice == ALL then
		for _, crate in CrateConfig.List do
			table.insert(crates, crate.Id)
		end
	else
		crates = { choice }
	end
	local what = if choice == ALL
		then string.format("%d × each crate", amount)
		else string.format("%d × %s", amount, CrateConfig.ById[choice].DisplayName)

	local given: { any } = {}
	local failures: { string } = {}
	local notes: { string } = {}
	local firstReason: string? = nil
	local lastNote: string? = nil
	for _, target in players do
		local ok, note = giveOne(service, target.Player, crates, amount)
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
	Name = "crate",
	Aliases = { "givecrate" },
	Group = "Data",
	Description = "Give players skin crates (all = every kind)",
	Order = 437,
	Args = {
		{ Name = "players", Type = "Players" },
		{ Name = "crate", Type = "Choice", Options = { Choices = CHOICES } },
		{
			Name = "amount",
			Type = "Number",
			Options = { Min = 1, Max = CrateConfig.MaxGive, Integer = true, Presets = { 1, 5, 10, 25 } },
		},
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = run,
}
