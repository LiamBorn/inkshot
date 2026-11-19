--!strict
--[[
	Commands/setlevel — sets players' level (PLAN §6 Data).
	Owner: data helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md
	§4.2 (definition), §4.5 (ctx), §4.6 (guards), §5 (Players, Number).

	DataService:Update: Level = clamp(L, Level.Start, Level.Max) (1-100), Xp = 0 (the start of that
	level), TotalXp = max(TotalXp, Rewards.totalXpToReach(L)) capped at TotalXpMax (lifetime XP never
	drops). Then InventoryService:SyncUnlocks (level unlocks) and RequestSave. Pays no coins and never
	fires RewardGranted. Players only, no bots. In Studio this writes the Studio profile store (or the
	Studio mock), and the result says so.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Guards = require(script.Parent.Parent.Guards)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local Rewards = require(script.Parent.Parent.Parent.ProgressionService.Rewards)

local LEVEL = ProgressionConfig.Level

local REASONS: { [string]: string } = {
	NotLoaded = "profile isn't loaded yet",
	NotReady = "profiles aren't ready yet",
	Released = "is leaving the server",
	LockLost = "profile is locked by another server",
}

local function reasonText(reason: any): string
	local text = if reason == nil then "unknown error" else tostring(reason)
	return REASONS[text] or text
end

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

local function run(ctx: any, targets: any, level: any): any
	local data = ctx.Services.DataService
	local inventory = ctx.Services.InventoryService
	if data == nil then
		return ctx.Fail("Player data isn't available")
	end
	if type(level) ~= "number" or level ~= level or math.abs(level) == math.huge then
		return ctx.Fail("Pick a level")
	end
	local players: { any } = {}
	for _, target in Guards.targetsOf(targets) do
		if target.Kind == "Player" and target.Player ~= nil then
			table.insert(players, target)
		end
	end
	if #players == 0 then
		return ctx.Fail("Pick at least one player")
	end

	local newLevel = math.clamp(math.floor(level), LEVEL.Start, LEVEL.Max)
	local lifetime = math.min(Rewards.totalXpToReach(newLevel), ProgressionConfig.TotalXpMax)
	local done: { any } = {}
	local failures: { string } = {}
	local firstReason: string? = nil
	for _, target in players do
		local player = target.Player
		local ok, why = data:Update(player, function(profile: any)
			profile.Level = newLevel
			profile.Xp = 0
			profile.TotalXp = math.min(math.max(math.floor(profile.TotalXp), lifetime), ProgressionConfig.TotalXpMax)
		end)
		if ok then
			if inventory ~= nil then
				inventory:SyncUnlocks(player)
			end
			data:RequestSave(player)
			table.insert(done, target)
		else
			local reason = reasonText(why)
			firstReason = firstReason or reason
			table.insert(failures, string.format("%s: %s", target.Name, reason))
		end
	end

	local where = storeNote(ctx)
	if #done == 0 then
		if #players == 1 then
			return ctx.Fail("Couldn't set %s's level: %s", players[1].Name, firstReason or "failed")
		end
		return ctx.Fail("Couldn't set the level of %s (%s)", ctx.Describe(players), failures[1])
	end
	if #failures > 0 then
		return ctx.Lines(string.format("Set %d of %d players to level %d%s", #done, #players, newLevel, where), failures)
	end
	return ctx.Ok("Set %s to level %d%s", ctx.Describe(done), newLevel, where)
end

return {
	Name = "setlevel",
	Group = "Data",
	Description = string.format("Set players' level (%d-%d)", LEVEL.Start, LEVEL.Max),
	Order = 410,
	Args = {
		{ Name = "players", Type = "Players" },
		{
			Name = "level",
			Type = "Number",
			Options = { Min = LEVEL.Start, Max = LEVEL.Max, Integer = true, Presets = { 1, 10, 25, 50, 100 } },
		},
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = run,
}
